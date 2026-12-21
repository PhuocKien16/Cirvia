package vn.cirvia.notifications;
import com.fasterxml.jackson.databind.*;
import java.nio.file.*;
import java.nio.charset.StandardCharsets;
import java.util.*;
import java.time.*;
import org.junit.jupiter.api.*;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.ValueSource;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.autoconfigure.web.servlet.*;
import org.springframework.boot.test.mock.mockito.MockBean;
import org.springframework.core.io.ByteArrayResource;
import org.springframework.http.*;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.datasource.init.ScriptUtils;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;
import vn.cirvia.notifications.push.*;
import vn.cirvia.posts.entity.*;
import vn.cirvia.posts.repository.PostRepository;
import vn.cirvia.users.entity.*;
import vn.cirvia.users.repository.UserRepository;
import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

/** All FCM delivery is MOCKED. Actual REST, transactions, SQL, auth and source policies. */
@SpringBootTest(properties={"spring.datasource.url=jdbc:h2:mem:t3110Push;DB_CLOSE_DELAY=-1;MODE=MySQL","app.push.initial-delay-ms=3600000","app.moderation.dispatch-delay-ms=3600000"})
@AutoConfigureMockMvc(print=MockMvcPrint.NONE) @ActiveProfiles("test") @TestInstance(TestInstance.Lifecycle.PER_CLASS)
class PushIntegrationTest {
 @Autowired MockMvc mvc;@Autowired ObjectMapper json;@Autowired JdbcTemplate jdbc;@Autowired PostRepository posts;@Autowired UserRepository users;@Autowired PushDispatcher worker;@Autowired PlatformTransactionManager transactions;
 @MockBean PushGateway gateway;
 String owner,other,admin;User author,peer;String installation;
 @DynamicPropertySource static void isolatedMysql(DynamicPropertyRegistry properties){
  String url=System.getenv("T3110_MYSQL_URL");if(url==null||url.isBlank())return;
  if(!url.matches("jdbc:mysql://(?:localhost|127[.]0[.]0[.]1):3306/cirvia_t3110_e2e_[a-z0-9_]+(?:[?].*)?"))throw new IllegalStateException("FRESH_SYNTHETIC_DB_REQUIRED");
  properties.add("spring.datasource.url",()->url);properties.add("spring.datasource.username",()->System.getenv().getOrDefault("T3110_MYSQL_USER","root"));properties.add("spring.datasource.password",()->System.getenv().getOrDefault("T3110_MYSQL_PASSWORD",""));properties.add("spring.datasource.driver-class-name",()->"com.mysql.cj.jdbc.Driver");properties.add("spring.jpa.hibernate.ddl-auto",()->"validate");properties.add("spring.jpa.properties.hibernate.dialect",()->"");
 }
 @BeforeAll void schema()throws Exception{
  if(System.getenv("T3110_MYSQL_URL")==null)for(String file:List.of("../project/docs/decisions/0045-t31_9-enforcement-appeals-proposal.sql","src/main/resources/db/migration/V20__android_push.sql")){
   String ddl=Files.readString(Path.of(file),StandardCharsets.UTF_8).replaceAll(" CHARACTER SET ascii COLLATE ascii_bin","").replace(" ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci","");try(var c=jdbc.getDataSource().getConnection()){ScriptUtils.executeSqlScript(c,new ByteArrayResource(ddl.getBytes(StandardCharsets.UTF_8)));}
  }
  author=users.findByEmail("user@cirvia.vn").orElseThrow();peer=users.saveAndFlush(new User("push-peer-"+UUID.randomUUID()+"@fixture.invalid",new org.springframework.security.crypto.bcrypt.BCryptPasswordEncoder(12).encode("PushFixture@2026!"),"Push fixture",UserRole.USER));
 }
 @BeforeEach void resetDelivery()throws Exception{reset(gateway);when(gateway.ready()).thenReturn(false);when(gateway.send(anyString(),anyLong(),anyString(),anyLong())).thenReturn(PushGateway.Result.SENT);jdbc.update("delete from push_deliveries");jdbc.update("delete from push_events");jdbc.update("delete from push_device_tokens");jdbc.update("delete from user_blocks where (blocker_id=? and blocked_id=?) or (blocker_id=? and blocked_id=?)",author.getId(),peer.getId(),peer.getId(),author.getId());owner=login("user@cirvia.vn","User@Cirvia2026!");other=login(peer.getEmail(),"PushFixture@2026!");admin=login("admin@cirvia.vn","Admin@Cirvia2026!");installation=UUID.randomUUID().toString();}
 JsonNode call(String method,String path,String token,Object body,int expected)throws Exception{var req=org.springframework.test.web.servlet.request.MockMvcRequestBuilders.request(HttpMethod.valueOf(method),path);if(token!=null)req.header("Authorization","Bearer "+token);if(body!=null)req.contentType(MediaType.APPLICATION_JSON).content(json.writeValueAsBytes(body));var res=mvc.perform(req).andExpect(status().is(expected)).andReturn().getResponse();return res.getContentAsByteArray().length==0?json.nullNode():json.readTree(res.getContentAsByteArray());}
 String login(String email,String password)throws Exception{return call("POST","/api/v1/auth/login",null,Map.of("email",email,"password",password),200).path("token").asText();}
 void register(String token,String installation,String value)throws Exception{call("PUT","/api/v1/push/devices/"+installation,token,Map.of("token",value),204);}
 String fixtureToken(){return "MOCKED-FCM-FIXTURE-"+UUID.randomUUID();}
 Post article(){return posts.saveAndFlush(new Post(author,"Private source fixture — must never occur in push",null,null));}
 Map<String,Object> hideCommand(String key){return Map.of("commandKey",key,"action","HIDE","expectedRevision",0,"reason","Private public-reason fixture; exclude from push");}
 void hide(Post p,String key)throws Exception{call("POST","/api/v1/admin/posts/"+p.getId()+"/enforcement",admin,hideCommand(key),200);}
 long events(){return jdbc.queryForObject("select count(*) from push_events",Long.class);}
 void deliver(){when(gateway.ready()).thenReturn(true);worker.runOnce();}
 @Test void tokenApiRequiresAuthRejectsOwnerInjectionAndNeverReturnsToken()throws Exception{
  call("PUT","/api/v1/push/devices/"+installation,null,Map.of("token",fixtureToken()),403);
  call("PUT","/api/v1/push/devices/"+installation,owner,Map.of("token",fixtureToken(),"userId",peer.getId()),400);
  register(owner,installation,fixtureToken());assertEquals(author.getId(),jdbc.queryForObject("select user_id from push_device_tokens",Long.class));assertFalse(call("GET","/api/v1/push/status",owner,null,200).has("token"));
 }
 @Test void refreshAndAccountSwitchHaveOneOwnerAndOldOwnerCannotRevokeNewSession()throws Exception{
  String token=fixtureToken();register(owner,installation,token);long generation=jdbc.queryForObject("select generation from push_device_tokens",Long.class);register(owner,installation,token);assertEquals(generation,jdbc.queryForObject("select generation from push_device_tokens",Long.class));
  register(other,installation,token);assertEquals(1,jdbc.queryForObject("select count(*) from push_device_tokens",Integer.class));assertEquals(peer.getId(),jdbc.queryForObject("select user_id from push_device_tokens",Long.class));assertTrue(jdbc.queryForObject("select generation from push_device_tokens",Long.class)>generation);
  call("DELETE","/api/v1/push/devices/"+installation,owner,null,204);assertTrue(jdbc.queryForObject("select enabled from push_device_tokens",Boolean.class));call("DELETE","/api/v1/push/devices/"+installation,other,null,204);assertFalse(jdbc.queryForObject("select enabled from push_device_tokens",Boolean.class));
 }
 @Test void tokenHeartbeatAfterEventMustNotLosePendingPush()throws Exception{
  String token=fixtureToken();register(owner,installation,token);
  var firstRegistration=jdbc.queryForObject("select registered_at from push_device_tokens",java.sql.Timestamp.class);
  hide(article(),UUID.randomUUID().toString());
  register(owner,installation,token); // App resume/token callback before the worker's next tick.
  assertEquals(firstRegistration,jdbc.queryForObject("select registered_at from push_device_tokens",java.sql.Timestamp.class),"An unchanged token/session must retain its eligibility time");
  deliver();verify(gateway).send(eq(token),anyLong(),eq("CONTENT"),eq(author.getId()));
 }
 @Test void friendRequestCreatedTargetsReceiverDevicesAndPendingRetryIsDeduplicated()throws Exception{
  // Each friendship scenario uses its own pair; do not depend on JUnit method order.
  peer=users.saveAndFlush(new User("push-friend-"+UUID.randomUUID()+"@fixture.invalid",new org.springframework.security.crypto.bcrypt.BCryptPasswordEncoder(12).encode("PushFixture@2026!"),"Friend fixture",UserRole.USER));other=login(peer.getEmail(),"PushFixture@2026!");
  String a=fixtureToken(),b=fixtureToken(),sender=fixtureToken();
  register(owner,installation,a);register(owner,UUID.randomUUID().toString(),b);register(other,UUID.randomUUID().toString(),sender);
  call("POST","/api/v1/friends/requests",other,Map.of("receiverId",author.getId()),201);
  call("POST","/api/v1/friends/requests",other,Map.of("receiverId",author.getId()),409);
  assertEquals(1,events());assertEquals(author.getId(),jdbc.queryForObject("select recipient_id from push_events",Long.class));
  verify(gateway,never()).send(anyString(),anyLong(),anyString(),anyLong());deliver();worker.runOnce();
  verify(gateway).send(eq(a),anyLong(),eq("FRIEND"),eq(author.getId()));verify(gateway).send(eq(b),anyLong(),eq("FRIEND"),eq(author.getId()));
  verify(gateway,never()).send(eq(sender),anyLong(),anyString(),anyLong());
 }
 @Test void postReactionAddedNotifiesAuthorOnlyAndSuppressesSelfAndReplay()throws Exception{
  String authorToken=fixtureToken(),actorToken=fixtureToken();register(owner,installation,authorToken);register(other,UUID.randomUUID().toString(),actorToken);
  var p=article();String path="/api/v1/posts/"+p.getId()+"/reaction";
  call("PUT",path,owner,Map.of("type","LOVE"),200);assertEquals(0,events());
  call("PUT",path,other,Map.of("type","LIKE"),200);call("PUT",path,other,Map.of("type","LIKE"),200);assertEquals(1,events());
  deliver();worker.runOnce();verify(gateway).send(eq(authorToken),anyLong(),eq("POST_REACTION"),eq(author.getId()));verify(gateway,never()).send(eq(actorToken),anyLong(),anyString(),anyLong());
  long event=jdbc.queryForObject("select id from push_events",Long.class);assertEquals(p.getId(),call("GET","/api/v1/push/events/"+event,owner,null,200).path("referenceId").asLong());call("GET","/api/v1/push/events/"+event,other,null,404);
 }
 @Test void sameTokenHeartbeatDoesNotBackfillEventsBeforeNewOwnership()throws Exception{
  String token=fixtureToken();register(other,installation,token);hide(article(),UUID.randomUUID().toString());
  register(owner,installation,token);deliver();verify(gateway,never()).send(anyString(),anyLong(),anyString(),anyLong());
 }
 @ParameterizedTest @ValueSource(strings={"ACCEPTED","REJECTED"})
 void appealDecisionFinalizedDeliversOutcomeOnceToOwnerAfterCommit(String outcome)throws Exception{
  var p=article();hide(p,UUID.randomUUID().toString());
  long decision=jdbc.queryForObject("select id from enforcement_decisions where case_id=(select id from enforcement_cases where post_id=?) and action='HIDE'",Long.class,p.getId());
  String token=fixtureToken();register(owner,installation,token);register(other,UUID.randomUUID().toString(),fixtureToken());register(admin,UUID.randomUUID().toString(),fixtureToken());
  long before=events();var appeal=call("POST","/api/v1/enforcement-decisions/"+decision+"/appeals",owner,Map.of("commandKey",UUID.randomUUID().toString(),"reason","Synthetic owner context"),200);assertEquals(before,events());
  String path="/api/v1/admin/appeals/"+appeal.path("id").asLong()+"/review";var review=Map.of("commandKey",UUID.randomUUID().toString(),"expectedRevision",0,"outcome",outcome,"reason","Synthetic reviewed context");
  new TransactionTemplate(transactions).executeWithoutResult(tx->{try{call("POST",path,admin,review,200);deliver();verify(gateway,never()).send(anyString(),anyLong(),anyString(),anyLong());tx.setRollbackOnly();}catch(Exception failure){throw new RuntimeException(failure);}});
  assertEquals(before,events());assertEquals(PostVisibility.HIDDEN,posts.findById(p.getId()).orElseThrow().getVisibility());
  call("POST",path,admin,review,200);call("POST",path,admin,review,200);assertEquals(before+1,events());
  assertEquals(outcome.equals("ACCEPTED")?PostVisibility.PUBLISHED:PostVisibility.HIDDEN,posts.findById(p.getId()).orElseThrow().getVisibility());
  String type=outcome.equals("ACCEPTED")?"APPEAL_ACCEPTED":"APPEAL_REJECTED";
  assertEquals(1,jdbc.queryForObject("select count(*) from content_notifications where recipient_id=? and type=? and appeal_event_id in (select id from content_appeal_events where appeal_id=?)",Integer.class,author.getId(),type,appeal.path("id").asLong()));
  deliver();worker.runOnce();verify(gateway).send(eq(token),anyLong(),eq("CONTENT"),eq(author.getId()));verify(gateway,times(1)).send(anyString(),anyLong(),anyString(),anyLong());
  long event=jdbc.queryForObject("select max(id) from push_events",Long.class);assertEquals(decision,call("GET","/api/v1/push/events/"+event,owner,null,200).path("referenceId").asLong());call("GET","/api/v1/push/events/"+event,other,null,404);call("GET","/api/v1/push/events/"+event,admin,null,404);
 }
 @Test void committedAdminDecisionDeliversOncePerDeviceAndRetryCreatesNoExtraEvents()throws Exception{
  register(owner,installation,fixtureToken());register(owner,UUID.randomUUID().toString(),fixtureToken());var p=article();String key=UUID.randomUUID().toString();hide(p,key);hide(p,key);assertEquals(1,events());verify(gateway,never()).send(anyString(),anyLong(),anyString(),anyLong());deliver();worker.runOnce();verify(gateway,times(2)).send(anyString(),anyLong(),eq("CONTENT"),eq(author.getId()));assertEquals(2,jdbc.queryForObject("select count(*) from push_deliveries where status='SENT'",Integer.class));
  long id=jdbc.queryForObject("select id from push_events",Long.class);call("GET","/api/v1/push/events/"+id,other,null,404);assertEquals("DECISION",call("GET","/api/v1/push/events/"+id,owner,null,200).path("kind").asText());assertEquals(Set.of("v","eventId","kind","recipientId"),PushGateway.payload(id,"CONTENT",author.getId()).keySet());
 }
 @Test void rollbackNeverSendsOrPersistsOutboxEvenWhenGatewayIsReady()throws Exception{
  register(owner,installation,fixtureToken());when(gateway.ready()).thenReturn(true);var p=article();new TransactionTemplate(transactions).executeWithoutResult(status->{try{hide(p,UUID.randomUUID().toString());worker.runOnce();verify(gateway,never()).send(anyString(),anyLong(),anyString(),anyLong());status.setRollbackOnly();}catch(Exception e){throw new RuntimeException(e);}});assertEquals(0,events());assertEquals(PostVisibility.PUBLISHED,posts.findById(p.getId()).orElseThrow().getVisibility());worker.runOnce();verify(gateway,never()).send(anyString(),anyLong(),anyString(),anyLong());
 }
 @Test void revokedSessionAndTokenGenerationStopPendingDelivery()throws Exception{
  register(owner,installation,fixtureToken());hide(article(),UUID.randomUUID().toString());register(other,installation,fixtureToken());deliver();verify(gateway,never()).send(anyString(),anyLong(),anyString(),anyLong());
  register(owner,installation,fixtureToken());hide(article(),UUID.randomUUID().toString());call("POST","/api/v1/auth/logout",owner,null,204);assertFalse(jdbc.queryForObject("select enabled from push_device_tokens where installation_id=?",Boolean.class,installation));worker.runOnce();verify(gateway,never()).send(anyString(),anyLong(),anyString(),anyLong());
 }
 @Test void fcmDownRetriesAtMostFiveTimesWithoutChangingSourceVisibility()throws Exception{
  register(owner,installation,fixtureToken());var p=article();hide(p,UUID.randomUUID().toString());when(gateway.send(anyString(),anyLong(),anyString(),anyLong())).thenReturn(PushGateway.Result.RETRY);for(int i=0;i<7;i++){jdbc.update("update push_deliveries set next_at='2000-01-01 00:00:00.000000'");deliver();}verify(gateway,times(5)).send(anyString(),anyLong(),anyString(),anyLong());assertEquals("DEAD",jdbc.queryForObject("select status from push_deliveries",String.class));assertEquals(PostVisibility.HIDDEN,posts.findById(p.getId()).orElseThrow().getVisibility());
 }
 @Test void unregisteredDisablesOnlyTheMatchingTokenGeneration()throws Exception{
  register(owner,installation,fixtureToken());register(other,UUID.randomUUID().toString(),fixtureToken());hide(article(),UUID.randomUUID().toString());when(gateway.send(anyString(),anyLong(),anyString(),anyLong())).thenReturn(PushGateway.Result.UNREGISTERED);deliver();assertEquals(0,jdbc.queryForObject("select count(*) from push_device_tokens where user_id=? and enabled=true",Integer.class,author.getId()));assertEquals(1,jdbc.queryForObject("select count(*) from push_device_tokens where user_id=? and enabled=true",Integer.class,peer.getId()));
 }
 @Test void commentsReactionsGroupingRemovalHiddenAndBlocksFilterInboxBeforePaging()throws Exception{
  var p=article();call("POST","/api/v1/posts/"+p.getId()+"/comments",owner,Map.of("text","Self fixture"),201);assertEquals(0,events());
  long comment=call("POST","/api/v1/posts/"+p.getId()+"/comments",other,Map.of("text","Comment fixture"),201).path("id").asLong();
  for(String type:List.of("LIKE","LOVE","LOVE"))call("PUT","/api/v1/posts/"+p.getId()+"/reaction",other,Map.of("type",type),200);
  assertEquals(2,events());assertEquals(2,call("GET","/api/v1/notifications/activity?size=1",owner,null,200).path("totalElements").asInt());
  call("DELETE","/api/v1/posts/"+p.getId()+"/reaction",other,null,200);assertEquals(1,call("GET","/api/v1/notifications/activity/unread-count",owner,null,200).path("unreadCount").asInt());
  call("POST","/api/v1/users/"+peer.getId()+"/block",owner,null,200);assertEquals(0,call("GET","/api/v1/notifications/activity?size=1",owner,null,200).path("totalElements").asInt());deliver();verify(gateway,never()).send(anyString(),anyLong(),anyString(),anyLong());assertTrue(comment>0);
 }
 @Test void newPostOrAiAnalysisAloneDoesNotCreateEnforcementPush()throws Exception{
  long before=jdbc.queryForObject("select count(*) from content_notifications",Long.class);call("POST","/api/v1/posts",owner,Map.of("text","Synthetic ordinary text for disabled provider"),201);assertEquals(0,events());assertEquals(before,jdbc.queryForObject("select count(*) from content_notifications",Long.class));
 }
 @Test void concurrentWorkersClaimOneDeliveryOnly()throws Exception{
  register(owner,installation,fixtureToken());hide(article(),UUID.randomUUID().toString());when(gateway.ready()).thenReturn(true);var pool=java.util.concurrent.Executors.newFixedThreadPool(2);try{var start=new java.util.concurrent.CountDownLatch(1);var a=pool.submit(()->{start.await();worker.runOnce();return true;});var b=pool.submit(()->{start.await();worker.runOnce();return true;});start.countDown();assertTrue(a.get(20,java.util.concurrent.TimeUnit.SECONDS));assertTrue(b.get(20,java.util.concurrent.TimeUnit.SECONDS));}finally{pool.shutdownNow();}verify(gateway,times(1)).send(anyString(),anyLong(),anyString(),anyLong());
 }
 @Test void hiddenParentDropsActivityBeforeCountAndTap()throws Exception{
  var p=article();call("POST","/api/v1/posts/"+p.getId()+"/comments",other,Map.of("text","Visible before hiding"),201);long event=jdbc.queryForObject("select id from push_events where kind='COMMENT'",Long.class);hide(p,UUID.randomUUID().toString());assertEquals(0,call("GET","/api/v1/notifications/activity",owner,null,200).path("totalElements").asLong());call("GET","/api/v1/push/events/"+event,owner,null,404);
 }
 @Test void acceptedAppealCreatesOnlyAdminOutcomePushAndRestoresSource()throws Exception{
  var p=article();hide(p,UUID.randomUUID().toString());long decision=jdbc.queryForObject("select id from enforcement_decisions where case_id=(select id from enforcement_cases where post_id=?) and action='HIDE'",Long.class,p.getId());long before=events();var appeal=call("POST","/api/v1/enforcement-decisions/"+decision+"/appeals",owner,Map.of("commandKey",UUID.randomUUID().toString(),"reason","Owner synthetic context"),200);assertEquals(before,events(),"Self submission receipt stays in-app, not push");call("POST","/api/v1/admin/appeals/"+appeal.path("id").asLong()+"/review",admin,Map.of("commandKey",UUID.randomUUID().toString(),"expectedRevision",0,"outcome","ACCEPTED","reason","Reviewed synthetic context"),200);assertEquals(before+1,events());assertEquals(PostVisibility.PUBLISHED,posts.findById(p.getId()).orElseThrow().getVisibility());
 }
 @Test void reactionNoopDoesNotNotifyAgainEvenWhenEarlierLedgerEventIsAbsent()throws Exception{
  var p=article();String path="/api/v1/posts/"+p.getId()+"/reaction";call("PUT",path,other,Map.of("type","LOVE"),200);assertEquals(1,events());jdbc.update("delete from push_events");call("PUT",path,other,Map.of("type","LOVE"),200);assertEquals(0,events());
  call("POST","/api/v1/posts/"+p.getId()+"/like",other,null,200);assertEquals(1,events());jdbc.update("delete from push_events");call("POST","/api/v1/posts/"+p.getId()+"/like",other,null,200);assertEquals(0,events());
 }
 @Test void chatReplayIsDurableAndFcmFailureCannotRollBackText()throws Exception{
  peer=users.saveAndFlush(new User("push-chat-"+UUID.randomUUID()+"@fixture.invalid",new org.springframework.security.crypto.bcrypt.BCryptPasswordEncoder(12).encode("PushFixture@2026!"),"Chat fixture",UserRole.USER));other=login(peer.getEmail(),"PushFixture@2026!");
  // Create a real friendship through existing REST, then clear only this test's push metadata.
  var req=call("POST","/api/v1/friends/requests",owner,Map.of("receiverId",peer.getId()),201);call("POST","/api/v1/friends/requests/"+req.path("requestId").asLong()+"/accept",other,Map.of("version",req.path("version").asLong()),200);
  jdbc.update("delete from push_events");register(other,installation,fixtureToken());long conversation=call("POST","/api/v1/conversations",owner,Map.of("recipientId",peer.getId()),201).path("id").asLong();String key=UUID.randomUUID().toString();var body=Map.of("clientMessageId",key,"type","TEXT","body","Private chat fixture never in push");
  var sent=call("POST","/api/v1/conversations/"+conversation+"/messages",owner,body,201);call("POST","/api/v1/conversations/"+conversation+"/messages",owner,body,200);assertEquals(1,events());when(gateway.send(anyString(),anyLong(),anyString(),anyLong())).thenThrow(new RuntimeException("Mock transport outage"));deliver();assertEquals("Private chat fixture never in push",jdbc.queryForObject("select body from chat_messages where id=?",String.class,sent.path("id").asLong()));
  assertEquals(List.of("PENDING:INTERNAL_RETRY:1"),jdbc.queryForList("select concat(status,':',last_code,':',attempts) from push_deliveries",String.class),"The committed Chat delivery must remain retryable after a gateway exception");
  verify(gateway).send(anyString(),anyLong(),eq("CHAT"),eq(peer.getId()));
 }
 @Test void chatMessageCreatedTargetsOnlyRecipientInBothDirections()throws Exception{
  peer=users.saveAndFlush(new User("push-reverse-"+UUID.randomUUID()+"@fixture.invalid",new org.springframework.security.crypto.bcrypt.BCryptPasswordEncoder(12).encode("PushFixture@2026!"),"Chat direction fixture",UserRole.USER));other=login(peer.getEmail(),"PushFixture@2026!");
  var req=call("POST","/api/v1/friends/requests",owner,Map.of("receiverId",peer.getId()),201);call("POST","/api/v1/friends/requests/"+req.path("requestId").asLong()+"/accept",other,Map.of("version",req.path("version").asLong()),200);jdbc.update("delete from push_events");
  String a=fixtureToken(),b=fixtureToken();register(owner,installation,a);register(other,UUID.randomUUID().toString(),b);
  long conversation=call("POST","/api/v1/conversations",owner,Map.of("recipientId",peer.getId()),201).path("id").asLong();String path="/api/v1/conversations/"+conversation+"/messages";
  call("POST",path,owner,Map.of("clientMessageId",UUID.randomUUID().toString(),"type","TEXT","body","Private A to B fixture"),201);deliver();
  verify(gateway).send(eq(b),anyLong(),eq("CHAT"),eq(peer.getId()));verify(gateway,never()).send(eq(a),anyLong(),anyString(),anyLong());
  call("POST",path,other,Map.of("clientMessageId",UUID.randomUUID().toString(),"type","TEXT","body","Private B to A fixture"),201);deliver();worker.runOnce();
  verify(gateway).send(eq(a),anyLong(),eq("CHAT"),eq(author.getId()));verify(gateway,times(2)).send(anyString(),anyLong(),eq("CHAT"),anyLong());
 }
}
