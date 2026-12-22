package vn.cirvia.audit;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.time.Instant;
import java.util.Map;
import java.util.UUID;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.TestInstance;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.autoconfigure.web.servlet.MockMvcPrint;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.core.io.ByteArrayResource;
import org.springframework.http.HttpMethod;
import org.springframework.http.MediaType;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.datasource.init.ScriptUtils;
import org.springframework.security.crypto.bcrypt.BCryptPasswordEncoder;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.request.MockMvcRequestBuilders;
import org.springframework.transaction.IllegalTransactionStateException;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;
import vn.cirvia.audit.dto.AdminAuditDtos.AuditRecordCommand;
import vn.cirvia.audit.repository.AdminAuditEventRepository;
import vn.cirvia.audit.service.AdminAuditService;
import vn.cirvia.comments.entity.Comment;
import vn.cirvia.comments.repository.CommentRepository;
import vn.cirvia.posts.entity.Post;
import vn.cirvia.posts.entity.PostVisibility;
import vn.cirvia.posts.repository.PostRepository;
import vn.cirvia.reports.entity.Report;
import vn.cirvia.reports.entity.ReportReason;
import vn.cirvia.reports.entity.ReportState;
import vn.cirvia.reports.entity.ReportTargetType;
import vn.cirvia.reports.repository.ReportRepository;
import vn.cirvia.users.entity.User;
import vn.cirvia.users.entity.UserRole;
import vn.cirvia.users.repository.UserRepository;

import static org.junit.jupiter.api.Assertions.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.header;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@SpringBootTest(properties = {
        "spring.datasource.url=jdbc:h2:mem:t34AdminSuite;DB_CLOSE_DELAY=-1;MODE=MySQL;INIT=SET TIME ZONE 'UTC'",
        "spring.flyway.enabled=false",
        "app.moderation.dispatch-delay-ms=3600000"
})
@AutoConfigureMockMvc(print = MockMvcPrint.NONE)
@ActiveProfiles("test")
@TestInstance(TestInstance.Lifecycle.PER_CLASS)
class AdminT34IntegrationTest {

    @Autowired MockMvc mvc;
    @Autowired ObjectMapper json;
    @Autowired JdbcTemplate jdbc;
    @Autowired UserRepository users;
    @Autowired PostRepository posts;
    @Autowired CommentRepository comments;
    @Autowired ReportRepository reports;
    @Autowired AdminAuditEventRepository auditRepository;
    @Autowired AdminAuditService auditService;
    @Autowired PlatformTransactionManager txManager;

    String adminToken;
    String userToken;
    User adminUser;
    User normalUser;
    User targetUser;

    @BeforeAll
    void setupSchemaAndFixtures() throws Exception {
        String v19 = Files.readString(Path.of("src/main/resources/db/migration/V19__content_enforcement_appeals.sql"), StandardCharsets.UTF_8)
                .replaceAll(" CHARACTER SET ascii COLLATE ascii_bin", "")
                .replace(" ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci", "");
        try (var conn = jdbc.getDataSource().getConnection()) {
            ScriptUtils.executeSqlScript(conn, new ByteArrayResource(v19.getBytes(StandardCharsets.UTF_8)));
        }
        adminUser = users.findByEmail("admin@cirvia.vn").orElseThrow();
        normalUser = users.findByEmail("user@cirvia.vn").orElseThrow();
        targetUser = users.saveAndFlush(new User(
                "t34-target@fixture.invalid",
                new BCryptPasswordEncoder(12).encode("Target@Cirvia2026!"),
                "T34 Target Member",
                UserRole.USER
        ));
        adminToken = login("admin@cirvia.vn", "Admin@Cirvia2026!");
        userToken = login("user@cirvia.vn", "User@Cirvia2026!");
    }

    String login(String email, String password) throws Exception {
        return call("POST", "/api/v1/auth/login", null, Map.of("email", email, "password", password), 200)
                .path("token").asText();
    }

