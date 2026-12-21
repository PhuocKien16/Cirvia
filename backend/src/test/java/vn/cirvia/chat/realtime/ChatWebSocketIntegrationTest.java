package vn.cirvia.chat.realtime;

import com.fasterxml.jackson.databind.*;
import java.awt.image.BufferedImage;
import java.io.*;
import java.net.*;
import java.net.http.*;
import java.nio.ByteBuffer;
import java.nio.file.*;
import java.security.MessageDigest;
import java.time.*;
import java.util.*;
import java.util.concurrent.*;
import java.util.function.Predicate;
import javax.imageio.ImageIO;
import org.junit.jupiter.api.*;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.web.server.LocalServerPort;
import org.springframework.test.context.*;
import org.springframework.security.authentication.UsernamePasswordAuthenticationToken;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;
import vn.cirvia.auth.entity.UserSession;
import vn.cirvia.auth.repository.UserSessionRepository;
import vn.cirvia.chat.dto.ChatDtos.SendRequest;
import vn.cirvia.chat.service.ChatService;
import vn.cirvia.common.security.*;
import vn.cirvia.users.entity.*;
import vn.cirvia.users.repository.UserRepository;
import static org.junit.jupiter.api.Assertions.*;
import static org.junit.jupiter.api.Assumptions.assumeTrue;

/** Actual loopback HTTP + WebSocket transport and database; no mocked transport or business repository. */
@SpringBootTest(webEnvironment=SpringBootTest.WebEnvironment.RANDOM_PORT,properties={
        "server.address=127.0.0.1","app.bootstrap.seed-demo=false","app.chat.cleanup-enabled=false","app.stories.cleanup-enabled=false",
        "logging.level.root=INFO","logging.level.org.springframework=INFO","logging.level.org.hibernate.SQL=WARN","debug=false"})
