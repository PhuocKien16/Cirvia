package vn.cirvia.notifications.push;
import com.google.auth.oauth2.GoogleCredentials;
import com.google.firebase.*;
import com.google.firebase.messaging.*;
import java.nio.file.*;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
/** No initialization/network/credential lookup until the operator explicitly enables push. */
@Component public class FirebasePushGateway implements PushGateway {
 private static final Logger log=LoggerFactory.getLogger(FirebasePushGateway.class);
 private FirebaseApp app;
 public FirebasePushGateway(@Value("${app.push.enabled:false}") boolean enabled,@Value("${app.push.project-id:}") String project,@Value("${app.push.credentials-path:${GOOGLE_APPLICATION_CREDENTIALS:}}") String credentials){
  if(!enabled){log.info("FCM initialization status=DISABLED");return;}
  if(!project.matches("[a-z][a-z0-9-]{4,61}[a-z0-9]")||credentials.isBlank()){log.warn("FCM initialization status=CONFIGURATION_MISSING");return;}
  try{var path=Path.of(credentials);if(!Files.isRegularFile(path)){log.warn("FCM initialization status=CREDENTIALS_FILE_MISSING");return;}try(var stream=Files.newInputStream(path)){app=FirebaseApp.initializeApp(FirebaseOptions.builder().setProjectId(project).setCredentials(GoogleCredentials.fromStream(stream)).setConnectTimeout(3000).setReadTimeout(10000).build(),"cirvia-push");}log.info("FCM initialization status=READY_SEND_NOT_YET_VERIFIED");}
  catch(Exception ignored){app=null;log.warn("FCM initialization status=CREDENTIALS_INVALID");} // No credential paths, JSON or exception bodies.
 }
 @Override public boolean ready(){return app!=null;}
 static Message message(String token,long event,String kind,long recipient){
  return Message.builder().setToken(token).putAllData(PushGateway.payload(event,kind,recipient))
    .setNotification(Notification.builder().setTitle("Cirvia").setBody(PushAccessService.preview(kind)).build())
    .setAndroidConfig(AndroidConfig.builder().setPriority(AndroidConfig.Priority.HIGH).setTtl(86_400_000).setCollapseKey(kind.equals("CHAT")?"cirvia-chat":kind.equals("CONTENT")?"cirvia-content":"cirvia-social")
     .setNotification(AndroidNotification.builder().setTag("cirvia-"+event).setChannelId("cirvia_activity").setSound("default").setVisibility(AndroidNotification.Visibility.PRIVATE).setColor("#2563EB").setIcon("ic_stat_cirvia").build()).build()).build();
 }
 @Override public Result send(String token,long event,String kind,long recipient){
  if(!ready())return Result.RETRY;
  try {
   FirebaseMessaging.getInstance(app).send(message(token,event,kind,recipient));
   log.info("FCM send event={} kind={} result=ACCEPTED",event,kind);
   return Result.SENT;
  }catch(FirebaseMessagingException failure){var code=failure.getMessagingErrorCode();log.warn("FCM send event={} kind={} result={}",event,kind,code==null?"TRANSPORT_ERROR":code.name());if(code==MessagingErrorCode.UNREGISTERED)return Result.UNREGISTERED;if(code==MessagingErrorCode.INVALID_ARGUMENT||code==MessagingErrorCode.SENDER_ID_MISMATCH)return Result.PERMANENT;return Result.RETRY;}
  catch(RuntimeException failure){log.warn("FCM send event={} kind={} result=INTERNAL_RETRY",event,kind);return Result.RETRY;}
 }
 @jakarta.annotation.PreDestroy public void close(){if(app!=null)app.delete();}
}
