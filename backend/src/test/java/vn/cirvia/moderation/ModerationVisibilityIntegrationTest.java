package vn.cirvia.moderation;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import java.time.Instant;
import java.util.*;
import java.util.stream.StreamSupport;
import org.junit.jupiter.api.*;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.autoconfigure.web.servlet.MockMvcPrint;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.http.MediaType;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.servlet.*;
import vn.cirvia.comments.entity.Comment;
import vn.cirvia.comments.repository.CommentRepository;
import vn.cirvia.posts.entity.*;
import vn.cirvia.posts.repository.*;
import vn.cirvia.users.entity.*;
import vn.cirvia.users.repository.UserRepository;
import static org.junit.jupiter.api.Assertions.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

/** Real controllers/security/JPA on H2 fixtures only; no writes to the developer's MySQL database. */
@SpringBootTest(properties = {"app.moderation.enabled=false",
        "spring.datasource.url=jdbc:h2:mem:fixT25T26Visibility;DB_CLOSE_DELAY=-1;MODE=MySQL"})
@AutoConfigureMockMvc(print = MockMvcPrint.NONE)
@ActiveProfiles("test")
class ModerationVisibilityIntegrationTest {
    @Autowired MockMvc mvc;
    @Autowired ObjectMapper json;
    @Autowired UserRepository users;
    @Autowired PostRepository posts;
    @Autowired CommentRepository comments;
    @Autowired SavedPostRepository saved;
    @Autowired PasswordEncoder passwords;
    User author, viewer;
    String ownerToken, viewerToken, adminToken;

    @BeforeEach void setup() throws Exception {
        author = users.findByEmail("user@cirvia.vn").orElseThrow();
        viewer = users.saveAndFlush(new User("visibility-" + UUID.randomUUID() + "@test.invalid",
                passwords.encode("VisibilityTest#123"), "Người xem thử", UserRole.USER));
        ownerToken = login("user@cirvia.vn", "User@Cirvia2026!");
        viewerToken = login(viewer.getEmail(), "VisibilityTest#123");
        adminToken = login("admin@cirvia.vn", "Admin@Cirvia2026!");
    }
    String login(String email, String password) throws Exception {
        return body(mvc.perform(post("/api/v1/auth/login").contentType(MediaType.APPLICATION_JSON)
                .content(json.writeValueAsBytes(Map.of("email", email, "password", password))))
                .andExpect(status().isOk())).path("token").asText();
    }
    JsonNode body(ResultActions result) throws Exception {
        return json.readTree(result.andReturn().getResponse().getContentAsByteArray());
    }
    ResultActions read(String path, String token) throws Exception {
        return mvc.perform(get(path).header("Authorization", "Bearer " + token));
    }
    Post article(PostVisibility visibility) {
        var result = new Post(author, "Nội dung fixture " + UUID.randomUUID(), null, null);
        result.setVisibility(visibility); return posts.saveAndFlush(result);
    }
    Comment comment(Post post, Comment parent, PostVisibility visibility) {
        var result = new Comment(post, author, "Bình luận fixture " + UUID.randomUUID(), parent);
        result.setVisibility(visibility); return comments.saveAndFlush(result);
    }
    boolean contains(JsonNode page, long id) {
        return StreamSupport.stream(page.path("content").spliterator(), false).anyMatch(row -> row.path("id").asLong() == id);
    }
    void reply(Post post, Comment parent, int expectedStatus) throws Exception {
        mvc.perform(post("/api/v1/posts/" + post.getId() + "/comments")
                .header("Authorization", "Bearer " + viewerToken).contentType(MediaType.APPLICATION_JSON)
                .content(json.writeValueAsBytes(Map.of("text", "Trả lời thử", "parentCommentId", parent.getId()))))
                .andExpect(status().is(expectedStatus));
    }

    @Test void hiddenRootAndItsPublishedRepliesAreExcludedFromPublicRowsAndCounts() throws Exception {
        var post = article(PostVisibility.PUBLISHED);
        var root = comment(post, null, PostVisibility.HIDDEN);
        comment(post, root, PostVisibility.PUBLISHED);
        var visible = comment(post, null, PostVisibility.PUBLISHED);
        var rows = body(read("/api/v1/posts/" + post.getId() + "/comments", viewerToken).andExpect(status().isOk()));
        assertEquals(1, rows.size()); assertEquals(visible.getId().longValue(), rows.get(0).path("id").asLong());
        read("/api/v1/posts/" + post.getId(), viewerToken).andExpect(status().isOk())
                .andExpect(jsonPath("$.commentCount").value(1));
        var feed = body(read("/api/v1/posts?size=100", viewerToken).andExpect(status().isOk()));
        var item = StreamSupport.stream(feed.path("content").spliterator(), false)
                .filter(row -> row.path("id").asLong() == post.getId()).findFirst().orElseThrow();
        assertEquals(1, item.path("commentCount").asLong());
        read("/api/v1/admin/posts/" + post.getId(), adminToken).andExpect(status().isOk())
                .andExpect(jsonPath("$.commentCount").value(2)); // ADMIN's original own-status count is preserved
    }