    JsonNode call(String method, String path, String token, Object body, int expectedStatus) throws Exception {
        var builder = MockMvcRequestBuilders.request(HttpMethod.valueOf(method), path);
        if (token != null) {
            builder.header("Authorization", "Bearer " + token);
        }
        if (body != null) {
            builder.contentType(MediaType.APPLICATION_JSON).content(json.writeValueAsBytes(body));
        }
        var response = mvc.perform(builder).andExpect(status().is(expectedStatus)).andReturn().getResponse();
        return response.getContentAsByteArray().length == 0
                ? json.nullNode()
                : json.readTree(response.getContentAsByteArray());
    }

    @Test
    void securityDistinguishesUnauthenticatedSessionHeaderFromAuthenticatedNonAdmin() throws Exception {
        // Anonymous / expired token hits authenticationEntryPoint -> sets X-Cirvia-Auth-Error: SESSION_REQUIRED
        mvc.perform(get("/api/v1/admin/dashboard/summary"))
                .andExpect(status().isForbidden())
                .andExpect(header().string("X-Cirvia-Auth-Error", "SESSION_REQUIRED"));

        mvc.perform(get("/api/v1/admin/audit-events").header("Authorization", "Bearer invalid-expired-token"))
                .andExpect(status().isForbidden())
                .andExpect(header().string("X-Cirvia-Auth-Error", "SESSION_REQUIRED"));

        // Authenticated non-ADMIN hits accessDenied -> 403 WITHOUT SESSION_REQUIRED header
        var res = mvc.perform(get("/api/v1/admin/audit-events").header("Authorization", "Bearer " + userToken))
                .andExpect(status().isForbidden())
                .andReturn().getResponse();
        assertNull(res.getHeader("X-Cirvia-Auth-Error"));
    }

    @Test
    void adminReadsDenyRegularUsersAndRejectBadFilters() throws Exception {
        for (String path : new String[]{"reports/statistics", "dashboard/summary", "appeals/statistics",
                "audit-events/export", "audit-events/AE-1"}) {
            mvc.perform(get("/api/v1/admin/" + path).header("Authorization", "Bearer " + userToken))
                    .andExpect(status().isForbidden()).andExpect(header().doesNotExist("X-Cirvia-Auth-Error"));
        }
        for (String filter : new String[]{"size=51", "page=-1", "targetType=CHAT", "actionType=UNKNOWN",
                "actorId=0", "from=yesterday", "from=2026-12-01T00:00:00Z&to=2026-11-30T00:00:00Z"}) {
            mvc.perform(get("/api/v1/admin/audit-events?" + filter).header("Authorization", "Bearer " + adminToken))
                    .andExpect(status().isBadRequest());
        }
        assertFalse(AdminAuditService.sanitizeReason("password=fixture-only").contains("fixture-only"));
        assertTrue(AdminAuditService.csvCell("  =1").startsWith("\"'"));
    }

