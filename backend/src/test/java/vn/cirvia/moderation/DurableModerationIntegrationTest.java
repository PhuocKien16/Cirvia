package vn.cirvia.moderation;

import com.fasterxml.jackson.databind.*;
import java.net.SocketTimeoutException;
import java.nio.charset.StandardCharsets;
import java.time.Duration;
import java.util.Map;
import java.util.concurrent.*;
import org.junit.jupiter.api.*;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.*;
import org.springframework.boot.test.context.*;
import org.springframework.context.annotation.*;
import org.springframework.core.io.ClassPathResource;
import org.springframework.http.*;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.datasource.init.ScriptUtils;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.client.MockRestServiceServer;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.transaction.*;
import org.springframework.transaction.support.TransactionTemplate;
import org.springframework.web.client.RestClient;
import vn.cirvia.moderation.config.ModerationProperties;
import vn.cirvia.moderation.service.DurableModerationService;
import static org.awaitility.Awaitility.await;
import static org.junit.jupiter.api.Assertions.*;
import static org.springframework.test.web.client.match.MockRestRequestMatchers.requestTo;
import static org.springframework.test.web.client.response.MockRestResponseCreators.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;
import static vn.cirvia.moderation.ModerationTestSupport.*;

@SpringBootTest(properties={"app.moderation.enabled=true","app.moderation.api-key="+TEST_KEY,
        "app.moderation.max-attempts=1","app.moderation.workers=1","app.moderation.dispatch-delay-ms=3600000",
        "spring.datasource.url=jdbc:h2:mem:t25bDurable;DB_CLOSE_DELAY=-1;MODE=MySQL"})
@AutoConfigureMockMvc(print=MockMvcPrint.NONE)
@ActiveProfiles("test")
@Import(DurableModerationIntegrationTest.HttpStub.class)
@TestInstance(TestInstance.Lifecycle.PER_CLASS)
class DurableModerationIntegrationTest {
    @Autowired MockMvc mvc;
    @Autowired ObjectMapper json;
    @Autowired JdbcTemplate jdbc;
    @Autowired MockRestServiceServer openai;
    @Autowired DurableModerationService pipeline;
    @Autowired PlatformTransactionManager manager;
    private String user,admin;