    @Test void hiddenPostDoesNotLeakViaPublicDetailCommentsFeedProfileOrSaved() throws Exception {
        var post = article(PostVisibility.HIDDEN);
        comment(post, null, PostVisibility.PUBLISHED);
        saved.saveAndFlush(new SavedPost(viewer, post, Instant.now()));
        read("/api/v1/posts/" + post.getId(), viewerToken).andExpect(status().isNotFound());
        read("/api/v1/posts/" + post.getId() + "/comments", viewerToken).andExpect(status().isNotFound());
        for (String path : List.of("/api/v1/posts?size=100", "/api/v1/users/" + author.getId() + "/posts?size=100",
                "/api/v1/posts/saved")) {
            assertFalse(contains(body(read(path, viewerToken).andExpect(status().isOk())), post.getId()));
        }
        assertTrue(contains(body(read("/api/v1/posts/me?size=100", ownerToken).andExpect(status().isOk())), post.getId()));
        read("/api/v1/admin/posts/" + post.getId(), adminToken).andExpect(status().isOk())
                .andExpect(jsonPath("$.visibility").value("HIDDEN")).andExpect(jsonPath("$.commentCount").value(1));
    }

    @Test void deletedTimestampAlsoGuardsCommentReadsWritesAndPublicProfileMetadata() throws Exception {
        long before = body(read("/api/v1/users/" + author.getId(), viewerToken).andExpect(status().isOk()))
                .path("totalPostCount").asLong();
        var post = article(PostVisibility.PUBLISHED);
        post.setDeletedAt(Instant.now()); posts.saveAndFlush(post);
        var root = comment(post, null, PostVisibility.PUBLISHED);
        read("/api/v1/posts/" + post.getId() + "/comments", viewerToken).andExpect(status().isNotFound());
        reply(post, root, 404);
        assertFalse(contains(body(read("/api/v1/users/" + author.getId() + "/posts?size=100", viewerToken)
                .andExpect(status().isOk())), post.getId()));
        assertEquals(before, body(read("/api/v1/users/" + author.getId(), viewerToken).andExpect(status().isOk()))
                .path("totalPostCount").asLong());
    }

    @Test void replyToHiddenRootOrItsPublishedReplyIsRejectedBeforeSaving() throws Exception {
        var post = article(PostVisibility.PUBLISHED);
        var root = comment(post, null, PostVisibility.HIDDEN);
        var child = comment(post, root, PostVisibility.PUBLISHED);
        long before = comments.count();
        reply(post, root, 400); reply(post, child, 400);
        assertEquals(before, comments.count());
    }

    @Test void effectiveVisibilityFollowsParentStateWithoutRestoringAChildsOwnHiddenState() throws Exception {
        var post = article(PostVisibility.PUBLISHED);
        var root = comment(post, null, PostVisibility.HIDDEN);
        comment(post, root, PostVisibility.PUBLISHED);
        comment(post, root, PostVisibility.HIDDEN);
        assertEquals(0, body(read("/api/v1/posts/" + post.getId() + "/comments", viewerToken).andExpect(status().isOk())).size());
        root.setVisibility(PostVisibility.PUBLISHED); comments.saveAndFlush(root); // H2 persisted-state fixture, no RESTORE API claim
        assertEquals(2, body(read("/api/v1/posts/" + post.getId() + "/comments", viewerToken).andExpect(status().isOk())).size());
    }

    @Test void deletedCommentTimestampBlocksItsTextRepliesAndNewReplies() throws Exception {
        var post = article(PostVisibility.PUBLISHED);
        var root = comment(post, null, PostVisibility.PUBLISHED);
        root.setDeletedAt(Instant.now()); comments.saveAndFlush(root);
        comment(post, root, PostVisibility.PUBLISHED);
        assertEquals(0, body(read("/api/v1/posts/" + post.getId() + "/comments", viewerToken).andExpect(status().isOk())).size());
        reply(post, root, 400);
        read("/api/v1/posts/" + post.getId(), viewerToken).andExpect(jsonPath("$.commentCount").value(0));
    }

    @Test void malformedCrossPostParentDoesNotExposeChildOrAcceptReply() throws Exception {
        var first = article(PostVisibility.PUBLISHED); var second = article(PostVisibility.PUBLISHED);
        var root = comment(first, null, PostVisibility.PUBLISHED);
        var child = comment(second, root, PostVisibility.PUBLISHED);
        assertEquals(0, body(read("/api/v1/posts/" + second.getId() + "/comments", viewerToken).andExpect(status().isOk())).size());
        reply(second, child, 400);
    }

    @Test void adminCanReviewHiddenRowsButUserAndAnonymousCannotUseAdminEndpoints() throws Exception {
        var post = article(PostVisibility.HIDDEN); comment(post, null, PostVisibility.HIDDEN);
        String detail = "/api/v1/admin/posts/" + post.getId();
        String list = "/api/v1/admin/comments?postId=" + post.getId();
        for (String path : List.of(detail, list)) {
            mvc.perform(get(path)).andExpect(status().isForbidden());
            read(path, viewerToken).andExpect(status().isForbidden());
            read(path, adminToken).andExpect(status().isOk());
        }
    }
}