@ActiveProfiles("test")
@TestInstance(TestInstance.Lifecycle.PER_CLASS)
class ChatWebSocketIntegrationTest {
    @LocalServerPort int port;
    @Autowired ObjectMapper json;
    @Autowired UserRepository users;
    @Autowired UserSessionRepository sessions;
    @Autowired PasswordEncoder passwords;
    @Autowired ChatService chat;
    @Autowired PlatformTransactionManager transactions;
    private final HttpClient http=HttpClient.newBuilder().connectTimeout(Duration.ofSeconds(3)).build();
    private final List<SocketClient> opened=new CopyOnWriteArrayList<>();
    private String hash;
    private record Account(long id,String token) { @Override public String toString(){return "Account[redacted]";} }
    @DynamicPropertySource static void isolation(DynamicPropertyRegistry properties){
        String url=System.getenv("T28_MYSQL_URL");
        properties.add("spring.flyway.enabled",()->false);
        properties.add("app.moderation.enabled",()->false);properties.add("app.moderation.api-key",()->"");
        if(url==null || url.isBlank()){
            properties.add("spring.datasource.url",()->"jdbc:h2:mem:cirvia_t28;DB_CLOSE_DELAY=-1;MODE=MySQL");
            properties.add("spring.datasource.driver-class-name",()->"org.h2.Driver");
            properties.add("spring.datasource.username",()->"sa");properties.add("spring.datasource.password",()->"");
            properties.add("spring.jpa.hibernate.ddl-auto",()->"create-drop");properties.add("spring.jpa.properties.hibernate.dialect",()->"org.hibernate.dialect.H2Dialect");
        }else{
            if(!url.matches("jdbc:mysql://(?:localhost|127[.]0[.]0[.]1):[0-9]+/cirvia_t27_validation_[a-zA-Z0-9_]+(?:[?].*)?"))throw new IllegalStateException("Only an existing isolated test schema is allowed");
            properties.add("spring.datasource.url",()->url);properties.add("spring.datasource.driver-class-name",()->"com.mysql.cj.jdbc.Driver");
            properties.add("spring.datasource.username",()->System.getenv().getOrDefault("T28_MYSQL_USER","root"));properties.add("spring.datasource.password",()->System.getenv().getOrDefault("T28_MYSQL_PASSWORD",""));
            properties.add("spring.jpa.hibernate.ddl-auto",()->"validate");properties.add("spring.jpa.properties.hibernate.dialect",()->"");
        }
        properties.add("app.chat.private-media-root",()->Path.of(System.getProperty("java.io.tmpdir"),"t28-private-media").toString());
        properties.add("app.chat.ffprobe-path",()->System.getenv().getOrDefault("T27_FFPROBE_PATH",""));
        properties.add("app.chat.ffmpeg-path",()->System.getenv().getOrDefault("T27_FFMPEG_PATH",""));
    }
    @BeforeAll void password(){hash=passwords.encode("RealtimeTest@2026!");}
    @AfterEach void close(){for(var socket:opened)socket.close();opened.clear();}
    private Account account(String label)throws Exception{return account(label,UserRole.USER);}
    private Account account(String label,UserRole role)throws Exception{
        String email="t28-"+UUID.randomUUID()+"@fixture.invalid";var user=users.saveAndFlush(new User(email,hash,label,role));
        return new Account(user.getId(),call(null,"POST","/api/v1/auth/login",Map.of("email",email,"password","RealtimeTest@2026!"),200).path("token").asText());
    }
    private JsonNode call(Account actor,String method,String path,Object body,int status)throws Exception{
        var builder=HttpRequest.newBuilder(URI.create("http://127.0.0.1:"+port+path)).timeout(Duration.ofSeconds(10));
        if(actor!=null)builder.header("Authorization","Bearer "+actor.token());
        builder.header("Content-Type","application/json");
        builder.method(method,body==null?HttpRequest.BodyPublishers.noBody():HttpRequest.BodyPublishers.ofByteArray(json.writeValueAsBytes(body)));
        var result=http.send(builder.build(),HttpResponse.BodyHandlers.ofByteArray());assertEquals(status,result.statusCode(),"HTTP status mismatch; private request/response omitted");
        return result.body().length==0?json.nullNode():json.readTree(result.body());
    }
    private void friends(Account a,Account b)throws Exception{
        var invitation=call(a,"POST","/api/v1/friends/requests",Map.of("receiverId",b.id()),201);
        call(b,"POST","/api/v1/friends/requests/"+invitation.path("requestId").asLong()+"/accept",Map.of("version",invitation.path("version").asLong()),200);
    }
    private long conversation(Account a,Account b)throws Exception{friends(a,b);return call(a,"POST","/api/v1/conversations",Map.of("recipientId",b.id()),201).path("id").asLong();}
    private String path(long id){return "/api/v1/conversations/"+id;}
    private Map<String,Object> text(String key,String body){return Map.of("clientMessageId",key,"type","TEXT","body",body);}
    private SocketClient connect()throws Exception{
        var client=new SocketClient();client.socket=http.newWebSocketBuilder().connectTimeout(Duration.ofSeconds(3)).subprotocols(ChatSocketHandler.PROTOCOL)
                .buildAsync(URI.create("ws://127.0.0.1:"+port+"/ws/chat"),client).get(5,TimeUnit.SECONDS);opened.add(client);return client;
    }
    private SocketClient authenticated(Account actor)throws Exception{var client=connect();client.send(Map.of("type","AUTH","authorization","Bearer "+actor.token()));assertEquals(actor.id(),client.await("AUTHENTICATED").path("userId").asLong());return client;}
    private void subscribe(SocketClient client,long id)throws Exception{client.send(Map.of("type","SUBSCRIBE","conversationId",id));assertEquals(id,client.await("SUBSCRIBED").path("conversationId").asLong());}
    private final class SocketClient implements WebSocket.Listener {
        volatile WebSocket socket;
        final BlockingQueue<JsonNode> frames=new LinkedBlockingQueue<>();
        final CompletableFuture<Integer> closed=new CompletableFuture<>();
        final StringBuilder partial=new StringBuilder();
        @Override public void onOpen(WebSocket webSocket){webSocket.request(1);}
        @Override public CompletionStage<?> onText(WebSocket webSocket,CharSequence data,boolean last){
            try{partial.append(data);if(last){frames.add(json.readTree(partial.toString()));partial.setLength(0);}}
            catch(Exception failure){closed.completeExceptionally(new IllegalStateException("Invalid server JSON"));}
            webSocket.request(1);return CompletableFuture.completedFuture(null);
        }
        @Override public CompletionStage<?> onClose(WebSocket ws,int status,String ignored){closed.complete(status);return CompletableFuture.completedFuture(null);}
        @Override public void onError(WebSocket ws,Throwable ignored){closed.completeExceptionally(new IllegalStateException("WebSocket transport failure"));}
        void send(Object command)throws Exception{socket.sendText(json.writeValueAsString(command),true).get(3,TimeUnit.SECONDS);}
        JsonNode await(String type)throws Exception{return await(frame->frame.path("type").asText().equals(type),Duration.ofSeconds(8));}
        JsonNode await(Predicate<JsonNode> condition,Duration timeout)throws Exception{
            var deferred=new ArrayList<JsonNode>();long until=System.nanoTime()+timeout.toNanos();
            try{while(true){long remaining=until-System.nanoTime();if(remaining<=0)fail("Expected realtime event did not arrive (no private payload logged)");
                var frame=frames.poll(remaining,TimeUnit.NANOSECONDS);if(frame==null)fail("Expected realtime event did not arrive (no private payload logged)");if(condition.test(frame))return frame;deferred.add(frame);}}
            finally{frames.addAll(deferred);}
        }
        void close(){try{if(socket!=null)socket.sendClose(WebSocket.NORMAL_CLOSURE,"test end").get(2,TimeUnit.SECONDS);}catch(Exception ignored){if(socket!=null)socket.abort();}}
    }

