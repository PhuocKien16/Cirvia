package vn.cirvia.chat.realtime;

import java.util.*;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.annotation.Configuration;
import org.springframework.http.*;
import org.springframework.http.server.*;
import org.springframework.web.socket.*;
import org.springframework.web.socket.config.annotation.*;
import org.springframework.web.socket.server.HandshakeInterceptor;

@Configuration
@EnableWebSocket
public class ChatWebSocketConfiguration implements WebSocketConfigurer {
    private final ChatSocketHandler handler;
    private final String[] origins;
    public ChatWebSocketConfiguration(ChatSocketHandler handler,@Value("${app.cors.allowed-origins:http://localhost:5173}") String origins){
        this.handler=handler;this.origins=Arrays.stream(origins.split(",")).map(String::trim).filter(s -> !s.isEmpty()).toArray(String[]::new);
        if(this.origins.length==0 || Arrays.stream(this.origins).anyMatch(s -> s.contains("*")))throw new IllegalArgumentException("Chat requires explicit allowed origins");
    }
    @Override public void registerWebSocketHandlers(WebSocketHandlerRegistry registry){
        registry.addHandler(handler,"/ws/chat").setAllowedOrigins(origins).addInterceptors(new HandshakeInterceptor(){
            @Override public boolean beforeHandshake(ServerHttpRequest request,ServerHttpResponse response,WebSocketHandler ignored,Map<String,Object> attributes){
                boolean protocol=request.getHeaders().getOrEmpty("Sec-WebSocket-Protocol").stream().flatMap(s -> Arrays.stream(s.split(",")))
                        .map(String::trim).anyMatch(ChatSocketHandler.PROTOCOL::equals);
                if(request.getURI().getRawQuery()!=null || !protocol){response.setStatusCode(HttpStatus.BAD_REQUEST);return false;}
                attributes.put("chatPeer",request.getRemoteAddress()==null?"unknown":request.getRemoteAddress().getAddress().getHostAddress());return true;
            }
            @Override public void afterHandshake(ServerHttpRequest request,ServerHttpResponse response,WebSocketHandler handler,Exception exception){}
        });
    }
}
