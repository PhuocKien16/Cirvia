package vn.cirvia.notifications.event;
import java.time.Instant;
/** Internal IDs only; never carry message/body/media or credentials. */
public final class NotificationEvent {
 private NotificationEvent(){}
 public record Friend(long id,long recipient,long actor){}
 public record Activity(String kind,long source,long actor,long recipient,long postId,Long commentId,Instant at){}
 public record SessionEnded(String hash){@Override public String toString(){return "SessionEnded[redacted]";}}
 public record AllSessionsEnded(long userId){}
}