    @Test
    void reportStatisticsAndDashboardSummaryRemainAccurateAboveFiftyReports() throws Exception {
        reports.deleteAll();
        // Verify zero-report distribution
        JsonNode emptyStats = call("GET", "/api/v1/admin/reports/statistics", adminToken, null, 200);
        assertEquals(0L, emptyStats.path("total").asLong());
        assertEquals(0L, emptyStats.at("/byTargetType/POST").asLong());
        assertEquals(0L, emptyStats.at("/byTargetType/COMMENT").asLong());

        // Seed 65 reports (> 50-report page cap): 41 POST reports (including deleted post) + 24 COMMENT reports
        Post activePost = posts.saveAndFlush(new Post(targetUser, "Bài viết kiểm thử thống kê T34", null, null));
        Post deletedPost = new Post(targetUser, "Bài viết đã xóa nhưng giữ lịch sử báo cáo", null, null);
        deletedPost.setVisibility(PostVisibility.DELETED);
        deletedPost.setDeletedAt(Instant.now());
        deletedPost = posts.saveAndFlush(deletedPost);
        Comment targetComment = comments.saveAndFlush(new Comment(activePost, targetUser, "Bình luận kiểm thử thống kê T34", null));

        for (int i = 0; i < 40; i++) {
            Report r = new Report(normalUser, ReportTargetType.POST, activePost, null, ReportReason.SPAM, "Chi tiết báo cáo #" + i);
            r.setState(i % 2 == 0 ? ReportState.RESOLVED : ReportState.DISMISSED);
            r.setReviewedAt(Instant.now());
            reports.save(r);
        }
        Report delReport = new Report(normalUser, ReportTargetType.POST, deletedPost, null, ReportReason.HARASSMENT, "Báo cáo bài đã xóa");
        delReport.setState(ReportState.PENDING);
        reports.save(delReport);

        for (int i = 0; i < 24; i++) {
            Report r = new Report(normalUser, ReportTargetType.COMMENT, null, targetComment, ReportReason.INAPPROPRIATE, "Báo cáo bình luận #" + i);
            r.setState(i < 5 ? ReportState.REVIEWED : ReportState.RESOLVED);
            r.setReviewedAt(Instant.now());
            reports.save(r);
        }
        reports.flush();

        JsonNode stats = call("GET", "/api/v1/admin/reports/statistics", adminToken, null, 200);
        assertEquals(65L, stats.path("total").asLong());
        assertEquals(1L, stats.path("PENDING").asLong());
        assertEquals(5L, stats.path("REVIEWED").asLong());
        assertEquals(39L, stats.path("RESOLVED").asLong());
        assertEquals(20L, stats.path("DISMISSED").asLong());
        assertEquals(41L, stats.at("/byTargetType/POST").asLong());
        assertEquals(24L, stats.at("/byTargetType/COMMENT").asLong());

        JsonNode summary = call("GET", "/api/v1/admin/dashboard/summary", adminToken, null, 200);
        assertEquals(65L, summary.at("/reports/total").asLong());
        assertEquals(41L, summary.at("/reports/byTargetType/POST").asLong());
        assertEquals(24L, summary.at("/reports/byTargetType/COMMENT").asLong());
        assertTrue(summary.at("/users/total").asLong() >= 3L);

        // Verify filtered admin reports search
        JsonNode filtered = call("GET", "/api/v1/admin/reports?targetType=COMMENT&state=REVIEWED&size=10", adminToken, null, 200);
        assertEquals(5L, filtered.path("totalElements").asLong());
        assertEquals(24, call("GET", "/api/v1/admin/reports?q=Bình luận kiểm thử", adminToken, null, 200)
                .path("totalElements").asInt());
        assertEquals(0, call("GET", "/api/v1/admin/reports?q=xóa nhưng giữ", adminToken, null, 200)
                .path("totalElements").asInt());
    }

