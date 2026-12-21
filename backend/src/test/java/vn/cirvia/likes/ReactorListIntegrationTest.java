package vn.cirvia.likes;

import com.fasterxml.jackson.databind.*;
import java.util.*;
import org.junit.jupiter.api.*;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.ValueSource;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.*;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.mock.mockito.SpyBean;
import org.springframework.http.MediaType;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.test.context.*;
import org.springframework.test.web.servlet.*;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;
import vn.cirvia.users.entity.*;
import vn.cirvia.users.repository.UserRepository;
import vn.cirvia.likes.repository.ReactionRepository;
import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;
import static org.mockito.ArgumentMatchers.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;

@SpringBootTest(properties={"app.bootstrap.seed-demo=false","app.chat.cleanup-enabled=false","app.moderation.enabled=false","logging.level.root=WARN","debug=false"})
@AutoConfigureMockMvc(print=MockMvcPrint.NONE) @ActiveProfiles("test") @TestInstance(TestInstance.Lifecycle.PER_CLASS)
class ReactorListIntegrationTest {
    @Autowired MockMvc mvc;
    @Autowired ObjectMapper json;
    @Autowired JdbcTemplate jdbc;
    @Autowired UserRepository users;
    @Autowired PasswordEncoder encoder;
    @SpyBean ReactionRepository repository;
    String hash;
    record Account(long id, String token) { @Override public String toString() { return "Account[redacted]"; } }

    @DynamicPropertySource static void database(DynamicPropertyRegistry p) {
        p.add("spring.flyway.enabled", () -> false);
        String url = System.getenv("T31_MYSQL_URL");
        if (url == null || url.isBlank()) {
            p.add("spring.datasource.url", () -> "jdbc:h2:mem:cirvia_reactor_list;DB_CLOSE_DELAY=-1;MODE=MySQL");
        } else {
            if (!url.matches("jdbc:mysql://(?:localhost|127[.]0[.]0[.]1):[0-9]+/cirvia_t31_validation_[a-zA-Z0-9_]+(?:[?].*)?")) {
                throw new IllegalStateException("Only isolated T31 validation database is allowed");
            }
            p.add("spring.datasource.url", () -> url);
            p.add("spring.datasource.username", () -> System.getenv().getOrDefault("T31_MYSQL_USER", "root"));
            p.add("spring.datasource.password", () -> System.getenv().getOrDefault("T31_MYSQL_PASSWORD", ""));
            p.add("spring.datasource.driver-class-name", () -> "com.mysql.cj.jdbc.Driver");
            p.add("spring.jpa.hibernate.ddl-auto", () -> "validate");
            p.add("spring.jpa.properties.hibernate.dialect", () -> "");
        }
    }
    @BeforeAll void password() { hash = encoder.encode("ReactorReadTest@2026!"); }
    Account account(boolean login) throws Exception { return account(login, UserRole.USER); }
    Account account(boolean login, UserRole role) throws Exception {
        String email = "reactor-" + UUID.randomUUID() + "@fixture.invalid";
        var user = users.saveAndFlush(new User(email, hash, "Tên công khai", role));
        if (!login) return new Account(user.getId(), null);
        var result = call(null, post("/api/v1/auth/login").contentType(MediaType.APPLICATION_JSON)
                .content(json.writeValueAsBytes(Map.of("email", email, "password", "ReactorReadTest@2026!"))), 200);
        return new Account(user.getId(), result.path("token").asText());
    }
    JsonNode call(Account actor, MockHttpServletRequestBuilder request, int status) throws Exception {
        if (actor != null) request.header("Authorization", "Bearer " + actor.token());
        var response = mvc.perform(request).andReturn().getResponse();
        assertEquals(status, response.getStatus(), "HTTP status mismatch; private response omitted");
        return response.getContentAsByteArray().length == 0 ? json.nullNode() : json.readTree(response.getContentAsByteArray());
    }
    long postBy(Account actor) throws Exception {
        return call(actor, post("/api/v1/posts").contentType(MediaType.APPLICATION_JSON).content("{\"text\":\"Isolated reactor test\"}"), 201).path("id").asLong();
    }
    long commentBy(Account actor, long post, Long parent) throws Exception {
        var body = new HashMap<String, Object>(); body.put("text", "Isolated comment");
        if (parent != null) body.put("parentCommentId", parent);
        return call(actor, post("/api/v1/posts/" + post + "/comments").contentType(MediaType.APPLICATION_JSON)
                .content(json.writeValueAsBytes(body)), 201).path("id").asLong();
    }
    String target(long post, Long comment) { return "/api/v1/posts/" + post + (comment == null ? "" : "/comments/" + comment); }
    void vote(Account actor, long post, Long comment, ReactionType type) throws Exception {
        call(actor, put(target(post, comment) + "/reaction").contentType(MediaType.APPLICATION_JSON)
                .content(json.writeValueAsBytes(Map.of("type", type.name()))), 200);
    }
    void seed(long user, long target, boolean comment, ReactionType type) {
        jdbc.update("insert into " + (comment ? "comment_reactions" : "post_likes")
                + "(user_id," + (comment ? "comment_id" : "post_id") + ",reaction_type,created_at) values(?,?,?,CURRENT_TIMESTAMP)",
                user, target, type.name());
    }
    Set<String> keys(JsonNode node) { Set<String> fields = new HashSet<>(); node.fieldNames().forEachRemaining(fields::add); return fields; }

