package vn.cirvia.notifications.push;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.*;
import vn.cirvia.auth.service.SessionAuthenticator;
import java.time.*;
@Component public class PushDispatcher {
 private static final org.slf4j.Logger log=org.slf4j.LoggerFactory.getLogger(PushDispatcher.class);
 private final PushRepository repository;private final PushWorkStore store;private final PushGateway gateway;private final PushAccessService access;private final SessionAuthenticator sessions;
 public PushDispatcher(PushRepository repository,PushWorkStore store,PushGateway gateway,PushAccessService access,SessionAuthenticator sessions){this.repository=repository;this.store=store;this.gateway=gateway;this.access=access;this.sessions=sessions;}
 @Scheduled(fixedDelayString="${app.push.dispatch-delay-ms:2000}",initialDelayString="${app.push.initial-delay-ms:10000}") public void tick(){try{runOnce();}catch(RuntimeException ignored){log.warn("FCM worker result=INTERNAL_RETRY");}}
 @Transactional(propagation=Propagation.NOT_SUPPORTED) public void runOnce(){
  if(!gateway.ready()||!repository.ready())return;
  repository.exhausted();for(long id:repository.unexpanded())store.expand(id);
  for(var d:repository.due()){
   if(!store.claim(d))continue;
   try {
    var e=repository.event(d.event()).orElse(null);var t=repository.device(d.token()).orElse(null);
    if(e==null||t==null||!t.enabled()||t.generation()!=d.generation()||t.userId()!=e.recipient()||e.at().isBefore(Instant.now().minus(Duration.ofDays(1)))||!sessions.active(new SessionAuthenticator.Identity(t.userId(),t.sessionHash(),t.expires()))||!access.available(e,true)){store.finish(d,"DROPPED","UNAVAILABLE",false);continue;}
    var result=gateway.send(t.token(),e.id(),e.kind(),e.recipient());
    String state=result==PushGateway.Result.SENT?"SENT":result==PushGateway.Result.RETRY&&d.attempts()<4?"PENDING":"DEAD";
    store.finish(d,state,result.name(),result==PushGateway.Result.UNREGISTERED);
    log.info("FCM delivery event={} kind={} attempt={} result={}",e.id(),e.kind(),d.attempts()+1,result.name());
   }catch(RuntimeException failure){store.finish(d,d.attempts()<4?"PENDING":"DEAD","INTERNAL_RETRY",false);log.warn("FCM delivery event={} attempt={} result=INTERNAL_RETRY",d.event(),d.attempts()+1);}
  }
 }
}
