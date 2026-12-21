package vn.cirvia.moderation;

import com.fasterxml.jackson.databind.*;
import java.nio.charset.StandardCharsets;
import java.time.Duration;
import java.util.*;
import org.junit.jupiter.api.*;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.*;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.mock.mockito.MockBean;
import org.springframework.core.io.*;
import org.springframework.http.MediaType;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.datasource.init.ScriptUtils;
import org.springframework.security.authentication.UsernamePasswordAuthenticationToken;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.servlet.MockMvc;
import vn.cirvia.common.security.*;
import vn.cirvia.moderation.repository.ModerationHistoryRepository;
import vn.cirvia.moderation.service.DurableModerationService;
import static org.awaitility.Awaitility.await;
import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;
import static vn.cirvia.moderation.ModerationTestSupport.*;

@SpringBootTest(properties={"app.moderation.enabled=true","app.moderation.api-key="+TEST_KEY,
        "app.moderation.max-attempts=1","app.moderation.workers=1","app.moderation.dispatch-delay-ms=3600000",
        "spring.datasource.url=jdbc:h2:mem:t318Upgrade;DB_CLOSE_DELAY=-1;MODE=MySQL"})
@AutoConfigureMockMvc(print=MockMvcPrint.NONE)
@ActiveProfiles("test")
@TestInstance(TestInstance.Lifecycle.PER_CLASS)
class ModerationUpgradeIntegrationTest {
    @Autowired MockMvc mvc;@Autowired ObjectMapper json;@Autowired JdbcTemplate jdbc;
    @Autowired DurableModerationService pipeline;@Autowired ModerationHistoryRepository history;
    @MockBean ModerationProvider provider;
    private String admin,user;
    @BeforeAll void schema() throws Exception {
        String ddl=new ClassPathResource("db/migration/V13__moderation_history.sql").getContentAsString(StandardCharsets.UTF_8)
                .replaceAll(" CHARACTER SET ascii COLLATE ascii_bin","").replace(" ON UPDATE CURRENT_TIMESTAMP(6)","")
                .replaceAll("\\bJSON\\b","CLOB").replace(" ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci","");
        try(var connection=jdbc.getDataSource().getConnection()){ScriptUtils.executeSqlScript(connection,new ByteArrayResource(ddl.getBytes(StandardCharsets.UTF_8)));}
        admin=login("admin@cirvia.vn","Admin@Cirvia2026!");user=login("user@cirvia.vn","User@Cirvia2026!");
        await().atMost(Duration.ofSeconds(4)).until(pipeline::available);
    }
    private String login(String email,String password)throws Exception {
        return json.readTree(mvc.perform(post("/api/v1/auth/login").contentType(MediaType.APPLICATION_JSON).content(json.writeValueAsBytes(Map.of("email",email,"password",password))))
                .andExpect(status().isOk()).andReturn().getResponse().getContentAsByteArray()).path("token").asText();
    }
    @BeforeEach void ready(){await().atMost(Duration.ofSeconds(5)).until(()->pipeline.pendingCount()==0);}
    @AfterEach void finished(){await().atMost(Duration.ofSeconds(5)).until(()->pipeline.pendingCount()==0);}
    private long create(String text)throws Exception {
        return json.readTree(mvc.perform(post("/api/v1/posts").header("Authorization","Bearer "+user).contentType(MediaType.APPLICATION_JSON).content(json.writeValueAsBytes(Map.of("text",text))))
                .andExpect(status().isCreated()).andReturn().getResponse().getContentAsByteArray()).path("id").asLong();
    }
    private long job(long post){await().atMost(Duration.ofSeconds(5)).until(()->pipeline.pendingCount()==0);return jdbc.queryForObject("select id from moderation_jobs where post_id=?",Long.class,post);}
    private JsonNode getAdmin(String path)throws Exception {return json.readTree(mvc.perform(get("/api/v1/admin/moderation"+path).header("Authorization","Bearer "+admin)).andExpect(status().isOk()).andReturn().getResponse().getContentAsByteArray());}
    @Test void transientFailureRetriesOnceThenPersistsRealAttemptNumbersAndIdempotentCompletion()throws Exception {
        when(provider.analyze(anyString())).thenReturn(ModerationProvider.Result.unavailable("TIMEOUT",1),classification(false,""));
        long post=create("Mẫu kiểm thử khôi phục tạm thời."),job=job(post);
        assertNotNull(jdbc.queryForObject("select next_attempt_at from moderation_jobs where id=?",java.sql.Timestamp.class,job));
        jdbc.update("update moderation_jobs set next_attempt_at=timestamp '2000-01-01 00:00:00' where id=?",job);pipeline.recoverQueuedJobs();
        await().atMost(Duration.ofSeconds(5)).until(()->jdbc.queryForObject("select count(*) from moderation_analyses where job_id=?",Integer.class,job)==2);
        var first=history.list(new ModerationHistoryRepository.Filter(0,50,Long.toString(post),"POST",null,null,null,null,null,"history","EVALUATED_AT_DESC",null,null)).get(1);
        assertEquals(1,first.analysisAttempt());assertEquals(2,first.job().attempt());
        var latest=history.latest(job).orElseThrow();assertEquals(2,latest.analysisAttempt());assertEquals("COMPLETED",latest.job().status());
        assertTrue(history.complete(latest.job(),latest.provider(),latest.decision(),properties(true,TEST_KEY,1)));
        assertEquals(2,jdbc.queryForObject("select count(*) from moderation_analyses where job_id=?",Integer.class,job));verify(provider,times(2)).analyze(anyString());
        assertEquals(2,getAdmin("/analyses/"+latest.id()).at("/analysis/analysisAttempt").asInt());
    }
    @Test void lostLeaseAfterBudgetExhaustedStopsWithoutInventingAnAnalysis()throws Exception {
        when(provider.analyze(anyString())).thenReturn(classification(false,""));long post=create("Mẫu gián đoạn worker."),job=job(post);
        jdbc.update("update moderation_jobs set job_status='PROCESSING',attempt_count=2,locked_until=timestamp '2000-01-01 00:00:00' where id=?",job);
        pipeline.recoverQueuedJobs();await().atMost(Duration.ofSeconds(5)).until(()->pipeline.pendingCount()==0);
        assertEquals("FAILED",jdbc.queryForObject("select job_status from moderation_jobs where id=?",String.class,job));
        assertEquals(1,jdbc.queryForObject("select count(*) from moderation_analyses where job_id=?",Integer.class,job));verify(provider).analyze(anyString());
        var rows=getAdmin("/jobs?jobStatus=FAILED&size=50");boolean found=false;
        for(var row:rows.path("content"))if(row.path("id").asLong()==job){assertEquals("WORKER_OUTCOME_UNKNOWN",row.path("errorCode").asText());found=true;}
        assertTrue(found);
    }
    @Test void authenticationQuotaAndModelFailuresAreNotScheduledForAutomaticRetry()throws Exception {
        for(String code:List.of("AUTHENTICATION_ERROR","QUOTA_EXCEEDED","RATE_LIMITED","MODEL_UNAVAILABLE","INVALID_RESPONSE")) {
            when(provider.analyze(anyString())).thenReturn(ModerationProvider.Result.unavailable(code,1));long post=create("Mẫu lỗi cố định "+code),job=job(post);
            assertNull(jdbc.queryForObject("select next_attempt_at from moderation_jobs where id=?",java.sql.Timestamp.class,job));
            assertNull(history.latest(job).orElseThrow().decision().priorityLevel());
        }
        verify(provider,times(5)).analyze(anyString());
    }
    @Test void modelTimeQueueFiltersValidateAndPreserveRawSourcePermissions()throws Exception {
        when(provider.analyze(anyString())).thenReturn(classification(false,""));long post=create("Mẫu bộ lọc model và thời gian."),job=job(post);
        assertEquals(1,getAdmin("/analyses?q="+post+"&targetType=POST&model=omni-moderation-test&from=2026-01-01T00:00:00Z&to=2099-01-01T00:00:00Z").path("totalElements").asInt());
        assertEquals(0,getAdmin("/analyses?q="+post+"&model=not-a-real-model").path("totalElements").asInt());
        assertTrue(getAdmin("/jobs?size=1").path("totalElements").asLong()>0);
        for(String path:List.of("/jobs?size=51","/jobs?jobStatus=INVALID","/analyses?model=invalid%20model","/analyses?from=2026-01-02T00:00:00Z&to=2026-01-01T00:00:00Z"))
            mvc.perform(get("/api/v1/admin/moderation"+path).header("Authorization","Bearer "+admin)).andExpect(status().isBadRequest());
        long analysis=history.latest(job).orElseThrow().id();jdbc.update("update posts set visibility='DELETED',deleted_at=current_timestamp where id=?",post);
        assertTrue(getAdmin("/analyses/"+analysis).path("contentText").isNull());
    }
    @Test void labIsSandboxIdempotentAndCannotChangeProductionCountsOrEnforcement()throws Exception {
        when(provider.analyze(anyString())).thenReturn(classification(true,"harassment"));
        List<String> tables=List.of("posts","comments","reports","friend_notifications","moderation_jobs","moderation_analyses");var before=new HashMap<String,Long>();
        for(String table:tables)before.put(table,jdbc.queryForObject("select count(*) from "+table,Long.class));
        String id=UUID.randomUUID().toString();var request=Map.of("clientRequestId",id,"text","Mẫu tổng hợp đánh giá lời nói thiếu lịch sự.","synthetic",true);
        for(int n=0;n<2;n++)mvc.perform(post("/api/v1/admin/moderation/test-lab").header("Authorization","Bearer "+admin).contentType(MediaType.APPLICATION_JSON).content(json.writeValueAsBytes(request)))
                .andExpect(status().isOk()).andExpect(jsonPath("$.sandbox").value(true)).andExpect(jsonPath("$.persisted").value(false))
                .andExpect(jsonPath("$.provider.analysisStatus").value("COMPLETED")).andExpect(jsonPath("$.decision.priorityLevel").value("MEDIUM"))
                .andExpect(jsonPath("$.decision.riskPriorityScore").isEmpty());
        verify(provider).analyze(anyString());for(String table:tables)assertEquals(before.get(table),jdbc.queryForObject("select count(*) from "+table,Long.class),table);
        assertFalse(getAdmin("/status").toString().contains(TEST_KEY));
    }
    @Test void userAnonymousExpiredAndRevokedSessionsCannotUseQueueOrLab()throws Exception {
        var principal=new UserPrincipal(1L,"synthetic@example.test","unused",List.of(new SimpleGrantedAuthority("ROLE_ADMIN")),true);
        String expired=new JwtTokenProvider("cirviaTestSecretKeyMustBeAtLeast32BytesLengthForHmacSha256!",-10_000)
                .generateToken(new UsernamePasswordAuthenticationToken(principal,null,principal.getAuthorities()));
        String revoked=login("admin@cirvia.vn","Admin@Cirvia2026!");
        jdbc.update("update user_sessions set revoked_at=current_timestamp where token_hash=?",TokenHashUtil.hashToken(revoked));
        for(String token:List.of("",user,expired,revoked,"invalid-test-credential")) {
            mvc.perform(get("/api/v1/admin/moderation/jobs").header("Authorization","Bearer "+token)).andExpect(status().isForbidden());
            mvc.perform(post("/api/v1/admin/moderation/test-lab").header("Authorization","Bearer "+token).contentType(MediaType.APPLICATION_JSON)
                    .content(json.writeValueAsBytes(Map.of("clientRequestId",UUID.randomUUID().toString(),"text","Mẫu thử quyền.","synthetic",true)))).andExpect(status().isForbidden());
        }
        verifyNoInteractions(provider);
    }
    @Test void labRejectsUnacknowledgedOversizeAndUnknownFieldsWithoutSendingInput()throws Exception {
        for(var request:List.of(Map.of("clientRequestId",UUID.randomUUID().toString(),"text","Mẫu", "synthetic",false),
                Map.of("clientRequestId",UUID.randomUUID().toString(),"text","x".repeat(3001),"synthetic",true),
                Map.of("clientRequestId",UUID.randomUUID().toString(),"text","Mẫu", "synthetic",true,"targetId",1)))
            mvc.perform(post("/api/v1/admin/moderation/test-lab").header("Authorization","Bearer "+admin).contentType(MediaType.APPLICATION_JSON).content(json.writeValueAsBytes(request)))
                    .andExpect(status().isBadRequest());
        verifyNoInteractions(provider);
    }
}