    @ParameterizedTest @ValueSource(booleans={false,true})
    void sevenTypesAndOnlyFourPublicFields(boolean comment) throws Exception {
        var owner = account(true); long post = postBy(owner); Long child = comment ? commentBy(owner, post, null) : null;
        for (var type : ReactionType.values()) { var actor = account(true); vote(actor, post, child, type); }
        var request = get(target(post, child) + "/reactions/users").header("Authorization", "Bearer " + owner.token());
        var response = mvc.perform(request).andReturn().getResponse(); assertEquals(200, response.getStatus());
        assertTrue(response.getHeader("Cache-Control").contains("private")); assertTrue(response.getHeader("Cache-Control").contains("no-store"));
        var page = json.readTree(response.getContentAsByteArray());
        assertEquals(7, page.path("items").size()); assertEquals(7, page.path("totalElements").asInt());
        assertEquals(7, page.path("visibleSummary").path("totalCount").asInt());
        for (var type : ReactionType.values()) {
            assertEquals(1, page.path("visibleSummary").path("counts").path(type.name()).asInt());
            var filtered = call(owner, get(target(post, child) + "/reactions/users").param("type", type.name()), 200);
            assertEquals(1, filtered.path("items").size()); assertEquals(type.name(), filtered.path("items").get(0).path("reactionType").asText());
            assertEquals(7, filtered.path("visibleSummary").path("totalCount").asInt());
        }
        long previous = 0;
        for (var item : page.path("items")) {
            assertEquals(Set.of("userId", "displayName", "avatarUrl", "reactionType"), keys(item));
            assertTrue(item.path("userId").asLong() > previous); previous = item.path("userId").asLong();
            assertEquals("Tên công khai", item.path("displayName").asText()); assertTrue(item.path("avatarUrl").isNull());
        }
    }

