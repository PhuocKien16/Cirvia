package vn.cirvia.reports;

import com.fasterxml.jackson.databind.*;
import java.time.Instant;
import java.util.*;
import java.util.concurrent.*;
import org.junit.jupiter.api.*;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.autoconfigure.web.servlet.MockMvcPrint;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.http.MediaType;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.servlet.*;
import vn.cirvia.comments.entity.Comment;
import vn.cirvia.comments.repository.CommentRepository;
import vn.cirvia.posts.entity.*;
import vn.cirvia.posts.repository.PostRepository;
import vn.cirvia.reports.entity.*;
import vn.cirvia.reports.repository.ReportRepository;
import vn.cirvia.users.entity.*;
import vn.cirvia.users.repository.UserRepository;
import static org.junit.jupiter.api.Assertions.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

@SpringBootTest(properties = {"spring.datasource.url=jdbc:h2:mem:t24review;DB_CLOSE_DELAY=-1;MODE=MySQL",
        "spring.datasource.driver-class-name=org.h2.Driver", "spring.datasource.username=sa", "spring.datasource.password=",
        "spring.flyway.enabled=false", "app.bootstrap.seed-demo=true"})
@AutoConfigureMockMvc(print = MockMvcPrint.NONE)
@ActiveProfiles("test")
class AdminReportReviewIntegrationTest {
    @Autowired MockMvc mvc;
    @Autowired ObjectMapper json;
    @Autowired UserRepository users;
    @Autowired PostRepository posts;
    @Autowired CommentRepository comments;
    @Autowired ReportRepository reports;
    String admin, user;
    User reporter, actor, author;
    @BeforeEach void setup() throws Exception {
        admin=login("admin@cirvia.vn","Admin@Cirvia2026!"); user=login("user@cirvia.vn","User@Cirvia2026!");
        reporter=users.findByEmail("user@cirvia.vn").orElseThrow(); actor=users.findByEmail("admin@cirvia.vn").orElseThrow();
        author=users.saveAndFlush(new User(UUID.randomUUID()+"@t24.test","unused-test-hash","T24 author",UserRole.USER));
    }
    String login(String email,String password) throws Exception {
        return body(mvc.perform(post("/api/v1/auth/login").contentType(MediaType.APPLICATION_JSON)
                .content(json.writeValueAsString(Map.of("email",email,"password",password)))).andExpect(status().isOk())).get("token").asText();
    }
    JsonNode body(ResultActions result) throws Exception { return json.readTree(result.andReturn().getResponse().getContentAsByteArray()); }
    Post article() { return posts.saveAndFlush(new Post(author,"Nội dung thực trong DB test "+"dài ".repeat(40),null,null)); }
    Report report(Post post) { return reports.saveAndFlush(new Report(reporter,ReportTargetType.POST,post,null,ReportReason.SPAM,"Giải thích")); }
    Report commentReport(Post post) {
        Comment comment=comments.saveAndFlush(new Comment(post,author,"Bình luận kiểm thử",null));
        return reports.saveAndFlush(new Report(reporter,ReportTargetType.COMMENT,null,comment,ReportReason.HARASSMENT,null));
    }
    String detailPath(long id) { return "/api/v1/admin/reports/"+id; }
    ResultActions review(String token,long id,Map<String,Object> request) throws Exception {
        return mvc.perform(patch(detailPath(id)+"/review").header("Authorization","Bearer "+token)
                .contentType(MediaType.APPLICATION_JSON).content(json.writeValueAsString(request)));
    }
    Map<String,Object> transition(String expected,String state) { return Map.of("expectedState",expected,"state",state); }
    @Test void detailAndReviewRejectAnonymousAndUser() throws Exception {
        Report report=report(article());
        mvc.perform(get(detailPath(report.getId()))).andExpect(status().isForbidden());
        mvc.perform(get(detailPath(report.getId())).header("Authorization","Bearer "+user)).andExpect(status().isForbidden());
        mvc.perform(patch(detailPath(report.getId())+"/review").contentType(MediaType.APPLICATION_JSON)
                .content("{\"expectedState\":\"PENDING\",\"state\":\"REVIEWED\"}")).andExpect(status().isForbidden());
        review(user,report.getId(),transition("PENDING","REVIEWED")).andExpect(status().isForbidden());
        assertEquals(ReportState.PENDING,reports.findById(report.getId()).orElseThrow().getState());
    }
    @Test void detailUsesRealTargetAssociationAndSafeFields() throws Exception {
        Post post=article(); Report first=report(post), second=commentReport(post);
        JsonNode result=body(mvc.perform(get(detailPath(first.getId())).header("Authorization","Bearer "+admin)).andExpect(status().isOk()));
        assertEquals(post.getId().longValue(),result.get("targetPostId").asLong()); assertEquals(post.getText(),result.get("targetText").asText());
        assertEquals("PUBLISHED",result.get("targetVisibility").asText());
        assertTrue(result.path("report").get("targetSnippet").asText().length()<post.getText().length());
        assertFalse(result.toString().contains("passwordHash")); assertFalse(result.toString().contains("token"));
        mvc.perform(get(detailPath(second.getId())).header("Authorization","Bearer "+admin)).andExpect(status().isOk())
                .andExpect(jsonPath("$.report.targetType").value("COMMENT")).andExpect(jsonPath("$.targetPostId").value(post.getId()))
                .andExpect(jsonPath("$.targetText").value("Bình luận kiểm thử"));
    }
    @Test void reviewPersistsServerActorTimeAndNoteWithoutPunishingTarget() throws Exception {
        Post post=article(); Report report=report(post); long count=reports.count(); Instant before=Instant.now();
        var request=new HashMap<String,Object>(transition("PENDING","REVIEWED"));
        request.put("resolutionNote","  Đã đọc nội dung  "); request.put("reviewedById",author.getId()); request.put("reviewedAt","2000-01-01T00:00:00Z"); request.put("targetId",Long.MAX_VALUE);
        JsonNode response=body(review(admin,report.getId(),request).andExpect(status().isOk()));
        assertEquals("REVIEWED",response.at("/report/state").asText()); assertEquals(actor.getId().longValue(),response.at("/report/reviewedById").asLong());
        assertEquals("Đã đọc nội dung",response.at("/report/resolutionNote").asText()); assertTrue(Instant.parse(response.at("/report/reviewedAt").asText()).isAfter(before.minusSeconds(1)));
        review(admin,report.getId(),transition("REVIEWED","RESOLVED")).andExpect(status().isOk()).andExpect(jsonPath("$.report.state").value("RESOLVED"));
        assertEquals(count,reports.count()); assertEquals(PostVisibility.PUBLISHED,posts.findById(post.getId()).orElseThrow().getVisibility());
        assertEquals(UserStatus.ACTIVE,users.findById(author.getId()).orElseThrow().getStatus());
    }
    @Test void validDismissalsAndTerminalLifecycleAreEnforced() throws Exception {
        Report first=report(article()),second=report(article());
        review(admin,first.getId(),transition("PENDING","RESOLVED")).andExpect(status().isBadRequest());
        review(admin,first.getId(),transition("PENDING","DISMISSED")).andExpect(status().isOk());
        review(admin,first.getId(),transition("DISMISSED","REVIEWED")).andExpect(status().isBadRequest());
        review(admin,second.getId(),transition("PENDING","REVIEWED")).andExpect(status().isOk());
        review(admin,second.getId(),transition("REVIEWED","REVIEWED")).andExpect(status().isBadRequest());
        review(admin,second.getId(),transition("REVIEWED","DISMISSED")).andExpect(status().isOk());
    }
    @Test void duplicateStaleReviewReturns409AndDoesNotOverwriteAudit() throws Exception {
        Report report=report(article());
        review(admin,report.getId(),transition("PENDING","REVIEWED")).andExpect(status().isOk());
        var timestamp=reports.findById(report.getId()).orElseThrow().getReviewedAt();
        review(admin,report.getId(),Map.of("expectedState","PENDING","state","DISMISSED","resolutionNote","stale write"))
                .andExpect(status().isConflict());
        var saved=reports.findById(report.getId()).orElseThrow();
        assertEquals(ReportState.REVIEWED,saved.getState()); assertEquals(timestamp,saved.getReviewedAt()); assertNull(saved.getResolutionNote());
    }
    @Test void existingReporterTargetStateCollisionPreservesBothReports() throws Exception {
        Post post=article(); Report old=report(post); old.setState(ReportState.REVIEWED); reports.saveAndFlush(old);
        Report current=report(post); long count=reports.count();
        review(admin,current.getId(),transition("PENDING","REVIEWED")).andExpect(status().isConflict());
        assertEquals(count,reports.count()); assertEquals(ReportState.PENDING,reports.findById(current.getId()).orElseThrow().getState());
        assertNull(reports.findById(current.getId()).orElseThrow().getReviewedAt());
        assertEquals(ReportState.REVIEWED,reports.findById(old.getId()).orElseThrow().getState());
    }
    @Test void invalidRequestsAndIdsAreRejected() throws Exception {
        Report report=report(article());
        review(admin,report.getId(),Map.of("state","REVIEWED")).andExpect(status().isBadRequest());
        review(admin,report.getId(),transition("PENDING","APPROVED")).andExpect(status().isBadRequest());
        review(admin,report.getId(),Map.of("expectedState","PENDING","state","REVIEWED","resolutionNote","a".repeat(1001))).andExpect(status().isBadRequest());
        review(admin,Long.MAX_VALUE,transition("PENDING","REVIEWED")).andExpect(status().isNotFound());
        mvc.perform(get("/api/v1/admin/reports/no").header("Authorization","Bearer "+admin)).andExpect(status().isBadRequest());
        mvc.perform(get("/api/v1/admin/reports/0").header("Authorization","Bearer "+admin)).andExpect(status().isBadRequest());
    }
    @Test void deletedTargetIsUnavailableButReviewDoesNotChangeTarget() throws Exception {
        Post post=article(); Report first=report(post),second=commentReport(post);
        post.setVisibility(PostVisibility.DELETED); post.setDeletedAt(Instant.now()); posts.saveAndFlush(post);
        mvc.perform(get(detailPath(first.getId())).header("Authorization","Bearer "+admin))
                .andExpect(status().isOk()).andExpect(jsonPath("$.targetVisibility").value("DELETED")).andExpect(jsonPath("$.targetText").isEmpty()).andExpect(jsonPath("$.report.targetSnippet").isEmpty());
        mvc.perform(get(detailPath(second.getId())).header("Authorization","Bearer "+admin))
                .andExpect(status().isOk()).andExpect(jsonPath("$.targetVisibility").value("PUBLISHED")).andExpect(jsonPath("$.targetText").isEmpty()).andExpect(jsonPath("$.report.targetSnippet").isEmpty());
        review(admin,second.getId(),transition("PENDING","DISMISSED")).andExpect(status().isOk());
        assertEquals(PostVisibility.DELETED,posts.findById(post.getId()).orElseThrow().getVisibility());
    }
    @Test void noteOmissionPreservesAndBlankExplicitlyClears() throws Exception {
        Report report=report(article()); report.setResolutionNote("Existing note"); reports.saveAndFlush(report);
        review(admin,report.getId(),transition("PENDING","REVIEWED")).andExpect(status().isOk()).andExpect(jsonPath("$.report.resolutionNote").value("Existing note"));
        review(admin,report.getId(),Map.of("expectedState","REVIEWED","state","RESOLVED","resolutionNote","   "))
                .andExpect(status().isOk()).andExpect(jsonPath("$.report.resolutionNote").isEmpty());
    }
    @Test void concurrentAdminsHaveOneWinnerAndOneStaleResponse() throws Exception {
        User other=users.saveAndFlush(new User(UUID.randomUUID()+"@t24.test",actor.getPasswordHash(),"Second admin",UserRole.ADMIN));
        String second=login(other.getEmail(),"Admin@Cirvia2026!"); Report report=report(article());
        ExecutorService executor=Executors.newFixedThreadPool(2); CountDownLatch start=new CountDownLatch(1);
        try {
            Future<Integer> first=executor.submit(()->{start.await();return review(admin,report.getId(),transition("PENDING","REVIEWED")).andReturn().getResponse().getStatus();});
            Future<Integer> last=executor.submit(()->{start.await();return review(second,report.getId(),transition("PENDING","DISMISSED")).andReturn().getResponse().getStatus();});
            start.countDown(); var codes=new ArrayList<>(List.of(first.get(20,TimeUnit.SECONDS),last.get(20,TimeUnit.SECONDS))); Collections.sort(codes);
            assertEquals(List.of(200,409),codes);
            var saved=reports.findById(report.getId()).orElseThrow(); assertNotNull(saved.getReviewedAt());
            assertTrue(EnumSet.of(ReportState.REVIEWED,ReportState.DISMISSED).contains(saved.getState()));
        } finally { executor.shutdownNow(); }
    }
}
