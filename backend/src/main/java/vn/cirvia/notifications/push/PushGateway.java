package vn.cirvia.notifications.push;
import java.util.Map;
public interface PushGateway {
 enum Result { SENT,UNREGISTERED,RETRY,PERMANENT }
 boolean ready();
 Result send(String token,long eventId,String kind,long recipient);
 static Map<String,String> payload(long eventId,String kind,long recipient){return Map.of("v","1","eventId",Long.toString(eventId),"kind",kind,"recipientId",Long.toString(recipient));}
}