    @ParameterizedTest @ValueSource(booleans={false,true})
    void pagesAreBoundedOrderedAndFilterCountsAreGlobalToVisibleUsers(boolean comment) throws Exception {
        var owner = account(true); long post = postBy(owner); Long child = comment ? commentBy(owner, post, null) : null;
        for (int index = 0; index < 64; index++) {
            var actor = account(false); seed(actor.id(), child == null ? post : child, comment, index % 2 == 0 ? ReactionType.LIKE : ReactionType.LOVE);
        }
        String url = target(post, child) + "/reactions/users";
        clearInvocations(repository);
        var first = call(owner, get(url), 200);
        assertEquals(20, first.path("items").size()); assertEquals(64, first.path("totalElements").asInt()); assertEquals(4, first.path("totalPages").asInt());
        verify(repository, times(1)).visibleCounts(eq(comment), eq(owner.id()), eq(child == null ? post : child));
        verify(repository, times(1)).reactors(eq(comment), eq(owner.id()), eq(child == null ? post : child), isNull(), eq(0L), eq(20));
        var second = call(owner, get(url).param("page", "1"), 200);
        assertTrue(second.path("items").get(0).path("userId").asLong() > first.path("items").get(19).path("userId").asLong());
        assertEquals(4, call(owner, get(url).param("page", "3"), 200).path("items").size());
        assertEquals(0, call(owner, get(url).param("page", "4"), 200).path("items").size());
        assertEquals(0, call(owner, get(url).param("page", "2147483647").param("size", "50"), 200).path("items").size());
        var love = call(owner, get(url).param("type", "LOVE").param("size", "50"), 200);
        assertEquals(32, love.path("items").size()); assertEquals(32, love.path("totalElements").asInt());
        assertEquals(64, love.path("visibleSummary").path("totalCount").asInt());
        assertEquals(32, love.path("visibleSummary").path("counts").path("LIKE").asInt());
    }

    @ParameterizedTest @ValueSource(booleans={false,true})
    void blockedBothDirectionsAndInactiveAccountsAreFilteredBeforePagination(boolean comment) throws Exception {
        var viewer = account(true); var visible = account(false); var outgoing = account(false); var incoming = account(true); var inactive = account(false);
        long post = postBy(viewer); Long child = comment ? commentBy(viewer, post, null) : null;
        for (var actor : List.of(visible, outgoing, incoming, inactive)) seed(actor.id(), child == null ? post : child, comment, ReactionType.LOVE);
        call(viewer, post("/api/v1/users/" + outgoing.id() + "/block"), 200);
        call(incoming, post("/api/v1/users/" + viewer.id() + "/block"), 200);
        jdbc.update("update users set status='SUSPENDED' where id=?", inactive.id());
        var page = call(viewer, get(target(post, child) + "/reactions/users").param("size", "1").param("userId", "999999"), 200);
        assertEquals(1, page.path("items").size()); assertEquals(visible.id(), page.path("items").get(0).path("userId").asLong());
        assertEquals(1, page.path("totalElements").asInt()); assertEquals(1, page.path("visibleSummary").path("totalCount").asInt());
        assertEquals(4, call(viewer, get(target(post, child) + "/reactions"), 200).path("totalCount").asInt());
        var empty = call(viewer, get(target(post, child) + "/reactions/users").param("page", "1").param("size", "1"), 200);
        assertEquals(0, empty.path("items").size());
    }

    @Test void postCommentRootAuthorAndMismatchAccessAreCheckedOnEveryPage() throws Exception {
        var author = account(true); var viewer = account(true, UserRole.ADMIN);
        long post = postBy(author), other = postBy(author), root = commentBy(author, post, null), reply = commentBy(author, post, root);
        vote(viewer, post, null, ReactionType.LIKE); vote(viewer, post, reply, ReactionType.CARE);
        String postUrl = target(post, null) + "/reactions/users", replyUrl = target(post, reply) + "/reactions/users";
        call(viewer, get(target(other, reply) + "/reactions/users"), 404);
        for (String visibility : List.of("HIDDEN", "DELETED")) {
            jdbc.update("update posts set visibility=? where id=?", visibility, post);
            call(viewer, get(postUrl).param("page", "1"), 404); call(viewer, get(replyUrl), 404);
        }
        jdbc.update("update posts set visibility='PUBLISHED',deleted_at=CURRENT_TIMESTAMP where id=?", post); call(viewer, get(postUrl), 404);
        jdbc.update("update posts set deleted_at=null where id=?", post);
        for (String visibility : List.of("HIDDEN", "DELETED")) {
            jdbc.update("update comments set visibility=? where id=?", visibility, root); call(viewer, get(replyUrl), 404);
        }
        jdbc.update("update comments set visibility='PUBLISHED' where id=?", root);
        jdbc.update("update comments set deleted_at=CURRENT_TIMESTAMP where id=?", reply); call(viewer, get(replyUrl), 404);
        jdbc.update("update comments set deleted_at=null where id=?", reply);
        jdbc.update("update users set status='SUSPENDED' where id=?", author.id()); call(viewer, get(postUrl), 404); call(viewer, get(replyUrl), 404);
        jdbc.update("update users set status='ACTIVE' where id=?", author.id());
        call(author, post("/api/v1/users/" + viewer.id() + "/block"), 200);
        var denied = call(viewer, get(replyUrl), 404);
        assertEquals(Set.of("code", "message", "fieldErrors", "requestId"), keys(denied));
        assertFalse(denied.has("items")); assertFalse(denied.has("visibleSummary"));
    }

