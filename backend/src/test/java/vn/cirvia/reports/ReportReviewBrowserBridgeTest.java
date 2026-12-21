package vn.cirvia.reports;

import com.fasterxml.jackson.databind.ObjectMapper;
import java.nio.file.*;
import java.time.Duration;
import java.util.Map;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.web.server.LocalServerPort;
import org.springframework.test.context.ActiveProfiles;
import javax.sql.DataSource;
import vn.cirvia.comments.entity.Comment;
import vn.cirvia.comments.repository.CommentRepository;
import vn.cirvia.posts.entity.*;
import vn.cirvia.posts.repository.PostRepository;
import vn.cirvia.reports.entity.*;
import vn.cirvia.reports.repository.ReportRepository;
import vn.cirvia.users.repository.UserRepository;
import static org.junit.jupiter.api.Assertions.*;

@org.junit.jupiter.api.condition.EnabledIfSystemProperty(named="t24.browser",matches="true")
@SpringBootTest(webEnvironment=SpringBootTest.WebEnvironment.RANDOM_PORT,properties={
        "spring.datasource.url=jdbc:h2:mem:t24browser;DB_CLOSE_DELAY=-1;MODE=MySQL", "spring.datasource.driver-class-name=org.h2.Driver",
        "spring.datasource.username=sa", "spring.datasource.password=", "spring.flyway.enabled=false", "app.bootstrap.seed-demo=true"})
@ActiveProfiles("test")
class ReportReviewBrowserBridgeTest {
    @LocalServerPort int port;
    @Autowired DataSource source;
    @Autowired UserRepository users;
    @Autowired PostRepository posts;
    @Autowired CommentRepository comments;
    @Autowired ReportRepository reports;
    @Autowired ObjectMapper json;
    @Test void actualBrowserReviewOnlyUsesH2AndNeverPunishesTarget() throws Exception {
        try(var connection=source.getConnection()){assertTrue(connection.getMetaData().getURL().startsWith("jdbc:h2:mem:"));}
        var directory=Path.of("target/t24"); Files.createDirectories(directory);
        var done=directory.resolve("qa-browser-done.json"); Files.deleteIfExists(done);
        var author=users.findByEmail("admin@cirvia.vn").orElseThrow(); var reporter=users.findByEmail("user@cirvia.vn").orElseThrow();
        var stalePost=posts.saveAndFlush(new Post(author,"T24 H2 conflict target",null,null));
        var stale=reports.saveAndFlush(new Report(reporter,ReportTargetType.POST,stalePost,null,ReportReason.SPAM,null));
        var post=posts.saveAndFlush(new Post(author,"T24 H2 parent context — nội dung được giữ nguyên",null,null));
        var comment=comments.saveAndFlush(new Comment(post,author,"T24 H2 COMMENT — kiểm tra đầy đủ nội dung",null));
        var report=reports.saveAndFlush(new Report(reporter,ReportTargetType.COMMENT,null,comment,ReportReason.HARASSMENT,"Chỉ trong DB test H2"));
        long postCount=posts.count(),commentCount=comments.count(),reportCount=reports.count();
        Files.writeString(directory.resolve("qa-browser-ready.json"),json.writeValueAsString(Map.of("database","H2_IN_MEMORY","port",port,
                "reportId",report.getId(),"staleId",stale.getId(),"runId",System.getProperty("t24.browser.runId",""))));
        long deadline=System.nanoTime()+Duration.ofMinutes(4).toNanos();
        while(!Files.exists(done)&&System.nanoTime()<deadline)Thread.sleep(200);
        assertTrue(Files.exists(done),"Browser completion missing");
        assertEquals("PASS",json.readTree(Files.readString(done)).path("result").asText());
        var saved=reports.findById(report.getId()).orElseThrow();
        assertEquals(ReportState.RESOLVED,saved.getState()); assertEquals(author.getId(),saved.getReviewedBy().getId()); assertNotNull(saved.getReviewedAt());
        assertEquals("Đã kiểm tra H2 – giữ nguyên nội dung",saved.getResolutionNote());
        assertEquals(ReportState.DISMISSED,reports.findById(stale.getId()).orElseThrow().getState());
        assertEquals(PostVisibility.PUBLISHED,posts.findById(post.getId()).orElseThrow().getVisibility());
        assertEquals(PostVisibility.PUBLISHED,comments.findById(comment.getId()).orElseThrow().getVisibility());
        assertEquals(postCount,posts.count()); assertEquals(commentCount,comments.count()); assertEquals(reportCount,reports.count());
    }
}
