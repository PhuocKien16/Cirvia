package vn.cirvia.chat.realtime;

import jakarta.annotation.PreDestroy;
import java.util.concurrent.*;
import org.slf4j.*;
import org.springframework.stereotype.Component;
import org.springframework.transaction.event.*;
import vn.cirvia.chat.event.ChatChange;

@Component
public class ChatRealtimePublisher {
    private static final Logger log=LoggerFactory.getLogger(ChatRealtimePublisher.class);
    private final ChatSocketHandler sockets;
    private final ThreadPoolExecutor delivery=new ThreadPoolExecutor(2,2,0,TimeUnit.SECONDS,new ArrayBlockingQueue<>(256),r -> {
        var thread=new Thread(r,"chat-realtime-delivery");thread.setDaemon(true);return thread;
    },new ThreadPoolExecutor.AbortPolicy());
    public ChatRealtimePublisher(ChatSocketHandler sockets){this.sockets=sockets;}
    @TransactionalEventListener(phase=TransactionPhase.AFTER_COMMIT)
    public void committed(ChatChange change){
        try {
            if(sockets.hasRecipients(change))delivery.execute(()->{
                try{sockets.deliver(change);}catch(Exception ignored){log.warn("Chat realtime delivery failed; REST remains authoritative.");}
            });
        }catch(RejectedExecutionException full){sockets.resync(change);log.warn("Chat realtime queue full; REST resync required.");}
        catch(Exception ignored){log.warn("Chat realtime scheduling unavailable; REST remains authoritative.");}
    }
    @PreDestroy public void stop(){delivery.shutdownNow();}
}