    @Test void aBlockedCommentAuthorOrRootCannotRevealReactionUsers() throws Exception {
        var poster = account(true); var commenter = account(true); var viewer = account(true);
        long post = postBy(poster), root = commentBy(commenter, post, null), reply = commentBy(poster, post, root);
        call(commenter, post("/api/v1/users/" + viewer.id() + "/block"), 200);
        call(viewer, get(target(post, null) + "/reactions/users"), 200);
        call(viewer, get(target(post, root) + "/reactions/users"), 404);
        call(viewer, get(target(post, reply) + "/reactions/users"), 404);
    }

    @ParameterizedTest @ValueSource(booleans={false,true})
    void invalidQueryAndUnauthenticatedRequestsNeverReturnIdentities(boolean comment) throws Exception {
        var owner = account(true); long post = postBy(owner); Long child = comment ? commentBy(owner, post, null) : null;
        String url = target(post, child) + "/reactions/users";
        call(null, get(url), 403);
        for (String type : List.of("love", "DISLIKE", "LIKE' OR 1=1")) call(owner, get(url).param("type", type), 400);
        for (String size : List.of("0", "51", "-1", "2147483648")) call(owner, get(url).param("size", size), 400);
        call(owner, get(url).param("page", "-1"), 400); call(owner, get(url).param("page", "oops"), 400);
        var page = call(owner, get(url), 200);
        assertEquals(0, page.path("items").size()); assertEquals(0, page.path("totalPages").asInt());
        assertEquals(7, page.path("visibleSummary").path("counts").size());
    }

    @Test void readsPreserveLegacyRowsAndFreshProfilesTypesAndRemovedVotesAreReflected() throws Exception {
        var owner = account(true); var actor = account(true); long post = postBy(owner);
        call(actor, post(target(post, null) + "/like"), 200);
        String timestamp = jdbc.queryForObject("select created_at from post_likes where user_id=? and post_id=?", String.class, actor.id(), post);
        String url = target(post, null) + "/reactions/users";
        var before = call(owner, get(url), 200); assertEquals("LIKE", before.path("items").get(0).path("reactionType").asText());
        assertEquals(timestamp, jdbc.queryForObject("select created_at from post_likes where user_id=? and post_id=?", String.class, actor.id(), post));
        vote(actor, post, null, ReactionType.WOW);
        jdbc.update("update users set display_name=?,avatar_id=? where id=?", "Tên mới 👩🏽‍💻", "/uploads/reactor-avatar.png", actor.id());
        var current = call(owner, get(url), 200).path("items").get(0);
        assertEquals("Tên mới 👩🏽‍💻", current.path("displayName").asText()); assertEquals("/uploads/reactor-avatar.png", current.path("avatarUrl").asText());
        assertEquals("WOW", current.path("reactionType").asText());
        call(actor, delete(target(post, null) + "/reaction"), 200);
        assertEquals(0, call(owner, get(url), 200).path("totalElements").asInt());
    }
}
