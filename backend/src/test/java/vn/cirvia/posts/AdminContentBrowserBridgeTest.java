package vn.cirvia.posts;

import com.fasterxml.jackson.databind.ObjectMapper;
import java.nio.file.*;
import java.time.Duration;
import java.util.*;
import javax.sql.DataSource;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.web.server.LocalServerPort;
import org.springframework.test.context.ActiveProfiles;
import vn.cirvia.posts.entity.*;
import vn.cirvia.posts.repository.PostRepository;
import vn.cirvia.comments.entity.Comment;
import vn.cirvia.comments.repository.CommentRepository;
import vn.cirvia.users.repository.UserRepository;
import static org.junit.jupiter.api.Assertions.*;

/** Opt-in bridge for real browser/API mutations on an isolated H2 server. */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@ActiveProfiles("test")
@org.junit.jupiter.api.condition.EnabledIfSystemProperty(named = "t23.browser", matches = "true")
class AdminContentBrowserBridgeTest {
    @LocalServerPort int port;
    @Autowired DataSource dataSource;
    @Autowired ObjectMapper json;
    @Autowired PostRepository posts;
    @Autowired CommentRepository comments;
    @Autowired UserRepository users;
    @Test void browserDeletionMustOnlyTouchH2() throws Exception {
        try (var connection = dataSource.getConnection()) { assertTrue(connection.getMetaData().getURL().startsWith("jdbc:h2:mem:")); }
        var directory = Path.of("target/t23"); Files.createDirectories(directory);
        var done = directory.resolve("browser-done.json"); Files.deleteIfExists(done);
        var author = users.findByEmail("user@cirvia.vn").orElseThrow();
        Post target = null;
        for (int i = 0; i < 11; i++) {
            var post = new Post(author, "T23 H2 QA bài " + i + " — <script>window.t23Unsafe=true</script>",
                    i == 10 ? "/uploads/t23-nonexistent-fallback.png" : null, null);
            posts.saveAndFlush(post); target = post;
        }
        var root = comments.saveAndFlush(new Comment(target, author, "T23 H2 QA bình luận gốc", null));
        var reply = comments.saveAndFlush(new Comment(target, author, "T23 H2 QA trả lời", root));
        long postCount = posts.count(), commentCount = comments.count();
        Files.writeString(directory.resolve("browser-ready.json"), json.writeValueAsString(Map.of(
                "port", port, "database", "H2_IN_MEMORY", "postId", target.getId(), "commentId", root.getId(), "replyId", reply.getId())));
        long deadline = System.nanoTime() + Duration.ofMinutes(4).toNanos();
        while (!Files.exists(done) && System.nanoTime() < deadline) Thread.sleep(200);
        assertTrue(Files.exists(done), "Browser completion evidence missing");
        var evidence = json.readTree(Files.readString(done));
        assertEquals("PASS", evidence.path("result").asText(), "Browser reported failure");
        assertEquals(PostVisibility.DELETED, posts.findById(target.getId()).orElseThrow().getVisibility());
        assertEquals(PostVisibility.DELETED, comments.findById(root.getId()).orElseThrow().getVisibility());
        assertEquals(PostVisibility.DELETED, comments.findById(reply.getId()).orElseThrow().getVisibility());
        assertEquals(postCount, posts.count()); assertEquals(commentCount, comments.count());
    }
}
