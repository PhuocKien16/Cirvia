package vn.cirvia.enforcement;

import com.fasterxml.jackson.databind.*;
import java.nio.charset.StandardCharsets;
import java.nio.file.*;
import java.sql.Timestamp;
import java.time.*;
import java.util.*;
import java.util.concurrent.*;
import org.junit.jupiter.api.*;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.*;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.core.io.ByteArrayResource;
import org.springframework.http.MediaType;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.datasource.init.ScriptUtils;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;
import vn.cirvia.posts.entity.*;
import vn.cirvia.posts.repository.PostRepository;
import vn.cirvia.comments.entity.Comment;
import vn.cirvia.comments.repository.CommentRepository;
import vn.cirvia.users.entity.*;
import vn.cirvia.users.repository.UserRepository;
import static org.junit.jupiter.api.Assertions.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

@SpringBootTest(properties={"spring.datasource.url=jdbc:h2:mem:t319Workflow;DB_CLOSE_DELAY=-1;MODE=MySQL","app.moderation.dispatch-delay-ms=3600000"})
@AutoConfigureMockMvc(print=MockMvcPrint.NONE) @ActiveProfiles("test") @TestInstance(TestInstance.Lifecycle.PER_CLASS)
class EnforcementWorkflowIntegrationTest {
    @Autowired MockMvc mvc;@Autowired ObjectMapper json;@Autowired JdbcTemplate jdbc;@Autowired PostRepository posts;@Autowired CommentRepository comments;@Autowired UserRepository users;@Autowired PlatformTransactionManager manager;
    String admin,owner,other;User author;long intruderId;
    @BeforeAll void schemaAndSessions()throws Exception {
        String ddl=Files.readString(Path.of("../project/docs/decisions/0045-t31_9-enforcement-appeals-proposal.sql"),StandardCharsets.UTF_8).replaceAll(" CHARACTER SET ascii COLLATE ascii_bin","").replace(" ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci","");
        try(var connection=jdbc.getDataSource().getConnection()){ScriptUtils.executeSqlScript(connection,new ByteArrayResource(ddl.getBytes(StandardCharsets.UTF_8)));}
        admin=login("admin@cirvia.vn","Admin@Cirvia2026!");owner=login("user@cirvia.vn","User@Cirvia2026!");author=users.findByEmail("user@cirvia.vn").orElseThrow();
        // A separate real local fixture session; never a forged ADMIN principal.
        var encoder=org.springframework.security.crypto.bcrypt.BCryptPasswordEncoder.class;
        var outsider=users.saveAndFlush(new User("t319-outsider@fixture.invalid",new org.springframework.security.crypto.bcrypt.BCryptPasswordEncoder(12).encode("LocalFixture@2026!"),"T319 outsider",UserRole.USER));
        intruderId=outsider.getId();other=login(outsider.getEmail(),"LocalFixture@2026!");
    }
    String login(String email,String password)throws Exception{return call("POST","/api/v1/auth/login",null,Map.of("email",email,"password",password),200).path("token").asText();}
    JsonNode call(String method,String path,String token,Object body,int expected)throws Exception {
        var request=org.springframework.test.web.servlet.request.MockMvcRequestBuilders.request(org.springframework.http.HttpMethod.valueOf(method),path);if(token!=null)request.header("Authorization","Bearer "+token);if(body!=null)request.contentType(MediaType.APPLICATION_JSON).content(json.writeValueAsBytes(body));
        var result=mvc.perform(request).andExpect(status().is(expected)).andReturn().getResponse();return result.getContentAsByteArray().length==0?json.nullNode():json.readTree(result.getContentAsByteArray());
    }
    Post article(){return posts.saveAndFlush(new Post(author,"T319 nội dung tổng hợp "+UUID.randomUUID(),null,null));}
    String path(long id){return "/api/v1/admin/posts/"+id+"/enforcement";}
    Map<String,Object> command(String key,String action,long revision){return Map.of("commandKey",key,"action",action,"expectedRevision",revision,"reason","Lý do tổng hợp cho kiểm thử","privateNote","Admin-private-fixture");}
    JsonNode hide(Post p)throws Exception{return call("POST",path(p.getId()),admin,command(UUID.randomUUID().toString(),"HIDE",0),200);}
    long decision(JsonNode receipt){return receipt.at("/decision/decision/id").asLong();}
    JsonNode appeal(long decision,String key)throws Exception{return call("POST","/api/v1/enforcement-decisions/"+decision+"/appeals",owner,Map.of("commandKey",key,"reason","Xin xem xét lại nội dung tổng hợp."),200);}
    JsonNode review(long id,String key,String outcome,int expected)throws Exception{return call("POST","/api/v1/admin/appeals/"+id+"/review",admin,Map.of("commandKey",key,"expectedRevision",0,"outcome",outcome,"reason","Admin đã xem xét bằng chứng tổng hợp.","privateNote","Private-review-fixture"),expected);}
    long notices(){return jdbc.queryForObject("select count(*) from content_notifications",Long.class);}
    @Test void hideIsAtomicPrivateAndNotDuplicatedOnExactRetry()throws Exception {
        var p=article();long before=notices();String key=UUID.randomUUID().toString();var cmd=command(key,"HIDE",0);
        var first=call("POST",path(p.getId()),admin,cmd,200);var replay=call("POST",path(p.getId()),admin,cmd,200);
        assertEquals(decision(first),decision(replay));assertTrue(replay.path("replayed").asBoolean());assertEquals(before+1,notices());assertEquals(PostVisibility.HIDDEN,posts.findById(p.getId()).orElseThrow().getVisibility());
        call("GET","/api/v1/posts/"+p.getId(),other,null,404);call("GET","/api/v1/posts/"+p.getId(),owner,null,404);
        var own=call("GET","/api/v1/me/enforcement-decisions/"+decision(first),owner,null,200);assertEquals(p.getText(),own.path("ownText").asText());assertFalse(own.toString().contains("Admin-private-fixture"));assertFalse(own.has("actorId"));assertTrue(own.path("eligibleForAppeal").asBoolean());
        call("GET","/api/v1/me/enforcement-decisions/"+decision(first),other,null,404);
        var list=call("GET","/api/v1/me/enforcement-decisions?size=1",other,null,200);assertEquals(0,list.path("totalElements").asInt());
    }
    @Test void acceptedAppealRestoresOriginalIdDataAndEmitsOneOutcomeNotice()throws Exception {
        var p=article();Instant created=posts.findById(p.getId()).orElseThrow().getCreatedAt();var hidden=hide(p);long hideId=decision(hidden);long before=notices();String submitKey=UUID.randomUUID().toString();var appeal=appeal(hideId,submitKey);assertEquals(appeal.path("id"),appeal(hideId,submitKey).path("id"));assertEquals(before+1,notices());
        String key=UUID.randomUUID().toString();var accepted=review(appeal.path("id").asLong(),key,"ACCEPTED",200);review(appeal.path("id").asLong(),key,"ACCEPTED",200);assertEquals(before+2,notices());
        var restored=posts.findById(p.getId()).orElseThrow();assertEquals(PostVisibility.PUBLISHED,restored.getVisibility());assertEquals(p.getText(),restored.getText());assertEquals(created,restored.getCreatedAt());assertEquals("ACCEPTED",accepted.at("/appeal/status").asText());
        assertTrue(accepted.at("/events/1/restorationDecisionId").asLong()>0);var own=call("GET","/api/v1/me/appeals/"+appeal.path("id").asLong(),owner,null,200);assertFalse(own.toString().contains("Private-review-fixture"));
        assertEquals(0,jdbc.queryForObject("select count(*) from content_notifications where decision_id=?",Integer.class,accepted.at("/events/1/restorationDecisionId").asLong()));
    }
    @Test void rejectedAppealKeepsContentHiddenAndTerminal()throws Exception {
        var p=article();long d=decision(hide(p));var appeal=appeal(d,UUID.randomUUID().toString());review(appeal.path("id").asLong(),UUID.randomUUID().toString(),"REJECTED",200);
        assertEquals(PostVisibility.HIDDEN,posts.findById(p.getId()).orElseThrow().getVisibility());review(appeal.path("id").asLong(),UUID.randomUUID().toString(),"ACCEPTED",409);
        call("POST","/api/v1/enforcement-decisions/"+d+"/appeals",owner,Map.of("commandKey",UUID.randomUUID().toString(),"reason","Gửi lại"),409);
    }
    @Test void noticeReadIsRecipientScopedAndIdempotent()throws Exception {
        var p=article();long d=decision(hide(p));long notice=jdbc.queryForObject("select id from content_notifications where decision_id=?",Long.class,d);
        call("POST","/api/v1/notifications/content/"+notice+"/read",other,null,404);call("POST","/api/v1/notifications/content/"+notice+"/read",owner,null,204);call("POST","/api/v1/notifications/content/"+notice+"/read",owner,null,204);
        var inbox=call("GET","/api/v1/notifications/content",other,null,200);assertEquals(0,inbox.path("totalElements").asInt());assertNotNull(jdbc.queryForObject("select read_at from content_notifications where id=?",Timestamp.class,notice));
    }
    @Test void adminEndpointsAndOwnerAppealEnforceBackendAuthorization()throws Exception {
        var p=article();call("POST",path(p.getId()),owner,command(UUID.randomUUID().toString(),"HIDE",0),403);call("GET",path(p.getId()),null,null,403);
        long d=decision(hide(p));call("POST","/api/v1/enforcement-decisions/"+d+"/appeals",other,Map.of("commandKey",UUID.randomUUID().toString(),"reason","Không phải chủ"),404);
        var appeal=appeal(d,UUID.randomUUID().toString());call("GET","/api/v1/admin/appeals/"+appeal.path("id").asLong(),owner,null,403);call("GET","/api/v1/me/appeals/"+appeal.path("id").asLong(),other,null,404);
    }
    @Test void staleAndChangedCommandKeysDoNotProduceExtraAudits()throws Exception {
        var p=article();String key=UUID.randomUUID().toString();hide(p);long before=notices();call("POST",path(p.getId()),admin,command(key,"RESTORE",0),409);assertEquals(before,notices());
        var q=article();var cmd=command(key,"HIDE",0);call("POST",path(q.getId()),admin,cmd,200);call("POST",path(p.getId()),admin,cmd,409);
    }
    @Test void restoreThroughAppealIsRequiredWhenAnAppealIsPending()throws Exception {
        var p=article();long d=decision(hide(p));appeal(d,UUID.randomUUID().toString());call("POST",path(p.getId()),admin,command(UUID.randomUUID().toString(),"RESTORE",1),409);
    }
    @Test void sourceDeletedDuringAppealCannotBeResurrected()throws Exception {
        var p=article();var appeal=appeal(decision(hide(p)),UUID.randomUUID().toString());p=posts.findById(p.getId()).orElseThrow();p.setVisibility(PostVisibility.DELETED);p.setDeletedAt(Instant.now());posts.saveAndFlush(p);long before=notices();
        review(appeal.path("id").asLong(),UUID.randomUUID().toString(),"ACCEPTED",409);assertEquals(before,notices());assertEquals("SUBMITTED",call("GET","/api/v1/me/appeals/"+appeal.path("id").asLong(),owner,null,200).path("status").asText());
    }
    @Test void rootHideHidesRepliesAndIndependentChildHideSurvivesParentRestore()throws Exception {
        var p=article();var root=comments.saveAndFlush(new Comment(p,author,"T319 root",null));var child=comments.saveAndFlush(new Comment(p,author,"T319 reply",root));String rootPath=path(p.getId()).replace("/enforcement","/comments/"+root.getId()+"/enforcement"),childPath=path(p.getId()).replace("/enforcement","/comments/"+child.getId()+"/enforcement");
        call("POST",rootPath,admin,command(UUID.randomUUID().toString(),"HIDE",0),200);assertEquals(0,call("GET","/api/v1/posts/"+p.getId()+"/comments",other,null,200).size());
        call("POST",childPath,admin,command(UUID.randomUUID().toString(),"HIDE",0),200);call("POST",rootPath,admin,command(UUID.randomUUID().toString(),"RESTORE",1),200);
        assertEquals(1,call("GET","/api/v1/posts/"+p.getId()+"/comments",other,null,200).size());assertEquals(PostVisibility.HIDDEN,comments.findById(child.getId()).orElseThrow().getVisibility());
    }
    @Test void severeDeletionNeedsThirtyDaysConfirmationAndNoPendingAppeal()throws Exception {
        var p=article();hide(p);call("POST",path(p.getId()),admin,command(UUID.randomUUID().toString(),"REQUEST_DELETE",1),200);
        var early=new HashMap<>(command(UUID.randomUUID().toString(),"SOFT_DELETE",2));early.put("confirmation","SOFT_DELETE");call("POST",path(p.getId()),admin,early,409);
        jdbc.update("update enforcement_cases set deletion_requested_at=?,deletion_eligible_at=? where post_id=?",Timestamp.from(Instant.now().minus(Duration.ofDays(31))),Timestamp.from(Instant.now().minus(Duration.ofDays(1))),p.getId());
        call("POST",path(p.getId()),admin,command(UUID.randomUUID().toString(),"SOFT_DELETE",2),400);call("POST",path(p.getId()),admin,early,200);assertEquals(PostVisibility.DELETED,posts.findById(p.getId()).orElseThrow().getVisibility());
        assertEquals(p.getText(),posts.findById(p.getId()).orElseThrow().getText());call("POST",path(p.getId()),admin,command(UUID.randomUUID().toString(),"PERMANENT_DELETE",3),400);
    }
    @Test void requestDeleteCanBeCancelledWithoutPublishingSource()throws Exception {
        var p=article();hide(p);call("POST",path(p.getId()),admin,command(UUID.randomUUID().toString(),"REQUEST_DELETE",1),200);call("POST",path(p.getId()),admin,command(UUID.randomUUID().toString(),"CANCEL_DELETE",2),200);
        assertEquals("NONE",call("GET",path(p.getId()),admin,null,200).path("deletionState").asText());assertEquals(PostVisibility.HIDDEN,posts.findById(p.getId()).orElseThrow().getVisibility());
    }
    @Test void legacyAdminDeleteCannotBypassTrackedHideOrThirtyDayHold()throws Exception {
        var p=article();hide(p);call("DELETE","/api/v1/admin/posts/"+p.getId(),admin,null,409);
        call("POST",path(p.getId()),admin,command(UUID.randomUUID().toString(),"REQUEST_DELETE",1),200);call("DELETE","/api/v1/admin/posts/"+p.getId(),admin,null,409);
        assertEquals(PostVisibility.HIDDEN,posts.findById(p.getId()).orElseThrow().getVisibility());
        var q=article();var c=comments.saveAndFlush(new Comment(q,author,"Held comment",null));String cp=path(q.getId()).replace("/enforcement","/comments/"+c.getId()+"/enforcement");call("POST",cp,admin,command(UUID.randomUUID().toString(),"HIDE",0),200);
        call("DELETE","/api/v1/admin/posts/"+q.getId()+"/comments/"+c.getId(),admin,null,409);assertEquals(PostVisibility.HIDDEN,comments.findById(c.getId()).orElseThrow().getVisibility());
        var legacy=article();call("DELETE","/api/v1/admin/posts/"+legacy.getId(),admin,null,204);
    }
    @Test void rollbackRemovesDecisionNoticeCaseAndVisibilityChange()throws Exception {
        var p=article();long before=notices();new TransactionTemplate(manager).executeWithoutResult(tx->{try{hide(p);tx.setRollbackOnly();}catch(Exception failure){throw new IllegalStateException(failure);}});
        assertEquals(before,notices());assertEquals(PostVisibility.PUBLISHED,posts.findById(p.getId()).orElseThrow().getVisibility());assertEquals(0,jdbc.queryForObject("select count(*) from enforcement_cases where post_id=?",Integer.class,p.getId()));
    }
    @Test void concurrentSameUuidCreatesOneDecisionAndOneNotice()throws Exception {
        var p=article();long before=notices();var cmd=command(UUID.randomUUID().toString(),"HIDE",0);var executor=Executors.newFixedThreadPool(2);try{var a=executor.submit(()->call("POST",path(p.getId()),admin,cmd,200));var b=executor.submit(()->call("POST",path(p.getId()),admin,cmd,200));assertEquals(decision(a.get(15,TimeUnit.SECONDS)),decision(b.get(15,TimeUnit.SECONDS)));assertEquals(before+1,notices());}finally{executor.shutdownNow();}
    }
}
