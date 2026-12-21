package vn.cirvia.moderation;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import java.net.SocketTimeoutException;
import java.time.Duration;
import java.util.Map;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.atomic.AtomicInteger;
import org.junit.jupiter.api.*;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.autoconfigure.web.servlet.MockMvcPrint;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Import;
import org.springframework.context.annotation.Primary;
import org.springframework.http.*;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.client.MockRestServiceServer;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;
import org.springframework.web.client.RestClient;
import vn.cirvia.moderation.config.ModerationProperties;
import vn.cirvia.posts.entity.Post;
import vn.cirvia.posts.entity.PostVisibility;
import vn.cirvia.posts.repository.PostRepository;
import vn.cirvia.users.entity.UserStatus;
import vn.cirvia.users.repository.UserRepository;
import static org.awaitility.Awaitility.await;
import static org.junit.jupiter.api.Assertions.*;
import static org.springframework.test.web.client.match.MockRestRequestMatchers.requestTo;
import static org.springframework.test.web.client.match.MockRestRequestMatchers.method;
import static org.springframework.test.web.client.match.MockRestRequestMatchers.header;
import static org.springframework.test.web.client.response.MockRestResponseCreators.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;
import static vn.cirvia.moderation.ModerationAnalysis.*;
import static vn.cirvia.moderation.ModerationTestSupport.*;

@SpringBootTest(properties = {"app.moderation.enabled=true", "app.moderation.api-key=" + TEST_KEY,
        "app.moderation.max-attempts=1", "app.moderation.workers=1", "app.moderation.retry-backoff=0ms",
        "spring.datasource.url=jdbc:h2:mem:t25aAutoModeration;DB_CLOSE_DELAY=-1;MODE=MySQL"})