    @BeforeAll void schemaAndSessions() throws Exception {
        // Approved production DDL, with only vendor syntax/JSON storage adapted to the isolated H2 database.
        String ddl=new ClassPathResource("db/migration/V13__moderation_history.sql").getContentAsString(StandardCharsets.UTF_8)
                .replaceAll(" CHARACTER SET ascii COLLATE ascii_bin","")
                .replace(" ON UPDATE CURRENT_TIMESTAMP(6)","")
                .replaceAll("\\bJSON\\b","CLOB")
                .replace(" ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci","");
        try(var connection=jdbc.getDataSource().getConnection()) {
            ScriptUtils.executeSqlScript(connection,new org.springframework.core.io.ByteArrayResource(ddl.getBytes(StandardCharsets.UTF_8)));
        }
        user=login("user@cirvia.vn","User@Cirvia2026!");admin=login("admin@cirvia.vn","Admin@Cirvia2026!");
        await().atMost(Duration.ofSeconds(4)).until(()->pipeline.available());
    }
    private String login(String email,String password) throws Exception {
        return json.readTree(mvc.perform(post("/api/v1/auth/login").contentType(MediaType.APPLICATION_JSON)
                .content(json.writeValueAsBytes(Map.of("email",email,"password",password))))
                .andExpect(status().isOk()).andReturn().getResponse().getContentAsByteArray()).path("token").asText();
    }
    @BeforeEach void resetProvider() { openai.reset(); }
    @AfterEach void workersFinished() {
        await().atMost(Duration.ofSeconds(6)).until(()->pipeline.pendingCount()==0);openai.verify();
    }
    private JsonNode createPost(String text) throws Exception {
        return json.readTree(mvc.perform(post("/api/v1/posts").header("Authorization","Bearer "+user)
                .contentType(MediaType.APPLICATION_JSON).content(json.writeValueAsBytes(Map.of("text",text))))
                .andExpect(status().isCreated()).andExpect(jsonPath("$.visibility").value("PUBLISHED"))
                .andExpect(jsonPath("$.analysisStatus").doesNotExist()).andReturn().getResponse().getContentAsByteArray());
    }
    private long analysis(String type,long id) {
        String field=type.equals("POST")?"post_id":"comment_id";
        await().atMost(Duration.ofSeconds(6)).until(()->jdbc.queryForObject("select count(*) from moderation_analyses a join moderation_jobs j on a.job_id=j.id where j."+field+"=?",Long.class,id)>0);
        return jdbc.queryForObject("select max(a.id) from moderation_analyses a join moderation_jobs j on a.job_id=j.id where j."+field+"=?",Long.class,id);
    }
    private JsonNode adminGet(String path) throws Exception {
        return json.readTree(mvc.perform(get("/api/v1/admin/moderation"+path).header("Authorization","Bearer "+admin))
                .andExpect(status().isOk()).andReturn().getResponse().getContentAsByteArray());
    }
    @Test void actualPostCommentAndEditPersistAndAdminReadsRealAggregatesWithPagingAndFilters() throws Exception {
        long reports=jdbc.queryForObject("select count(*) from reports",Long.class);
        openai.expect(org.springframework.test.web.client.ExpectedCount.times(3),requestTo(OpenAiModerationProvider.ENDPOINT))
                .andRespond(withSuccess(response(true,"harassment/threatening").toString(),MediaType.APPLICATION_JSON));
        String text="Bài kiểm thử lưu lịch sử sau commit";
        long postId=createPost(text).path("id").asLong(),first=analysis("POST",postId);
        var detail=adminGet("/analyses/"+first);
        assertEquals("COMPLETED",detail.at("/analysis/analysisStatus").asText());
        assertEquals("CURRENT",detail.at("/analysis/sourceState").asText());
        assertEquals("HIGH",detail.at("/analysis/priorityLevel").asText());assertTrue(detail.at("/analysis/riskPriorityScore").isNull());
        assertEquals(text,detail.path("contentText").asText());assertTrue(detail.at("/categoryFlags/harassment~1threatening").asBoolean());
        mvc.perform(put("/api/v1/posts/"+postId).header("Authorization","Bearer "+user).contentType(MediaType.APPLICATION_JSON)
                .content(json.writeValueAsBytes(Map.of("text","  "+text+"  ")))).andExpect(status().isOk());
        await().atMost(Duration.ofSeconds(3)).until(()->pipeline.pendingCount()==0);
        assertEquals(1,jdbc.queryForObject("select count(*) from moderation_analyses a join moderation_jobs j on a.job_id=j.id where j.post_id=?",Integer.class,postId));
        String changed="Bài đã được chỉnh sửa, cần một bản phân tích mới";
        mvc.perform(patch("/api/v1/posts/"+postId).header("Authorization","Bearer "+user).contentType(MediaType.APPLICATION_JSON)
                .content(json.writeValueAsBytes(Map.of("text",changed)))).andExpect(status().isOk());
        await().atMost(Duration.ofSeconds(5)).until(()->pipeline.pendingCount()==0);
        long second=analysis("POST",postId);assertNotEquals(first,second);
        assertTrue(adminGet("/analyses/"+first).path("contentText").isNull());
        assertEquals("EDITED",adminGet("/analyses/"+first).at("/analysis/sourceState").asText());
        var comment=json.readTree(mvc.perform(post("/api/v1/posts/"+postId+"/comments").header("Authorization","Bearer "+user)
                .contentType(MediaType.APPLICATION_JSON).content("{\"text\":\"Bình luận cần được phân tích thực sự\"}"))
                .andExpect(status().isCreated()).andReturn().getResponse().getContentAsByteArray());
        long commentAnalysis=analysis("COMMENT",comment.path("id").asLong());
        assertEquals(postId,adminGet("/analyses/"+commentAnalysis).at("/analysis/postId").asLong());
        String filter="?targetType=POST&q="+postId+"&size=1&category=harassment/threatening";
        var page=adminGet("/analyses"+filter);assertEquals(1,page.path("totalElements").asInt());assertEquals(second,page.at("/content/0/id").asLong());
        var stats=adminGet("/statistics"+filter);assertEquals(1,stats.path("completed").asInt());assertEquals(1,stats.path("needsReview").asInt());assertEquals(1,stats.path("highPriority").asInt());
        assertEquals(2,adminGet("/analyses?targetType=POST&q="+postId+"&view=history&size=1").path("totalElements").asInt());
        assertEquals(reports,jdbc.queryForObject("select count(*) from reports",Long.class));
        assertEquals("PUBLISHED",jdbc.queryForObject("select visibility from posts where id=?",String.class,postId));
    }
    @Test void timeoutForBothPostAndCommentKeepsContentAndPersistsFailureWithoutFakeRisk() throws Exception {
        openai.expect(org.springframework.test.web.client.ExpectedCount.times(2),requestTo(OpenAiModerationProvider.ENDPOINT))
                .andRespond(request->{throw new SocketTimeoutException("synthetic upstream secret must never be logged");});
        long id=createPost("Bài viết không bị ảnh hưởng bởi lỗi timeout AI").path("id").asLong();
        var row=adminGet("/analyses/"+analysis("POST",id));
        assertEquals("TIMEOUT",row.at("/analysis/errorCode").asText());assertTrue(row.at("/analysis/recommendedAction").isNull());
        var c=json.readTree(mvc.perform(post("/api/v1/posts/"+id+"/comments").header("Authorization","Bearer "+user)
                .contentType(MediaType.APPLICATION_JSON).content("{\"text\":\"Bình luận timeout vẫn được lưu\"}"))
                .andExpect(status().isCreated()).andReturn().getResponse().getContentAsByteArray());
        var commentFailure=adminGet("/analyses/"+analysis("COMMENT",c.path("id").asLong()));
        assertEquals("UNAVAILABLE",commentFailure.at("/analysis/analysisStatus").asText());
        assertEquals("TIMEOUT",commentFailure.at("/analysis/errorCode").asText());
        assertEquals("PUBLISHED",jdbc.queryForObject("select visibility from comments where id=?",String.class,c.path("id").asLong()));
    }
    @Test void rollbackRemovesBothContentAndOutboxWithoutProviderCall() {
        long before=jdbc.queryForObject("select count(*) from moderation_jobs",Long.class);
        Long id=new TransactionTemplate(manager).execute(tx->{try {long value=createPost("Bài phải rollback cùng outbox").path("id").asLong();tx.setRollbackOnly();return value;}catch(Exception e){throw new IllegalStateException(e);}});
        assertEquals(0,jdbc.queryForObject("select count(*) from posts where id=?",Integer.class,id));
        assertEquals(before,jdbc.queryForObject("select count(*) from moderation_jobs",Long.class));assertEquals(0,pipeline.pendingCount());
    }
    @Test void adminOnlyEndpointsValidateInputsAndExposeNoSecretsOrInternalResultsToUser() throws Exception {
        for(String path:new String[]{"/status","/analyses","/analyses/1","/statistics"}) {
            mvc.perform(get("/api/v1/admin/moderation"+path)).andExpect(status().isForbidden());
            mvc.perform(get("/api/v1/admin/moderation"+path).header("Authorization","Bearer "+user)).andExpect(status().isForbidden());
        }
        var status=adminGet("/status");assertTrue(status.path("enabled").asBoolean());assertTrue(status.path("keyConfigured").asBoolean());
        assertEquals("READY",status.path("storageState").asText());assertFalse(status.toString().contains(TEST_KEY));assertTrue(status.path("observeOnly").asBoolean());
        for(String query:new String[]{"size=51","page=-1","view=unsafe","order=id;drop","category=unknown","from=2026-01-01","flagged=unknown"})
            mvc.perform(get("/api/v1/admin/moderation/analyses?"+query).header("Authorization","Bearer "+admin)).andExpect(status().isBadRequest());
        mvc.perform(get("/api/v1/admin/moderation/analyses/99999999").header("Authorization","Bearer "+admin)).andExpect(status().isNotFound());
        assertEquals(0,adminGet("/analyses?q=999999999999999&targetType=COMMENT").path("totalElements").asInt());
    }
    @Test void dispatcherRecoversDurableQueuedJobAndExpiredLeaseWithoutDuplicateValidAnalysis() throws Exception {
        openai.expect(requestTo(OpenAiModerationProvider.ENDPOINT)).andRespond(withSuccess(response(false,null).toString(),MediaType.APPLICATION_JSON));
        long id=createPost("Bài kiểm thử nhận lại công việc sau khởi động").path("id").asLong(),first=analysis("POST",id);
        await().atMost(Duration.ofSeconds(3)).until(()->pipeline.pendingCount()==0);
        // A persisted queued/leased job is recoverable independently from the original request callback.
        jdbc.update("update moderation_jobs set job_status='PROCESSING',locked_until=timestamp '2000-01-01 00:00:00' where post_id=?",id);
        openai.reset();openai.expect(requestTo(OpenAiModerationProvider.ENDPOINT)).andRespond(withSuccess(response(false,null).toString(),MediaType.APPLICATION_JSON));
        pipeline.recoverQueuedJobs();
        await().atMost(Duration.ofSeconds(5)).until(()->jdbc.queryForObject("select count(*) from moderation_analyses a join moderation_jobs j on a.job_id=j.id where j.post_id=?",Long.class,id)==2);
        assertNotEquals(first,analysis("POST",id));
    }
    @Test void editsDuringOpenAiCallPreserveActualHistoricalResultWithoutShowingNewTextForOldScore() throws Exception {
        var started=new CountDownLatch(1);var release=new CountDownLatch(1);
        openai.expect(requestTo(OpenAiModerationProvider.ENDPOINT)).andRespond(request->{started.countDown();try{assertTrue(release.await(3,TimeUnit.SECONDS));}catch(InterruptedException e){Thread.currentThread().interrupt();}return withSuccess(response(false,null).toString(),MediaType.APPLICATION_JSON).createResponse(request);});
        openai.expect(requestTo(OpenAiModerationProvider.ENDPOINT)).andRespond(withSuccess(response(false,null).toString(),MediaType.APPLICATION_JSON));
        long id=createPost("Phiên bản đầu đang phân tích").path("id").asLong();assertTrue(started.await(2,TimeUnit.SECONDS));
        try {mvc.perform(patch("/api/v1/posts/"+id).header("Authorization","Bearer "+user).contentType(MediaType.APPLICATION_JSON).content("{\"text\":\"Phiên bản mới đang chờ phân tích\"}")).andExpect(status().isOk());}
        finally {release.countDown();}
        await().atMost(Duration.ofSeconds(6)).until(()->pipeline.pendingCount()==0);
        var history=adminGet("/analyses?view=history&targetType=POST&q="+id+"&order=EVALUATED_AT_DESC");assertEquals(2,history.path("totalElements").asInt());
        var old=history.path("content").get(1);assertFalse(old.path("sourceCurrent").asBoolean());assertTrue(adminGet("/analyses/"+old.path("id").asLong()).path("contentText").isNull());
        assertEquals(1,adminGet("/analyses?targetType=POST&q="+id).path("totalElements").asInt());
    }
    @Test void adminReadsDistinctDeletedAndParentDeletedStatesWhileHiddenContentRemainsAuthorized() throws Exception {
        openai.expect(org.springframework.test.web.client.ExpectedCount.times(2),requestTo(OpenAiModerationProvider.ENDPOINT))
                .andRespond(withSuccess(response(false,null).toString(),MediaType.APPLICATION_JSON));
        long postId=createPost("Nội dung kiểm thử trạng thái nguồn").path("id").asLong(),postAnalysis=analysis("POST",postId);
        var comment=json.readTree(mvc.perform(post("/api/v1/posts/"+postId+"/comments").header("Authorization","Bearer "+user)
                .contentType(MediaType.APPLICATION_JSON).content("{\"text\":\"Bình luận để xác minh trạng thái bài gốc\"}"))
                .andExpect(status().isCreated()).andReturn().getResponse().getContentAsByteArray());
        long commentId=comment.path("id").asLong(),commentAnalysis=analysis("COMMENT",commentId);
        jdbc.update("update posts set visibility='HIDDEN' where id=?",postId);
        var hidden=adminGet("/analyses/"+postAnalysis);
        assertEquals("CURRENT",hidden.at("/analysis/sourceState").asText());assertFalse(hidden.path("contentText").isNull());
        jdbc.update("update posts set visibility='DELETED',deleted_at=current_timestamp where id=?",postId);
        var deleted=adminGet("/analyses/"+postAnalysis);assertEquals("DELETED",deleted.at("/analysis/sourceState").asText());assertTrue(deleted.path("contentText").isNull());
        var parentDeleted=adminGet("/analyses/"+commentAnalysis);
        assertEquals("PARENT_DELETED",parentDeleted.at("/analysis/sourceState").asText());assertEquals("PUBLISHED",parentDeleted.at("/analysis/publicationStatus").asText());assertTrue(parentDeleted.path("contentText").isNull());
        jdbc.update("update comments set visibility='DELETED',deleted_at=current_timestamp where id=?",commentId);
        assertEquals("DELETED",adminGet("/analyses/"+commentAnalysis).at("/analysis/sourceState").asText());
        mvc.perform(get("/api/v1/admin/moderation/analyses/"+postAnalysis).header("Authorization","Bearer "+user)).andExpect(status().isForbidden());
    }
    @TestConfiguration static class HttpStub {
        private final RestClient.Builder builder=RestClient.builder();
        @Bean MockRestServiceServer openaiStub(){return MockRestServiceServer.bindTo(builder).build();}
        @Bean @Primary ModerationProvider testProvider(ModerationProperties props,ObjectMapper json,MockRestServiceServer server){return new OpenAiModerationProvider(props,builder.build(),json);}
    }
}
