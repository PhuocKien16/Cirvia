package vn.cirvia.notifications.service;
import java.time.Instant;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.*;
import vn.cirvia.notifications.repository.ContentNotificationRepository;
@Service public class ContentNotificationWriter {
    public record Created(long notificationId,long recipientId,String type){}
    private final ContentNotificationRepository repository;private final ApplicationEventPublisher events;
    public ContentNotificationWriter(ContentNotificationRepository repository,ApplicationEventPublisher events){this.repository=repository;this.events=events;}
    @Transactional(propagation=Propagation.MANDATORY) public long decision(long recipient,long decision,String type,Instant now){long id=repository.insert(recipient,decision,null,type,now);events.publishEvent(new Created(id,recipient,type));return id;}
    @Transactional(propagation=Propagation.MANDATORY) public long appeal(long recipient,long event,String type,Instant now){long id=repository.insert(recipient,null,event,type,now);events.publishEvent(new Created(id,recipient,type));return id;}
}
