package vn.cirvia.notifications.push;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import vn.cirvia.auth.service.SessionAuthenticator;
import vn.cirvia.common.exception.*;
import vn.cirvia.common.security.TokenHashUtil;
import vn.cirvia.users.service.UserLockService;
@Service public class PushDeviceService {
 private static final org.slf4j.Logger log=org.slf4j.LoggerFactory.getLogger(PushDeviceService.class);
 private final PushRepository repository;private final SessionAuthenticator sessions;private final UserLockService users;private final PushGateway gateway;
 public PushDeviceService(PushRepository repository,SessionAuthenticator sessions,UserLockService users,PushGateway gateway){this.repository=repository;this.sessions=sessions;this.users=users;this.gateway=gateway;}
 @Transactional(readOnly=true) public java.util.Map<String,Boolean> status(){return java.util.Map.of("schemaReady",repository.ready(),"deliveryConfigured",gateway.ready());}
 public void ready(){if(!repository.ready())throw new vn.cirvia.enforcement.service.EnforcementService.NotReady();}
 private SessionAuthenticator.Identity identity(String bearer){if(bearer==null||!bearer.startsWith("Bearer "))throw new ForbiddenException("Cần phiên đăng nhập hợp lệ.");return sessions.authenticate(bearer.substring(7)).identity();}
 @Transactional public void register(String bearer,String installation,PushModels.Registration request){ready();var id=identity(bearer);users.lockUser(id.userId(),true);id=identity(bearer);String hash=TokenHashUtil.hashToken(request.token());long owner=id.userId();repository.register(vn.cirvia.enforcement.service.EnforcementService.key(installation),hash,request.token(),owner,id.sessionHash(),id.expiresAt());org.springframework.transaction.support.TransactionSynchronizationManager.registerSynchronization(new org.springframework.transaction.support.TransactionSynchronization(){@Override public void afterCommit(){log.info("FCM registration owner={} tokenFingerprint={}",owner,hash.substring(0,12));}});}
 @Transactional public void revoke(String bearer,String installation){ready();var id=identity(bearer);repository.revoke(id.userId(),vn.cirvia.enforcement.service.EnforcementService.key(installation),id.sessionHash());}
}
