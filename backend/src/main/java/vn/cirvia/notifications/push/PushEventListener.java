package vn.cirvia.notifications.push;
import org.springframework.context.event.EventListener;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.*;
import vn.cirvia.notifications.event.NotificationEvent.*;
import vn.cirvia.notifications.service.ContentNotificationWriter;
import vn.cirvia.chat.event.ChatChange;
import vn.cirvia.enforcement.service.EnforcementService;
import java.time.Instant;
@Component public class PushEventListener {
 private final PushRepository repository;
 public PushEventListener(PushRepository repository){this.repository=repository;}
 @EventListener @Transactional(propagation=Propagation.MANDATORY) public void chat(ChatChange c){if(c.kind()!=ChatChange.Kind.MESSAGE_CREATED||c.messageId()==null||!repository.ready())return;long recipient=c.actorId()==c.lowId()?c.highId():c.lowId();repository.enqueue(EnforcementService.hash("CHAT",c.messageId(),recipient),"CHAT",recipient,c.actorId(),c.messageId(),null,null,c.conversationId(),c.occurredAt());}
 @EventListener @Transactional(propagation=Propagation.MANDATORY) public void friend(Friend e){if(e.recipient()==e.actor()||!repository.ready())return;repository.enqueue(EnforcementService.hash("FRIEND",e.id(),e.recipient()),"FRIEND",e.recipient(),e.actor(),e.id(),null,null,null,Instant.now());}
 @EventListener @Transactional(propagation=Propagation.MANDATORY) public void content(ContentNotificationWriter.Created e){if(!e.type().equals("APPEAL_RECEIVED")&&repository.ready())repository.enqueue(EnforcementService.hash("CONTENT",e.notificationId(),e.recipientId()),"CONTENT",e.recipientId(),null,e.notificationId(),null,null,null,Instant.now());}
 @EventListener @Transactional(propagation=Propagation.MANDATORY) public void activity(Activity e){if(e.actor()==e.recipient()||!repository.ready())return;long bucket=e.kind().equals("COMMENT")?0:e.at().getEpochSecond()/3600;repository.enqueue(EnforcementService.hash(e.kind(),e.source(),e.actor(),e.recipient(),bucket),e.kind(),e.recipient(),e.actor(),e.source(),e.postId(),e.commentId(),null,e.at());}
 @EventListener @Transactional(propagation=Propagation.MANDATORY) public void logout(SessionEnded e){if(repository.ready())repository.revokeSession(e.hash());}
 @EventListener @Transactional(propagation=Propagation.MANDATORY) public void logoutAll(AllSessionsEnded e){if(repository.ready())repository.revokeUser(e.userId());}
}