    @Test
    void auditRecordsActionsAtomicallyRollsBackOnFailureAndProtectsSecretsAndCsv() throws Exception {
        long beforeCount = auditRepository.count();

        // 1. Calling record() outside transaction must fail (Propagation.MANDATORY)
        assertThrows(IllegalTransactionStateException.class, () -> auditService.record(new AuditRecordCommand(
                adminUser.getId(), "ACCOUNT_LOCK", "USER", targetUser.getId(),
                "ACTIVE", "SUSPENDED", "Không có transaction", "USER", targetUser.getId(), null, Instant.now()
        )));

        // 2. Rolled-back transaction must write ZERO audit events
        TransactionTemplate tx = new TransactionTemplate(txManager);
        assertThrows(IllegalStateException.class, () -> tx.executeWithoutResult(status -> {
            auditService.record(new AuditRecordCommand(
                    adminUser.getId(), "ACCOUNT_LOCK", "USER", targetUser.getId(),
                    "ACTIVE", "SUSPENDED", "Thử nghiệm rollback", "USER", targetUser.getId(), null, Instant.now()
            ));
            auditRepository.flush();
            throw new IllegalStateException("Simulated business failure after audit write");
        }));
        assertEquals(beforeCount, auditRepository.count());

        // 3. Real User Lock & Unlock writes structured audit records
        call("PATCH", "/api/v1/admin/users/" + targetUser.getId() + "/status", adminToken, Map.of("status", "SUSPENDED"), 200);
        call("PATCH", "/api/v1/admin/users/" + targetUser.getId() + "/status", adminToken, Map.of("status", "ACTIVE"), 200);

        // 4. Enforcement Hide -> User Appeal -> Admin Appeal Accept (with formula-like note & dummy token to verify sanitization)
        Post post = posts.saveAndFlush(new Post(normalUser, "Bài viết kiểm thử khiếu nại và audit T34", null, null));
        JsonNode hideReceipt = call("POST", "/api/v1/admin/posts/" + post.getId() + "/enforcement", adminToken, Map.of(
                "commandKey", UUID.randomUUID().toString(),
                "action", "HIDE",
                "expectedRevision", 0,
                "reason", "=CMD('calc') Vi phạm thử nghiệm kèm Bearer secretJwtTokenValue123456"
        ), 200);
        long decisionId = hideReceipt.at("/decision/decision/id").asLong();

        JsonNode submittedAppeal = call("POST", "/api/v1/enforcement-decisions/" + decisionId + "/appeals", userToken, Map.of(
                "commandKey", UUID.randomUUID().toString(),
                "reason", "Nội dung học thuật hợp lệ, xin khôi phục."
        ), 200);
        long appealId = submittedAppeal.path("id").asLong();

        // Check Appeals Statistics & Search Enrichment before review
        JsonNode appealStatsBefore = call("GET", "/api/v1/admin/appeals/statistics", adminToken, null, 200);
        assertTrue(appealStatsBefore.path("SUBMITTED").asLong() >= 1L);

        JsonNode appealPage = call("GET", "/api/v1/admin/appeals?status=SUBMITTED&targetType=POST&q=học thuật", adminToken, null, 200);
        assertTrue(appealPage.path("totalElements").asLong() >= 1L);
        assertEquals(normalUser.getDisplayName(), appealPage.at("/content/0/owner/displayName").asText());

        // Accept appeal
        call("POST", "/api/v1/admin/appeals/" + appealId + "/review", adminToken, Map.of(
                "commandKey", UUID.randomUUID().toString(),
                "expectedRevision", 0,
                "outcome", "ACCEPTED",
                "reason", "Chấp nhận khôi phục sau khi đối chiếu ngữ cảnh.",
                "privateNote", "Ghi chú nội bộ chỉ dành cho admin"
        ), 200);

        // Verify audit query & redaction
        JsonNode auditPage = call("GET", "/api/v1/admin/audit-events?size=20", adminToken, null, 200);
        assertTrue(auditPage.path("totalElements").asLong() >= 5L);
        String serialized = auditPage.toString();
        assertFalse(serialized.contains("secretJwtTokenValue123456"), "Bearer token pattern must be redacted");
        assertFalse(serialized.contains("Ghi chú nội bộ chỉ dành cho admin"), "Private internal note must not leak into general audit reason");

        String byActor = "/api/v1/admin/audit-events?size=1&actorId=" + adminUser.getId();
        JsonNode first = call("GET", byActor, adminToken, null, 200);
        JsonNode second = call("GET", byActor + "&page=1", adminToken, null, 200);
        assertEquals(1, first.path("content").size());
        assertNotEquals(first.at("/content/0/eventKey"), second.at("/content/0/eventKey"));
        assertEquals(1, call("GET", byActor + "&q=APPEAL_ACCEPT", adminToken, null, 200)
                .path("totalElements").asInt());

        // Filter by actionType=ACCOUNT_LOCK
        JsonNode lockOnly = call("GET", "/api/v1/admin/audit-events?actionType=ACCOUNT_LOCK&targetType=USER", adminToken, null, 200);
        assertTrue(lockOnly.path("totalElements").asLong() >= 1L);
        String eventKey = lockOnly.at("/content/0/eventKey").asText();
        JsonNode detail = call("GET", "/api/v1/admin/audit-events/" + eventKey, adminToken, null, 200);
        assertEquals("ACCOUNT_LOCK", detail.path("actionType").asText());
        assertEquals(adminUser.getDisplayName(), detail.at("/actor/displayName").asText());

        // Verify CSV export formula-injection protection
        byte[] csvBytes = mvc.perform(get("/api/v1/admin/audit-events/export")
                        .header("Authorization", "Bearer " + adminToken))
                .andExpect(status().isOk())
                .andReturn().getResponse().getContentAsByteArray();
        String csvText = new String(csvBytes, StandardCharsets.UTF_8);
        assertTrue(csvText.contains("\"'=CMD('calc')"), "Formula-starting cell must be single-quote escaped in CSV");
        assertFalse(csvText.contains("secretJwtTokenValue123456"));
    }
}
