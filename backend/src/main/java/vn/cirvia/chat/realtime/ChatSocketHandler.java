package vn.cirvia.chat.realtime;

import com.fasterxml.jackson.core.StreamReadConstraints;
import com.fasterxml.jackson.databind.*;
import jakarta.annotation.PreDestroy;
import java.time.*;
import java.util.*;
import java.util.concurrent.*;
import org.slf4j.*;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;
import org.springframework.web.socket.*;
import org.springframework.web.socket.handler.*;
import vn.cirvia.auth.service.SessionAuthenticator;
import vn.cirvia.chat.event.ChatChange;
import vn.cirvia.chat.service.ChatService;
import vn.cirvia.common.exception.ResourceNotFoundException;

/** Ephemeral authenticated transport state only. All business data/read state stay in T27/MySQL. */
@Component
public class ChatSocketHandler extends TextWebSocketHandler implements SubProtocolCapable {
    public static final String PROTOCOL="cirvia.chat.v1";
    private static final Logger log=LoggerFactory.getLogger(ChatSocketHandler.class);
    private final SessionAuthenticator authentication;
    private final ChatService chat;
    private final ChatRealtimeQuery queries;
    private final ObjectMapper json;
    private final ObjectReader commands;
    private final ConcurrentMap<String,Connection> connections=new ConcurrentHashMap<>();
    private final Semaphore slots=new Semaphore(128);
    private volatile long lastValidation;
    private static final class Connection {
        final WebSocketSession socket;
        final Instant opened=Instant.now();
        final Set<Long> subscriptions=ConcurrentHashMap.newKeySet();
        volatile SessionAuthenticator.Identity identity;
        volatile Instant lastReceived=Instant.now();
        long rateWindow=System.nanoTime(); int actions;
        Connection(WebSocketSession socket) { this.socket=new ConcurrentWebSocketSessionDecorator(socket,2000,65536); }
    }
    private record Command(String type,String authorization,Long conversationId,String requestId) {
        @Override public String toString(){return "Command[redacted]";}
    }
    public record Envelope(String eventId,String type,long conversationId,long sequence,Instant occurredAt,Object data) {
        @Override public String toString(){return "Envelope[redacted]";}
    }
    public record ReadReceipt(long readerId,long lastReadMessageId,long lastReadSequence,Instant lastReadAt) {}
    public ChatSocketHandler(SessionAuthenticator authentication,ChatService chat,ChatRealtimeQuery queries,ObjectMapper json) {
        this.authentication=authentication;this.chat=chat;this.queries=queries;this.json=json;
        var parser=json.copy().enable(DeserializationFeature.FAIL_ON_UNKNOWN_PROPERTIES);
        parser.getFactory().setStreamReadConstraints(StreamReadConstraints.builder().maxNestingDepth(8).maxStringLength(4096).build());
        commands=parser.readerFor(Command.class);
    }
    @Override public List<String> getSubProtocols(){return List.of(PROTOCOL);}
    @Override public void afterConnectionEstablished(WebSocketSession socket)throws Exception {
        if(!PROTOCOL.equals(socket.getAcceptedProtocol())){socket.close(new CloseStatus(1002,"PROTOCOL_REQUIRED"));return;}
        if(!slots.tryAcquire()){socket.close(new CloseStatus(1013,"CAPACITY_LIMIT"));return;}
        socket.setTextMessageSizeLimit(8192);socket.setBinaryMessageSizeLimit(1024);
        var connection=new Connection(socket);
        String peer=String.valueOf(socket.getAttributes().get("chatPeer"));
        synchronized(connections){
            long pending=connections.values().stream().filter(c -> c.identity==null && Objects.equals(c.socket.getAttributes().get("chatPeer"),peer)).count();
            if(pending>=8){slots.release();socket.close(new CloseStatus(1013,"CAPACITY_LIMIT"));return;}
            connections.put(socket.getId(),connection);
        }
        log.debug("Chat socket opened id={}",socket.getId());
    }
    @Override protected void handleTextMessage(WebSocketSession socket,TextMessage message) {
        var connection=connections.get(socket.getId());if(connection==null)return;
        synchronized(connection){
            try {
                if(message.getPayload().getBytes(java.nio.charset.StandardCharsets.UTF_8).length>8192){error(connection,"FRAME_TOO_LARGE",null,1009);return;}
                long now=System.nanoTime();if(now-connection.rateWindow>=1_000_000_000L){connection.rateWindow=now;connection.actions=0;}
                if(++connection.actions>20){error(connection,"RATE_LIMITED",null,1008);return;}
                Command command=commands.readValue(message.getPayload());
                if(command==null || command.type()==null || (command.requestId()!=null && !command.requestId().matches("[A-Za-z0-9_-]{1,64}")))throw new IllegalArgumentException();
                connection.lastReceived=Instant.now();
                if(connection.identity==null){authenticate(connection,command);return;}
                if(!active(connection))return;
                if(command.authorization()!=null)throw new IllegalArgumentException();
                switch(command.type()){
                    case "SUBSCRIBE" -> {
                        if(command.conversationId()==null || command.conversationId()<1)throw new IllegalArgumentException();
                        if(connection.subscriptions.size()>=100 && !connection.subscriptions.contains(command.conversationId())){error(connection,"SUBSCRIPTION_LIMIT",command.requestId(),0);return;}
                        chat.detail(connection.identity.userId(),command.conversationId());
                        connection.subscriptions.add(command.conversationId());
                        control(connection,"SUBSCRIBED",command.requestId(),Map.of("conversationId",command.conversationId()));
                    }
                    case "UNSUBSCRIBE" -> {
                        if(command.conversationId()==null || command.conversationId()<1)throw new IllegalArgumentException();
                        chat.detail(connection.identity.userId(),command.conversationId());
                        connection.subscriptions.remove(command.conversationId());
                        control(connection,"UNSUBSCRIBED",command.requestId(),Map.of("conversationId",command.conversationId()));
                    }
                    case "PING" -> {
                        if(command.conversationId()!=null)throw new IllegalArgumentException();
                        control(connection,"PONG",command.requestId(),Map.of("serverTime",Instant.now()));
                    }
                    default -> error(connection,"ACTION_UNSUPPORTED",command.requestId(),0);
                }
            } catch(SessionAuthenticator.Denied denied){error(connection,denied.code(),null,4401);}
            catch(ResourceNotFoundException denied){error(connection,"CONVERSATION_UNAVAILABLE",null,0);}
            catch(com.fasterxml.jackson.core.JsonProcessingException | IllegalArgumentException invalid){error(connection,"BAD_COMMAND",null,connection.identity==null?4401:0);}
            catch(Exception unavailable){error(connection,"SERVER_UNAVAILABLE",null,1011);}
        }
    }
    private void authenticate(Connection connection,Command command){
        if(!command.type().equals("AUTH") || command.conversationId()!=null || command.authorization()==null || !command.authorization().startsWith("Bearer ")){
            error(connection,"AUTH_REQUIRED",command.requestId(),4401);return;
        }
        var identity=authentication.authenticate(command.authorization().substring(7)).identity();
        synchronized(connections){
            long count=connections.values().stream().filter(c -> c.identity!=null && c.identity.userId()==identity.userId()).count();
            if(count>=4){error(connection,"SESSION_LIMIT",command.requestId(),1008);return;}
            connection.identity=identity;
        }
        control(connection,"AUTHENTICATED",command.requestId(),Map.of("userId",identity.userId(),"expiresAt",identity.expiresAt(),"protocol",PROTOCOL));
    }
    private boolean active(Connection connection){
        if(!connection.identity.expiresAt().isAfter(Instant.now())){error(connection,"AUTH_EXPIRED",null,4401);return false;}
        if(!authentication.active(connection.identity)){error(connection,"AUTH_REVOKED",null,4401);return false;}
        return true;
    }
    public boolean hasRecipients(ChatChange change){
        return connections.values().stream().anyMatch(c -> c.identity!=null && (c.identity.userId()==change.lowId() || c.identity.userId()==change.highId()));
    }
    public void deliver(ChatChange change){
        for(long user:new long[]{change.lowId(),change.highId()}){
            var targets=connections.values().stream().filter(c -> c.identity!=null && c.identity.userId()==user).toList();
            if(targets.isEmpty())continue;
            try {
                var snapshot=queries.snapshot(user,change);
                for(var connection:targets){
                    if(!active(connection))continue;
                    if(connection.subscriptions.contains(change.conversationId())){
                        if(change.kind()==ChatChange.Kind.MESSAGE_CREATED)send(connection,new Envelope(change.eventId(),"MESSAGE_CREATED",change.conversationId(),change.sequence(),change.occurredAt(),snapshot.message()));
                        else if(change.kind()==ChatChange.Kind.MESSAGE_READ)send(connection,new Envelope(change.eventId(),"MESSAGE_READ",change.conversationId(),change.sequence(),change.occurredAt(),new ReadReceipt(change.actorId(),change.messageId(),change.sequence(),change.occurredAt())));
                    }
                    send(connection,new Envelope(change.eventId()+":SUMMARY:"+user,"CONVERSATION_UPDATED",change.conversationId(),snapshot.conversation().lastMessage()==null?0:snapshot.conversation().lastMessage().sequence(),change.occurredAt(),snapshot.conversation()));
                }
            }catch(Exception unavailable){
                for(var connection:targets)error(connection,"RESYNC_REQUIRED",null,1013);
                log.warn("Chat realtime delivery unavailable; REST resync required.");
            }
        }
    }
    public void resync(ChatChange change){
        for(var connection:connections.values())if(connection.identity!=null && (connection.identity.userId()==change.lowId() || connection.identity.userId()==change.highId()))error(connection,"RESYNC_REQUIRED",null,1013);
    }
    private void control(Connection connection,String type,String requestId,Map<String,?> data){
        Map<String,Object> result=new LinkedHashMap<>();result.put("type",type);if(requestId!=null)result.put("requestId",requestId);result.putAll(data);send(connection,result);
    }
    private void error(Connection connection,String code,String requestId,int closeCode){
        control(connection,"ERROR",requestId,Map.of("code",code,"message","Không thể thực hiện yêu cầu realtime; kiểm tra xác thực hoặc đồng bộ lại qua REST."));
        if(closeCode!=0)close(connection,closeCode);
    }
    private void send(Connection connection,Object frame){
        try {if(connection.socket.isOpen())connection.socket.sendMessage(new TextMessage(json.writeValueAsString(frame)));}
        catch(Exception unavailable){close(connection,1013);}
    }
    private void close(Connection connection,int code){
        try {connection.socket.close(new CloseStatus(code,"CHAT_DISCONNECTED"));}catch(Exception ignored){}
        remove(connection.socket.getId());
    }
    private void remove(String id){if(connections.remove(id)!=null)slots.release();}
    @Override public void afterConnectionClosed(WebSocketSession socket,CloseStatus status){remove(socket.getId());log.debug("Chat socket closed id={} code={}",socket.getId(),status.getCode());}
    @Override public void handleTransportError(WebSocketSession socket,Throwable ignored){var connection=connections.get(socket.getId());if(connection!=null)close(connection,1011);}
    @Scheduled(fixedDelay=1000,initialDelay=1000)
    public void sweep(){
        Instant now=Instant.now();long clock=System.nanoTime();boolean validate=clock-lastValidation>=5_000_000_000L;if(validate)lastValidation=clock;
        for(var connection:connections.values())try {
            if(connection.identity==null){if(connection.opened.plusSeconds(5).isBefore(now))error(connection,"AUTH_TIMEOUT",null,4401);}
            else if(!connection.identity.expiresAt().isAfter(now))error(connection,"AUTH_EXPIRED",null,4401);
            else if(connection.lastReceived.plusSeconds(60).isBefore(now))error(connection,"IDLE_TIMEOUT",null,1001);
            else if(validate)active(connection);
        }catch(Exception unavailable){close(connection,1011);}
    }
    @PreDestroy public void shutdown(){for(var connection:connections.values())close(connection,1001);}
}
