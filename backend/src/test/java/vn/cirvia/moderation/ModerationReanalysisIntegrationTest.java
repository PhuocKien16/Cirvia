package vn.cirvia.moderation;

import com.fasterxml.jackson.databind.*;
import java.nio.charset.StandardCharsets;
import java.time.Duration;
import java.util.*;
import java.util.concurrent.*;
import org.junit.jupiter.api.*;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.*;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.mock.mockito.MockBean;
import org.springframework.core.io.*;
import org.springframework.http.MediaType;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.datasource.init.ScriptUtils;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;
import vn.cirvia.auth.service.SessionAuthenticator;
import vn.cirvia.moderation.repository.*;
import vn.cirvia.moderation.service.*;
import static org.awaitility.Awaitility.await;
import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;
import static vn.cirvia.moderation.ModerationTestSupport.*;

@SpringBootTest(properties={"app.moderation.enabled=true","app.moderation.api-key="+TEST_KEY,
        "app.moderation.max-attempts=1","app.moderation.workers=1","app.moderation.dispatch-delay-ms=3600000",
        "spring.datasource.url=jdbc:h2:mem:t318Reanalysis;DB_CLOSE_DELAY=-1;MODE=MySQL"})
@AutoConfigureMockMvc(print=MockMvcPrint.NONE)
@ActiveProfiles("test")
@TestInstance(TestInstance.Lifecycle.PER_CLASS)
class ModerationReanalysisIntegrationTest {
    @Autowired MockMvc mvc;@Autowired ObjectMapper json;@Autowired JdbcTemplate jdbc;@Autowired DurableModerationService pipeline;
    @Autowired ModerationRequestRepository audits;@Autowired ModerationRetryService retry;@Autowired PlatformTransactionManager manager;
    @Autowired SessionAuthenticator sessions;@MockBean ModerationProvider provider;
    private String admin,user;private long adminId;
    @BeforeAll void schema()throws Exception {
        for(String file:List.of("V13__moderation_history.sql","V18__moderation_admin_requests.sql")) {
            String ddl=new ClassPathResource("db/migration/"+file).getContentAsString(StandardCharsets.UTF_8)
                    .replaceAll(" CHARACTER SET ascii COLLATE ascii_bin","").replace(" ON UPDATE CURRENT_TIMESTAMP(6)","")
                    .replaceAll("\\bJSON\\b","CLOB").replace(" ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci","");
            try(var c=jdbc.getDataSource().getConnection()){ScriptUtils.executeSqlScript(c,new ByteArrayResource(ddl.getBytes(StandardCharsets.UTF_8)));}
        }
        admin=login("admin@cirvia.vn","Admin@Cirvia2026!");user=login("user@cirvia.vn","User@Cirvia2026!");adminId=sessions.authenticate(admin).identity().userId();
        await().atMost(Duration.ofSeconds(4)).until(()->pipeline.available()&&audits.available());
    }
    private String login(String email,String password)throws Exception {return json.readTree(mvc.perform(post("/api/v1/auth/login").contentType(MediaType.APPLICATION_JSON).content(json.writeValueAsBytes(Map.of("email",email,"password",password))))
            .andExpect(status().isOk()).andReturn().getResponse().getContentAsByteArray()).path("token").asText();}
    @BeforeEach void defaults(){await().atMost(Duration.ofSeconds(5)).until(()->pipeline.pendingCount()==0);jdbc.update("delete from moderation_admin_requests");when(provider.analyze(anyString())).thenReturn(classification(false,""));}
    @AfterEach void done(){await().atMost(Duration.ofSeconds(5)).until(()->pipeline.pendingCount()==0);SecurityContextHolder.clearContext();}
    private long postFixture(String text)throws Exception {
        long post=json.readTree(mvc.perform(post("/api/v1/posts").header("Authorization","Bearer "+user).contentType(MediaType.APPLICATION_JSON).content(json.writeValueAsBytes(Map.of("text",text))))
                .andExpect(status().isCreated()).andReturn().getResponse().getContentAsByteArray()).path("id").asLong();
        await().atMost(Duration.ofSeconds(5)).until(()->pipeline.pendingCount()==0);
        return jdbc.queryForObject("select id from moderation_jobs where post_id=?",Long.class,post);
    }
    private Map<String,Object> request(long job,String uuid){return Map.of("clientRequestId",uuid,"expectedAttemptCount",jdbc.queryForObject("select attempt_count from moderation_jobs where id=?",Integer.class,job),"reasonCode","REVIEW_AGAIN");}
    private JsonNode send(long job,Map<String,Object> request,int expected)throws Exception {return json.readTree(mvc.perform(post("/api/v1/admin/moderation/jobs/"+job+"/retry").header("Authorization","Bearer "+admin).contentType(MediaType.APPLICATION_JSON).content(json.writeValueAsBytes(request)))
            .andExpect(status().is(expected)).andReturn().getResponse().getContentAsByteArray());}
    @Test void replayIsAuditedOnceAndEachManualCycleHasOnlyTwoAdditionalClaims()throws Exception {
        long job=postFixture("Mẫu phân tích lại tổng hợp.");var request=request(job,UUID.randomUUID().toString());
        when(provider.analyze(anyString())).thenReturn(ModerationProvider.Result.unavailable("TIMEOUT",1));
        var first=send(job,request,202);await().atMost(Duration.ofSeconds(5)).until(()->pipeline.pendingCount()==0);
        var replay=send(job,request,202);assertEquals(first.at("/audit/id"),replay.at("/audit/id"));assertTrue(replay.path("alreadyRequested").asBoolean());
        assertEquals(1,audits.count(job));assertEquals(adminId,first.at("/audit/requestedById").asLong());assertEquals(1,first.at("/audit/attemptBaseline").asInt());
        jdbc.update("update moderation_jobs set next_attempt_at=timestamp '2000-01-01 00:00:00' where id=?",job);pipeline.recoverQueuedJobs();
        await().atMost(Duration.ofSeconds(5)).until(()->pipeline.pendingCount()==0);
        assertEquals(3,jdbc.queryForObject("select attempt_count from moderation_jobs where id=?",Integer.class,job));
        assertNull(jdbc.queryForObject("select next_attempt_at from moderation_jobs where id=?",java.sql.Timestamp.class,job));
        pipeline.recoverQueuedJobs();await().atMost(Duration.ofSeconds(5)).until(()->pipeline.pendingCount()==0);verify(provider,times(3)).analyze(anyString());
        mvc.perform(get("/api/v1/admin/moderation/jobs/"+job+"/requests?size=1").header("Authorization","Bearer "+admin)).andExpect(status().isOk()).andExpect(jsonPath("$.totalElements").value(1));
    }
    @Test void rateLimitAndCooldownAreBackedByAuditRowsAndNeverRequeueOnRejection()throws Exception {
        long first=postFixture("Mẫu giới hạn một."),second=postFixture("Mẫu giới hạn hai."),third=postFixture("Mẫu giới hạn ba."),fourth=postFixture("Mẫu giới hạn bốn.");
        for(long job:List.of(first,second,third)){send(job,request(job,UUID.randomUUID().toString()),202);await().atMost(Duration.ofSeconds(5)).until(()->pipeline.pendingCount()==0);}
        assertEquals("REANALYSIS_RATE_LIMITED",send(fourth,request(fourth,UUID.randomUUID().toString()),429).path("code").asText());
        assertEquals(0,audits.count(fourth));assertEquals(1,jdbc.queryForObject("select attempt_count from moderation_jobs where id=?",Integer.class,fourth));
        jdbc.update("delete from moderation_admin_requests where job_id<>?",first);
        assertEquals("REANALYSIS_COOLDOWN",send(first,request(first,UUID.randomUUID().toString()),429).path("code").asText());
    }
    @Test void staleVersionsDeletedParentsAndSupersededJobsCannotBeReanalyzed()throws Exception {
        long job=postFixture("Mẫu kiểm quyền nguồn.");var stale=new HashMap<>(request(job,UUID.randomUUID().toString()));stale.put("expectedAttemptCount",0);
        assertEquals("REANALYSIS_ATTEMPT_CHANGED",send(job,stale,409).path("code").asText());
        long post=jdbc.queryForObject("select post_id from moderation_jobs where id=?",Long.class,job);
        jdbc.update("update posts set visibility='DELETED',deleted_at=current_timestamp where id=?",post);
        assertEquals("REANALYSIS_SOURCE_CHANGED",send(job,request(job,UUID.randomUUID().toString()),409).path("code").asText());
        assertEquals(0,audits.count(job));verify(provider).analyze(anyString());
        long superseded=postFixture("Mẫu phiên bản cũ.");jdbc.update("update moderation_jobs set job_status='SUPERSEDED' where id=?",superseded);
        assertEquals("REANALYSIS_JOB_BUSY_OR_STALE",send(superseded,request(superseded,UUID.randomUUID().toString()),409).path("code").asText());
    }
    @Test void hiddenSourceRetainsExistingAdminAuthorizationAndUuidIntentCannotBeChanged()throws Exception {
        long job=postFixture("Mẫu ẩn được Admin kiểm tra.");jdbc.update("update posts set visibility='HIDDEN' where id=(select post_id from moderation_jobs where id=?)",job);
        var request=request(job,UUID.randomUUID().toString());send(job,request,202);await().atMost(Duration.ofSeconds(5)).until(()->pipeline.pendingCount()==0);
        var changed=new HashMap<>(request);changed.put("reasonCode","RETRY_FAILURE");assertEquals("REANALYSIS_REQUEST_CONFLICT",send(job,changed,409).path("code").asText());
        assertEquals(1,audits.count(job));assertEquals("HIDDEN",jdbc.queryForObject("select visibility from posts where id=(select post_id from moderation_jobs where id=?)",String.class,job));
    }
    @Test void rollbackRemovesAuditAndRequeueWithoutAfterCommitProviderWork()throws Exception {
        long job=postFixture("Mẫu rollback yêu cầu phân tích lại.");var verified=sessions.authenticate(admin);
        SecurityContextHolder.getContext().setAuthentication(new org.springframework.security.authentication.UsernamePasswordAuthenticationToken(verified.principal(),null,verified.principal().getAuthorities()));
        new TransactionTemplate(manager).executeWithoutResult(tx->{retry.retry(Long.toString(job),adminId,new ModerationRetryService.Request(UUID.randomUUID().toString(),1,"REVIEW_AGAIN"));tx.setRollbackOnly();});
        assertEquals(0,audits.count(job));assertEquals("COMPLETED",jdbc.queryForObject("select job_status from moderation_jobs where id=?",String.class,job));assertEquals(0,pipeline.pendingCount());verify(provider).analyze(anyString());
    }
    @Test void userAndInvalidSessionsCannotRequestArbitraryJobsOrReadAudit()throws Exception {
        for(String token:List.of("",user,"invalid-test-token")) {
            mvc.perform(post("/api/v1/admin/moderation/jobs/999999/retry").header("Authorization","Bearer "+token).contentType(MediaType.APPLICATION_JSON).content(json.writeValueAsBytes(Map.of("clientRequestId",UUID.randomUUID().toString(),"expectedAttemptCount",0,"reasonCode","REVIEW_AGAIN"))))
                    .andExpect(status().isForbidden());
            mvc.perform(get("/api/v1/admin/moderation/jobs/999999/requests").header("Authorization","Bearer "+token)).andExpect(status().isForbidden());
        }
        verifyNoInteractions(provider);
    }
    @Test void concurrentReplayRecordsOneAuditAndDifferentUuidCannotDoubleChargeBusyJob()throws Exception {
        long job=postFixture("Mẫu yêu cầu đồng thời.");var request=request(job,UUID.randomUUID().toString());
        var started=new CountDownLatch(1);var release=new CountDownLatch(1);var callers=Executors.newFixedThreadPool(2);
        when(provider.analyze(anyString())).thenAnswer(call->{started.countDown();assertTrue(release.await(5,TimeUnit.SECONDS));return classification(false,"");});
        try {
            var first=callers.submit(()->send(job,request,202));var second=callers.submit(()->send(job,request,202));
            var a=first.get(4,TimeUnit.SECONDS);var b=second.get(4,TimeUnit.SECONDS);assertTrue(started.await(2,TimeUnit.SECONDS));
            assertEquals(a.at("/audit/id"),b.at("/audit/id"));assertEquals(1,audits.count(job));
            assertEquals("REANALYSIS_JOB_BUSY_OR_STALE",send(job,request(job,UUID.randomUUID().toString()),409).path("code").asText());
        } finally {release.countDown();callers.shutdownNow();}
        await().atMost(Duration.ofSeconds(5)).until(()->pipeline.pendingCount()==0);verify(provider,times(2)).analyze(anyString());
    }
}