@AutoConfigureMockMvc(print = MockMvcPrint.NONE)
@ActiveProfiles("test")
@Import(AutomaticModerationIntegrationTest.HttpStubConfiguration.class)
class AutomaticModerationIntegrationTest {
    @Autowired MockMvc mvc;
    @Autowired ObjectMapper mapper;
    @Autowired MockRestServiceServer openai;
    @Autowired ModerationEngine engine;
    @Autowired PostRepository posts;
    @Autowired UserRepository users;
    @Autowired JdbcTemplate jdbc;
    @Autowired PlatformTransactionManager transactions;
    private String token;
    @BeforeEach void login() throws Exception {
        openai.reset();
        var response = mvc.perform(post("/api/v1/auth/login").contentType(MediaType.APPLICATION_JSON)
                .content(mapper.writeValueAsBytes(Map.of("email", "user@cirvia.vn", "password", "User@Cirvia2026!"))))
                .andExpect(status().isOk()).andReturn().getResponse();
        token = mapper.readTree(response.getContentAsByteArray()).path("token").asText();
    }
    @AfterEach void completeWorkers() {
        await().atMost(Duration.ofSeconds(5)).until(() -> engine.pendingCount() == 0);
        openai.verify();
    }
    private JsonNode createPost(String text) throws Exception {
        return mapper.readTree(mvc.perform(post("/api/v1/posts").header(HttpHeaders.AUTHORIZATION, "Bearer " + token)
                .contentType(MediaType.APPLICATION_JSON).content(mapper.writeValueAsBytes(Map.of("text", text))))
                .andExpect(status().isCreated()).andExpect(jsonPath("$.visibility").value("PUBLISHED"))
                .andExpect(jsonPath("$.analysisStatus").doesNotExist()).andReturn().getResponse().getContentAsByteArray());
    }
    private ModerationAnalysis observed(TargetType type, long id, String text) {
        await().atMost(Duration.ofSeconds(5)).until(() -> engine.find(type, id, text).isPresent());
        return engine.find(type, id, text).orElseThrow();
    }
    @Test void createPostEditPostAndCreateCommentReallyCallTheProviderAfterCommitWithoutEnforcement() throws Exception {
        long reportsBefore = jdbc.queryForObject("select count(*) from reports", Long.class);
        long notificationsBefore = jdbc.queryForObject("select count(*) from friend_notifications", Long.class);
        var calls = new AtomicInteger();
        openai.expect(org.springframework.test.web.client.ExpectedCount.times(3), requestTo(OpenAiModerationProvider.ENDPOINT))
                .andExpect(method(HttpMethod.POST)).andExpect(header(HttpHeaders.AUTHORIZATION, "Bearer " + TEST_KEY))
                .andRespond(request -> {
                    assertTrue(Thread.currentThread().getName().startsWith("cirvia-moderation-"));
                    calls.incrementAndGet();
                    return withSuccess(response(true, "harassment/threatening").toString(), MediaType.APPLICATION_JSON).createResponse(request);
                });
        String original = "Bài viết tiếng Việt để kiểm thử observe-only";
        long id = createPost(original).path("id").asLong();
        var first = observed(TargetType.POST, id, original);
        assertEquals(RecommendedAction.REVIEW, first.decision().recommendedAction());
        assertEquals(PriorityLevel.HIGH, first.decision().priorityLevel()); assertEquals(StorageStatus.IN_MEMORY_ONLY, first.storageStatus());
        assertEquals(1, calls.get());
        // Persisted text is trimmed by the existing service; an unchanged edit reuses its valid result.
        mvc.perform(put("/api/v1/posts/" + id).header(HttpHeaders.AUTHORIZATION, "Bearer " + token)
                .contentType(MediaType.APPLICATION_JSON).content(mapper.writeValueAsBytes(Map.of("text", "  " + original + "  "))))
                .andExpect(status().isOk()).andExpect(jsonPath("$.text").value(original));
        assertEquals(0, engine.pendingCount()); assertEquals(1, calls.get());
        String edited = "Nội dung mới sau khi chỉnh sửa";
        mvc.perform(patch("/api/v1/posts/" + id).header(HttpHeaders.AUTHORIZATION, "Bearer " + token)
                .contentType(MediaType.APPLICATION_JSON).content(mapper.writeValueAsBytes(Map.of("text", edited))))
                .andExpect(status().isOk());
        var second = observed(TargetType.POST, id, edited);
        assertNotEquals(first.contentFingerprint(), second.contentFingerprint());
        assertNotEquals(first.observationId(), second.observationId()); assertEquals(2, calls.get());
        String commentText = "Bình luận mới của người dùng";
        var comment = mapper.readTree(mvc.perform(post("/api/v1/posts/" + id + "/comments")
                .header(HttpHeaders.AUTHORIZATION, "Bearer " + token).contentType(MediaType.APPLICATION_JSON)
                .content(mapper.writeValueAsBytes(Map.of("text", commentText))))
                .andExpect(status().isCreated()).andReturn().getResponse().getContentAsByteArray());
        var analysis = observed(TargetType.COMMENT, comment.path("id").asLong(), commentText);
        assertEquals(TargetType.COMMENT, analysis.targetType()); assertEquals(3, calls.get());
        assertEquals(PostVisibility.PUBLISHED, posts.findById(id).orElseThrow().getVisibility());
        assertEquals("PUBLISHED", jdbc.queryForObject("select visibility from comments where id=?", String.class, comment.path("id").asLong()));
        assertEquals(reportsBefore, jdbc.queryForObject("select count(*) from reports", Long.class));
        assertEquals(notificationsBefore, jdbc.queryForObject("select count(*) from friend_notifications", Long.class));
        assertEquals(UserStatus.ACTIVE, users.findByEmail("user@cirvia.vn").orElseThrow().getStatus());
    }
    @Test void postApiReturnsCreatedWhileAiIsBlockedThenRecordsTimeoutWithoutRollback() throws Exception {
        var started = new CountDownLatch(1); var release = new CountDownLatch(1);
        openai.expect(requestTo(OpenAiModerationProvider.ENDPOINT)).andRespond(request -> {
            started.countDown();
            try { if (!release.await(3, TimeUnit.SECONDS)) throw new AssertionError("API waited for AI"); }
            catch (InterruptedException ex) { Thread.currentThread().interrupt(); }
            throw new SocketTimeoutException("synthetic timeout; never log this upstream message");
        });
        String text = "Bài viết vẫn được lưu khi AI timeout";
        try {
            long id = createPost(text).path("id").asLong();
            assertTrue(started.await(2, TimeUnit.SECONDS));
            assertEquals(PostVisibility.PUBLISHED, posts.findById(id).orElseThrow().getVisibility());
            release.countDown();
            var analysis = observed(TargetType.POST, id, text);
            assertEquals("TIMEOUT", analysis.provider().errorCode()); assertEquals(ModerationProvider.Status.UNAVAILABLE, analysis.provider().analysisStatus());
            assertNull(analysis.decision().recommendedAction());
            assertEquals(text, posts.findById(id).orElseThrow().getText());
        } finally { release.countDown(); }
    }
    @Test void commentApiAlsoReturnsCreatedWhenAiTimesOut() throws Exception {
        Post parent = posts.save(new Post(users.findByEmail("user@cirvia.vn").orElseThrow(), "H2 fixture parent", null, null));
        openai.expect(requestTo(OpenAiModerationProvider.ENDPOINT)).andRespond(request -> { throw new SocketTimeoutException("fixture timeout"); });
        String text = "Bình luận vẫn được lưu khi AI mất kết nối";
        var result = mapper.readTree(mvc.perform(post("/api/v1/posts/" + parent.getId() + "/comments")
                .header(HttpHeaders.AUTHORIZATION, "Bearer " + token).contentType(MediaType.APPLICATION_JSON)
                .content(mapper.writeValueAsBytes(Map.of("text", text))))
                .andExpect(status().isCreated()).andReturn().getResponse().getContentAsByteArray());
        var analysis = observed(TargetType.COMMENT, result.path("id").asLong(), text);
        assertEquals("TIMEOUT", analysis.provider().errorCode()); assertNull(analysis.decision().recommendedAction());
        assertEquals("PUBLISHED", jdbc.queryForObject("select visibility from comments where id=?", String.class, result.path("id").asLong()));
    }
    @Test void rolledBackContentNeverCallsProviderOrLeavesAnObservation() {
        String text = "Nội dung thuộc transaction rollback";
        Long id = new TransactionTemplate(transactions).execute(status -> {
            try { long created = createPost(text).path("id").asLong(); status.setRollbackOnly(); return created; }
            catch (Exception failure) { throw new IllegalStateException("H2 API fixture failed", failure); }
        });
        assertNotNull(id); assertFalse(posts.existsById(id)); assertEquals(0, engine.pendingCount());
        assertTrue(engine.find(TargetType.POST, id, text).isEmpty());
    }
    @Test void anonymousContentWriteCannotTriggerAnAiRequest() throws Exception {
        mvc.perform(post("/api/v1/posts").contentType(MediaType.APPLICATION_JSON).content("{\"text\":\"test\"}"))
                .andExpect(status().isForbidden());
        assertEquals(0, engine.pendingCount());
    }
    @TestConfiguration
    static class HttpStubConfiguration {
        private final RestClient.Builder builder = RestClient.builder();
        @Bean MockRestServiceServer openaiHttpStub() { return MockRestServiceServer.bindTo(builder).build(); }
        @Bean @Primary ModerationProvider testModerationProvider(ModerationProperties properties, ObjectMapper mapper,
                                                                 MockRestServiceServer server) {
            return new OpenAiModerationProvider(properties, builder.build(), mapper);
        }
    }
}