    @Test void storyReplyUsesActualPrivateChatEventsUnreadAndRevalidation() throws Exception {
        var a=account("Story author"); var b=account("Story viewer"); var outsider=account("Story outsider"); long cid=conversation(a,b);
        var wa=authenticated(a); subscribe(wa,cid); var wc=authenticated(outsider);
        var bytes=new ByteArrayOutputStream(); ImageIO.write(new BufferedImage(3,2,BufferedImage.TYPE_INT_RGB),"png",bytes); byte[] image=bytes.toByteArray();
        long upload=call(a,"POST","/api/v1/stories/uploads",Map.of("clientUploadId",UUID.randomUUID().toString(),"type","IMAGE","mimeType","image/png","sizeBytes",image.length),201).path("id").asLong();
        var put=HttpRequest.newBuilder(URI.create("http://127.0.0.1:"+port+"/api/v1/stories/uploads/"+upload+"/content"))
                .header("Authorization","Bearer "+a.token()).header("Content-Type","image/png")
                .header("X-Content-SHA256",HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256").digest(image)))
                .PUT(HttpRequest.BodyPublishers.ofByteArray(image)).build();
        assertEquals(200,http.send(put,HttpResponse.BodyHandlers.discarding()).statusCode());
        long story=call(a,"POST","/api/v1/stories",Map.of("clientStoryId",UUID.randomUUID().toString(),"uploadId",upload,"caption","Private Story caption"),201).path("id").asLong();
        var head=HttpRequest.newBuilder(URI.create("http://127.0.0.1:"+port+"/api/v1/stories/"+story+"/content"))
                .header("Authorization","Bearer "+b.token()).method("HEAD",HttpRequest.BodyPublishers.noBody()).build();
        var content=http.send(head,HttpResponse.BodyHandlers.ofByteArray()); assertEquals(200,content.statusCode()); assertEquals(0,content.body().length);
        String key=UUID.randomUUID().toString(); var request=Map.of("clientMessageId",key,"body","Story reply ❤️");
        var sent=call(b,"POST","/api/v1/stories/"+story+"/replies",request,201);
        assertEquals(cid,sent.path("conversationId").asLong()); var event=wa.await("MESSAGE_CREATED").path("data");
        assertEquals("STORY_REPLY",event.path("type").asText()); assertEquals(story,event.path("storyId").asLong());
        assertFalse(event.has("media")); assertFalse(event.has("caption")); assertFalse(event.toString().contains("Private Story caption"));
        assertEquals(1,wa.await("CONVERSATION_UPDATED").path("data").path("unreadCount").asInt());
        assertEquals(sent.path("id"),call(b,"POST","/api/v1/stories/"+story+"/replies",request,200).path("id"));
        assertNull(wa.frames.poll(300,TimeUnit.MILLISECONDS)); assertNull(wc.frames.poll(300,TimeUnit.MILLISECONDS));
        wa.close(); var reconnected=authenticated(a); subscribe(reconnected,cid);
        assertEquals(sent.path("id"),call(a,"GET",path(cid)+"/messages",null,200).path("content").get(0).path("id"));
        call(a,"DELETE","/api/v1/stories/"+story,null,204);
        var preview=call(b,"GET",path(cid)+"/story-replies?messageIds="+sent.path("id").asLong(),null,200).get(0);
        assertFalse(preview.path("available").asBoolean()); assertTrue(preview.path("story").isNull());
        call(b,"GET","/api/v1/stories/"+story+"/content",null,404); call(outsider,"GET",path(cid)+"/messages",null,404);
    }

    @Test @org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable(named="T316_AUDIO_FIXTURE",matches=".+")
    void audioUsesRealHttpAndSocketWithPrivateHeadRangeAndIdempotentReconnect()throws Exception {
        var a=account("Voice A");var b=account("Voice B");var outsider=account("Voice outsider");long id=conversation(a,b);
        var wb=authenticated(b);subscribe(wb,id);var wc=authenticated(outsider);
        byte[] bytes=Files.readAllBytes(Path.of(System.getenv("T316_AUDIO_FIXTURE")));
        long file=call(a,"POST",path(id)+"/attachments",Map.of("clientUploadId",UUID.randomUUID().toString(),
                "type","AUDIO","mimeType","audio/mp4","sizeBytes",bytes.length),201).path("id").asLong();
        String content=path(id)+"/attachments/"+file+"/content";
        var put=HttpRequest.newBuilder(URI.create("http://127.0.0.1:"+port+content))
                .header("Authorization","Bearer "+a.token()).header("Content-Type","audio/mp4")
                .header("X-Content-SHA256",HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256").digest(bytes)))
                .PUT(HttpRequest.BodyPublishers.ofByteArray(bytes)).build();
        assertEquals(200,http.send(put,HttpResponse.BodyHandlers.discarding()).statusCode());
        String key=UUID.randomUUID().toString();var request=Map.of("clientMessageId",key,"type","AUDIO","attachmentId",file);
        var persisted=call(a,"POST",path(id)+"/messages",request,201);
        var event=wb.await("MESSAGE_CREATED").path("data");assertEquals(persisted.path("id"),event.path("id"));
        assertEquals("AUDIO",event.path("type").asText());assertTrue(event.path("attachment").path("width").isNull());
        assertEquals(1,wb.await("CONVERSATION_UPDATED").path("data").path("unreadCount").asInt());
        var head=HttpRequest.newBuilder(URI.create("http://127.0.0.1:"+port+content))
                .header("Authorization","Bearer "+b.token()).method("HEAD",HttpRequest.BodyPublishers.noBody()).build();
        var response=http.send(head,HttpResponse.BodyHandlers.ofByteArray());assertEquals(200,response.statusCode());assertEquals(0,response.body().length);
        assertEquals("audio/mp4",response.headers().firstValue("Content-Type").orElseThrow());
        var range=HttpRequest.newBuilder(head.uri()).header("Authorization","Bearer "+b.token()).header("Range","bytes=0-7").GET().build();
        var partial=http.send(range,HttpResponse.BodyHandlers.ofByteArray());assertEquals(206,partial.statusCode());assertEquals(8,partial.body().length);
        assertEquals(persisted.path("id"),call(a,"POST",path(id)+"/messages",request,200).path("id"));
        assertNull(wb.frames.poll(300,TimeUnit.MILLISECONDS));assertNull(wc.frames.poll(300,TimeUnit.MILLISECONDS));
        wb.close();var reconnect=authenticated(b);subscribe(reconnect,id);
        assertEquals("AUDIO",call(b,"GET",path(id)+"/messages",null,200).path("content").get(0).path("type").asText());
        var read=call(b,"PATCH",path(id)+"/read",Map.of("lastReadMessageId",persisted.path("id").asLong()),200);
        assertEquals(0,read.path("unreadCount").asInt());
    }

    @Test void restPersistenceDeliversUnicodeMessagesSummariesAndReadReceiptsToOnlyThePair()throws Exception{
        var a=account("Realtime A");var b=account("Realtime B");var c=account("Realtime C");long id=conversation(a,b);
        var wa=authenticated(a);var wb=authenticated(b);var wc=authenticated(c);subscribe(wa,id);subscribe(wb,id);
        wc.send(Map.of("type","SUBSCRIBE","conversationId",id));assertEquals("CONVERSATION_UNAVAILABLE",wc.await("ERROR").path("code").asText());
        String body="Xin chào 👩🏽‍💻 👨‍👩‍👧‍👦 🇻🇳 ❤️ e\u0301";String key=UUID.randomUUID().toString();
        var persisted=call(a,"POST",path(id)+"/messages",text(key,body),201);
        var received=wb.await("MESSAGE_CREATED");assertEquals(persisted.path("id"),received.path("data").path("id"));assertEquals(body,received.path("data").path("body").asText());assertEquals(key,received.path("data").path("clientMessageId").asText());
        assertEquals(1,wb.await("CONVERSATION_UPDATED").path("data").path("unreadCount").asInt());assertEquals(0,wa.await("CONVERSATION_UPDATED").path("data").path("unreadCount").asInt());
        var read=call(b,"PATCH",path(id)+"/read",Map.of("lastReadMessageId",persisted.path("id").asLong()),200);
        var receipt=wa.await("MESSAGE_READ");assertEquals(b.id(),receipt.path("data").path("readerId").asLong());assertEquals(read.path("lastReadSequence"),receipt.path("data").path("lastReadSequence"));
        wb.await(frame->frame.path("type").asText().equals("CONVERSATION_UPDATED") && frame.path("data").path("unreadCount").asLong()==0,Duration.ofSeconds(8));
        assertEquals(1,call(b,"GET",path(id)+"/messages",null,200).path("content").size());assertNull(wc.frames.poll(300,TimeUnit.MILLISECONDS));
        var response=call(b,"POST",path(id)+"/messages",text(UUID.randomUUID().toString(),"Phản hồi 👍🏽"),201);
        assertEquals(response.path("body"),wa.await(frame->frame.path("type").asText().equals("MESSAGE_CREATED") && frame.path("data").path("id").equals(response.path("id")),Duration.ofSeconds(8)).path("data").path("body"));
    }
    @Test void retriesRollbackAndReconnectUseRestWithoutPhantomsOrDuplicateRows()throws Exception{
        var a=account("Retry A");var b=account("Retry B");long id=conversation(a,b);var wb=authenticated(b);subscribe(wb,id);
        String key=UUID.randomUUID().toString();var first=call(a,"POST",path(id)+"/messages",text(key,"Once"),201);var event=wb.await("MESSAGE_CREATED");wb.await("CONVERSATION_UPDATED");
        assertEquals(first.path("id"),call(a,"POST",path(id)+"/messages",text(key,"Once"),200).path("id"));
        call(a,"POST",path(id)+"/messages",text(key,"Conflict"),409);
        TransactionTemplate tx=new TransactionTemplate(transactions);tx.setIsolationLevel(org.springframework.transaction.TransactionDefinition.ISOLATION_READ_COMMITTED);
        tx.executeWithoutResult(status->{chat.send(a.id(),id,new SendRequest(UUID.randomUUID().toString(),"TEXT","Rollback",null));status.setRollbackOnly();});
        assertNull(wb.frames.poll(500,TimeUnit.MILLISECONDS));assertEquals(1,call(b,"GET",path(id)+"/messages",null,200).path("content").size());
        assertEquals(first.path("id").asLong(),event.path("data").path("id").asLong());wb.close();
        var offline=call(a,"POST",path(id)+"/messages",text(UUID.randomUUID().toString(),"While offline"),201);
        var reconnected=authenticated(b);subscribe(reconnected,id);var history=call(b,"GET",path(id)+"/messages",null,200).path("content");
        assertEquals(2,history.size());assertEquals(offline.path("id"),history.get(0).path("id"));assertNull(reconnected.frames.poll(300,TimeUnit.MILLISECONDS));
    }
    @Test void missingInvalidExpiredAndRevokedCredentialsCannotUseSubscriptions()throws Exception{
        var a=account("Auth A");var b=account("Auth B");long id=conversation(a,b);
        var missing=connect();missing.send(Map.of("type","SUBSCRIBE","conversationId",id));assertEquals("AUTH_REQUIRED",missing.await("ERROR").path("code").asText());assertEquals(4401,missing.closed.get(5,TimeUnit.SECONDS));
        var invalid=connect();invalid.send(Map.of("type","AUTH","authorization","Bearer invalid.test.token"));assertEquals("AUTH_INVALID",invalid.await("ERROR").path("code").asText());
        User user=users.findById(a.id()).orElseThrow();var principal=UserPrincipal.create(user);
        String expired=new JwtTokenProvider("cirviaTestSecretKeyMustBeAtLeast32BytesLengthForHmacSha256!",-1000).generateToken(new UsernamePasswordAuthenticationToken(principal,null,principal.getAuthorities()));
        var old=connect();old.send(Map.of("type","AUTH","authorization","Bearer "+expired));assertEquals("AUTH_EXPIRED",old.await("ERROR").path("code").asText());
        var valid=authenticated(a);subscribe(valid,id);call(a,"POST","/api/v1/auth/logout",null,204);valid.send(Map.of("type","PING"));assertTrue(Set.of("AUTH_REVOKED","AUTH_EXPIRED").contains(valid.await("ERROR").path("code").asText()));assertEquals(4401,valid.closed.get(5,TimeUnit.SECONDS));
        call(a,"GET",path(id),null,401);
    }
    @Test void blockedHistoryPolicyAndAdminIsolationRemainTheT27Rules()throws Exception{
        var a=account("Block A");var b=account("Block B");var admin=account("Block Admin",UserRole.ADMIN);long id=conversation(a,b);
        var wa=authenticated(a);var wb=authenticated(b);var wc=authenticated(admin);subscribe(wa,id);subscribe(wb,id);
        wc.send(Map.of("type","SUBSCRIBE","conversationId",id));assertEquals("CONVERSATION_UNAVAILABLE",wc.await("ERROR").path("code").asText());
        call(b,"POST","/api/v1/users/"+a.id()+"/block",null,200);
        wb.send(Map.of("type","SUBSCRIBE","conversationId",id));wb.await("SUBSCRIBED");
        call(a,"POST",path(id)+"/messages",text(UUID.randomUUID().toString(),"Denied"),403);
        wc.send(Map.of("type","SEND","conversationId",id));assertEquals("ACTION_UNSUPPORTED",wc.await("ERROR").path("code").asText());
        assertEquals(0,call(a,"GET",path(id)+"/messages",null,200).path("content").size());assertFalse(call(a,"GET",path(id),null,200).path("peer").path("available").asBoolean());
    }
    @Test void suspendedAccountAndUnfinishedAuthenticationAreDisconnected()throws Exception{
        var a=account("Suspended socket");var socket=authenticated(a);var user=users.findById(a.id()).orElseThrow();
        user.setStatus(UserStatus.SUSPENDED);users.saveAndFlush(user);socket.send(Map.of("type","PING"));
        assertEquals("AUTH_REVOKED",socket.await("ERROR").path("code").asText());assertEquals(4401,socket.closed.get(5,TimeUnit.SECONDS));
        var silent=connect();assertEquals("AUTH_TIMEOUT",silent.await("ERROR").path("code").asText());assertEquals(4401,silent.closed.get(5,TimeUnit.SECONDS));
    }
    @Test void duplicateReadAcknowledgementDoesNotEmitASecondReceiptOrChangeCounters()throws Exception{
        var a=account("Read once A");var b=account("Read once B");long id=conversation(a,b);var socket=authenticated(a);subscribe(socket,id);
        var message=call(a,"POST",path(id)+"/messages",text(UUID.randomUUID().toString(),"Read once"),201);socket.await("MESSAGE_CREATED");socket.await("CONVERSATION_UPDATED");
        var request=Map.of("lastReadMessageId",message.path("id").asLong());var first=call(b,"PATCH",path(id)+"/read",request,200);
        socket.await("MESSAGE_READ");socket.await("CONVERSATION_UPDATED");
        var replay=call(b,"PATCH",path(id)+"/read",request,200);assertEquals(first,replay);assertNull(socket.frames.poll(500,TimeUnit.MILLISECONDS));
    }
    @Test void originQueryAndProtocolGuardsRejectUnsafeHandshakes()throws Exception{
        for(var entry:List.of(Map.entry("/ws/chat?access_token=forbidden",""),Map.entry("/ws/chat","https://untrusted.invalid"))){
            var builder=http.newWebSocketBuilder().subprotocols(ChatSocketHandler.PROTOCOL);if(!entry.getValue().isEmpty())builder.header("Origin",entry.getValue());
            var failed=assertThrows(ExecutionException.class,()->builder.buildAsync(URI.create("ws://127.0.0.1:"+port+entry.getKey()),new SocketClient()).get(5,TimeUnit.SECONDS));
            assertInstanceOf(WebSocketHandshakeException.class,failed.getCause());
        }
        assertThrows(ExecutionException.class,()->http.newWebSocketBuilder().buildAsync(URI.create("ws://127.0.0.1:"+port+"/ws/chat"),new SocketClient()).get(5,TimeUnit.SECONDS));
    }
    @Test void connectionExpiryAndBinaryFramesDoNotBypassAuthentication()throws Exception{
        var a=account("Expiry A");User user=users.findById(a.id()).orElseThrow();var principal=UserPrincipal.create(user);
        String shortToken=new JwtTokenProvider("cirviaTestSecretKeyMustBeAtLeast32BytesLengthForHmacSha256!",4000).generateToken(new UsernamePasswordAuthenticationToken(principal,null,principal.getAuthorities()));
        sessions.saveAndFlush(new UserSession(UUID.randomUUID().toString(),user,TokenHashUtil.hashToken(shortToken),Instant.now().plusSeconds(30)));
        var timed=authenticated(new Account(a.id(),shortToken));assertEquals("AUTH_EXPIRED",timed.await("ERROR").path("code").asText());assertEquals(4401,timed.closed.get(5,TimeUnit.SECONDS));
        var binary=authenticated(a);binary.socket.sendBinary(ByteBuffer.wrap(new byte[]{1,2,3}),true).join();assertEquals(1003,binary.closed.get(5,TimeUnit.SECONDS));
    }
    @Test void imageAndVideoEventsContainOnlyActualProtectedMetadata()throws Exception{
        var a=account("Media A");var b=account("Media B");long id=conversation(a,b);var wb=authenticated(b);subscribe(wb,id);
        var bytes=new ByteArrayOutputStream();ImageIO.write(new BufferedImage(3,2,BufferedImage.TYPE_INT_RGB),"png",bytes);
        media(a,b,wb,id,bytes.toByteArray(),"IMAGE","image/png");
        String video=System.getenv("T27_VIDEO_FIXTURE");assumeTrue(video!=null && Files.exists(Path.of(video)),"Real MP4 fixture not configured");
        media(a,b,wb,id,Files.readAllBytes(Path.of(video)),"VIDEO","video/mp4");
    }
    private void media(Account a,Account b,SocketClient receiver,long id,byte[] bytes,String type,String mime)throws Exception{
        long upload=call(a,"POST",path(id)+"/attachments",Map.of("clientUploadId",UUID.randomUUID().toString(),"type",type,"mimeType",mime,"sizeBytes",bytes.length),201).path("id").asLong();
        String hash=HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256").digest(bytes));String content=path(id)+"/attachments/"+upload+"/content";
        var request=HttpRequest.newBuilder(URI.create("http://127.0.0.1:"+port+content)).header("Authorization","Bearer "+a.token()).header("Content-Type",mime).header("X-Content-SHA256",hash).PUT(HttpRequest.BodyPublishers.ofByteArray(bytes)).build();
        assertEquals(200,http.send(request,HttpResponse.BodyHandlers.discarding()).statusCode());call(b,"GET",content,null,404);
        var sent=call(a,"POST",path(id)+"/messages",Map.of("clientMessageId",UUID.randomUUID().toString(),"type",type,"attachmentId",upload),201);
        var event=receiver.await(frame->frame.path("type").asText().equals("MESSAGE_CREATED") && frame.path("data").path("id").equals(sent.path("id")),Duration.ofSeconds(8));
        assertEquals(type,event.path("data").path("type").asText());assertEquals(upload,event.path("data").path("attachment").path("id").asLong());assertTrue(event.path("data").path("attachment").path("contentPath").asText().startsWith("/api/v1/conversations/"));
        String serialized=json.writeValueAsString(event);for(String forbidden:List.of("storageKey","sha256","base64","data:","token=",".bin","password","authorization"))assertFalse(serialized.contains(forbidden));
        var download=http.send(HttpRequest.newBuilder(URI.create("http://127.0.0.1:"+port+content)).header("Authorization","Bearer "+b.token()).GET().build(),HttpResponse.BodyHandlers.ofByteArray());assertEquals(200,download.statusCode());assertArrayEquals(bytes,download.body());
    }
    @Test void sharedPostEventsUseCommittedReferenceAndUnreadWithoutPreviewSnapshotOrRetryEvent()throws Exception{
        var a=account("Share socket A");var b=account("Share socket B");long id=conversation(a,b);
        long postId=call(a,"POST","/api/v1/posts",Map.of("text","Never embed this preview"),201).path("id").asLong();
        var socket=authenticated(b);subscribe(socket,id);
        var request=Map.of("clientMessageId",UUID.randomUUID().toString(),"type","SHARED_POST","sharedPostId",postId);
        var persisted=call(a,"POST",path(id)+"/messages",request,201);
        var event=socket.await("MESSAGE_CREATED").path("data");assertEquals(persisted.path("id"),event.path("id"));
        assertEquals(postId,event.path("sharedPostId").asLong());assertEquals("SHARED_POST",event.path("type").asText());
        assertTrue(event.path("body").isNull());assertFalse(event.toString().contains("Never embed"));
        assertEquals(1,socket.await("CONVERSATION_UPDATED").path("data").path("unreadCount").asInt());
        call(a,"POST",path(id)+"/messages",request,200);assertNull(socket.frames.poll(500,TimeUnit.MILLISECONDS));
        call(b,"PATCH",path(id)+"/read",Map.of("lastReadMessageId",persisted.path("id").asLong()),200);
        socket.await("MESSAGE_READ");assertEquals(0,socket.await("CONVERSATION_UPDATED").path("data").path("unreadCount").asInt());
    }
}
