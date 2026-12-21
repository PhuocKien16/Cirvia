package vn.cirvia.blocking;

import com.fasterxml.jackson.databind.*;
import java.util.*;
import java.util.concurrent.*;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.mock.mockito.SpyBean;
import org.springframework.http.MediaType;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;
import vn.cirvia.auth.dto.*;
import vn.cirvia.friends.entity.Friendship;
import vn.cirvia.notifications.service.FriendNotificationService;
import vn.cirvia.users.service.UserLockService;
import static org.junit.jupiter.api.Assertions.*;
import static org.junit.jupiter.api.Assumptions.assumeTrue;
import static org.mockito.ArgumentMatchers.*;
import static org.mockito.Mockito.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@SpringBootTest
@AutoConfigureMockMvc
@ActiveProfiles("test")
class UserBlockingIntegrationTest {
    @Autowired MockMvc mvc;
    @Autowired ObjectMapper json;
    @Autowired JdbcTemplate jdbc;
    @SpyBean FriendNotificationService notifications;
    @SpyBean UserLockService locks;
    private record Account(long id, String email, String token) {}
    private Account account(String name) throws Exception {
        String email = "block-" + UUID.randomUUID() + "@cirvia.test";
        vn.cirvia.auth.RegistrationTestSupport.verified(mvc, json,
                new RegisterRequest(email, "BlockingTest@2026!", name));
        return login(email);
    }
    private Account login(String email) throws Exception {
        var result = call(null, post("/api/v1/auth/login").contentType(MediaType.APPLICATION_JSON)
                .content(json.writeValueAsBytes(new LoginRequest(email, "BlockingTest@2026!"))), 200);
        return new Account(result.path("user").path("id").asLong(), email, result.path("token").asText());
    }
    private JsonNode call(Account viewer, MockHttpServletRequestBuilder request, int expected) throws Exception {
        if (viewer != null) request.header("Authorization", "Bearer " + viewer.token());
        byte[] bytes = mvc.perform(request).andExpect(status().is(expected)).andReturn().getResponse().getContentAsByteArray();
        return bytes.length == 0 ? json.nullNode() : json.readTree(bytes);
    }
    private int perform(Account viewer, MockHttpServletRequestBuilder request) throws Exception {
        return mvc.perform(request.header("Authorization", "Bearer " + viewer.token())).andReturn().getResponse().getStatus();
    }
    private MockHttpServletRequestBuilder block(Account target) { return post("/api/v1/users/" + target.id() + "/block"); }
    private MockHttpServletRequestBuilder unblock(Account target) { return delete("/api/v1/users/" + target.id() + "/block"); }
    private JsonNode list(Account viewer) throws Exception { return call(viewer, get("/api/v1/users/me/blocked"), 200); }
    private JsonNode relationship(Account viewer, Account target) throws Exception {
        return call(viewer, get("/api/v1/friends/relationship/" + target.id()), 200);
    }
    private MockHttpServletRequestBuilder sendTo(Account target) {
        return post("/api/v1/friends/requests").contentType(MediaType.APPLICATION_JSON).content("{\"receiverId\":" + target.id() + "}");
    }
    private MockHttpServletRequestBuilder accept(JsonNode request) {
        return post("/api/v1/friends/requests/" + request.path("requestId").asLong() + "/accept")
                .contentType(MediaType.APPLICATION_JSON).content("{\"version\":" + request.path("version").asLong() + "}");
    }
    private JsonNode inbox(Account viewer) throws Exception { return call(viewer, get("/api/v1/friends/notifications"), 200); }
    private long postAs(Account author) throws Exception {
        return call(author, post("/api/v1/posts").contentType(MediaType.APPLICATION_JSON).content("{\"text\":\"Block preservation test\"}"), 201).path("id").asLong();
    }
    private MockHttpServletRequestBuilder comment(long postId, Long parentId) {
        return post("/api/v1/posts/" + postId + "/comments").contentType(MediaType.APPLICATION_JSON)
                .content("{\"text\":\"Block interaction test\"" + (parentId == null ? "" : ",\"parentCommentId\":" + parentId) + "}");
    }
    private List<Map<String, Object>> rows(String table) { return jdbc.queryForList("select * from " + table + " order by 1"); }

    @Test
    void acceptedFriendshipSearchProfileAndUnblockRespectBothDirections() throws Exception {
        String key = "Block" + UUID.randomUUID().toString().substring(0, 8);
        Account a = account(key + " A"), b = account(key + " B"), c = account(key + " C");
        var request = call(a, sendTo(b), 201); call(b, accept(request), 200);
        long id = request.path("requestId").asLong();
        var before = jdbc.queryForMap("select * from friendships where id=?", id);
        var blocked = call(a, block(b), 200);
        assertEquals("UNAVAILABLE", blocked.path("state").asText()); assertTrue(blocked.path("blockedByMe").asBoolean());
        assertEquals("UNAVAILABLE", relationship(b, a).path("state").asText());
        assertFalse(relationship(b, a).path("blockedByMe").asBoolean());
        var removed = jdbc.queryForMap("select * from friendships where id=?", id);
        assertEquals("REMOVED", removed.get("status"));
        assertEquals(before.get("created_at"), removed.get("created_at"));
        assertEquals(before.get("responded_at"), removed.get("responded_at"));
        for (var pair : List.of(Map.entry(a, b), Map.entry(b, a))) {
            assertEquals(0, call(pair.getKey(), get("/api/v1/friends"), 200).path("totalFriends").asInt());
            call(pair.getKey(), sendTo(pair.getValue()), 403);
            call(pair.getKey(), get("/api/v1/users/" + pair.getValue().id()), 404);
            call(pair.getKey(), get("/api/v1/users/" + pair.getValue().id() + "/posts"), 404);
            var search = call(pair.getKey(), get("/api/v1/users/search").param("q", key), 200).path("content");
            assertEquals(1, search.size()); assertEquals(c.id(), search.get(0).path("id").asLong());
        }
        assertEquals(2, call(c, get("/api/v1/users/search").param("q", key), 200).path("totalElements").asInt());
        call(c, get("/api/v1/users/" + b.id()), 200);
        var entry = list(a).path("content").get(0);
        Set<String> fields = new HashSet<>(); entry.fieldNames().forEachRemaining(fields::add);
        assertEquals(Set.of("userId", "displayName", "avatarId", "blockedAt"), fields);
        assertEquals(b.id(), entry.path("userId").asLong()); assertTrue(list(b).path("content").isEmpty());
        assertEquals(list(a), list(login(a.email())));
        call(a, unblock(b), 204);
        assertEquals("NOT_FRIENDS", relationship(a, b).path("state").asText());
        assertEquals(0, call(a, get("/api/v1/friends"), 200).path("totalFriends").asInt());
        var next = call(a, sendTo(b), 201);
        assertEquals(id, next.path("requestId").asLong()); assertTrue(next.path("version").asLong() > request.path("version").asLong());
        call(b, accept(request), 409); call(b, accept(next), 200);
    }

    @Test
    void pendingEitherDirectionIsCanceledAndNotificationCannotActAfterBlock() throws Exception {
        for (boolean reverse : List.of(false, true)) {
            Account a = account("Pending A"), b = account("Pending B");
            Account sender = reverse ? b : a, receiver = reverse ? a : b;
            var request = call(sender, sendTo(receiver), 201);
            assertTrue(inbox(receiver).path("content").get(0).path("actionable").asBoolean());
            call(a, block(b), 200);
            assertEquals("CANCELED", jdbc.queryForObject("select status from friendships where id=?", String.class, request.path("requestId").asLong()));
            assertFalse(inbox(receiver).path("content").get(0).path("actionable").asBoolean());
            assertFalse(inbox(receiver).path("content").get(0).path("readAt").isNull());
            assertEquals(0, call(receiver, get("/api/v1/friends/notifications/unread-count"), 200).path("unreadCount").asInt());
            call(receiver, accept(request), 409);
            call(receiver, get("/api/v1/friends/requests/" + request.path("requestId").asLong()), 404);
            assertTrue(call(receiver, get("/api/v1/friends/requests/incoming"), 200).path("content").isEmpty());
            assertTrue(call(sender, get("/api/v1/friends/requests/outgoing"), 200).path("content").isEmpty());
            call(a, unblock(b), 204); assertEquals("NOT_FRIENDS", relationship(a, b).path("state").asText());
        }
    }

    @Test
    void directionalOwnershipPaginationDuplicateAndUnblockPolicies() throws Exception {
        Account a = account("Direction A"), b = account("Direction B"), c = account("Direction C");
        call(a, block(b), 200); var first = list(a).path("content").get(0).path("blockedAt");
        call(a, block(b), 200); assertEquals(first, list(a).path("content").get(0).path("blockedAt"));
        call(b, block(a), 200); call(a, block(c), 200);
        assertEquals(2, list(a).path("totalElements").asInt());
        var p1 = call(a, get("/api/v1/users/me/blocked").param("size", "1"), 200);
        var p2 = call(a, get("/api/v1/users/me/blocked").param("size", "1").param("page", "1"), 200);
        assertEquals(2, p1.path("totalPages").asInt());
        assertNotEquals(p1.path("content").get(0).path("userId"), p2.path("content").get(0).path("userId"));
        call(c, unblock(b).param("blockerId", "" + a.id()).contentType(MediaType.APPLICATION_JSON).content("{\"blockerId\":" + a.id() + "}"), 204);
        assertEquals(2, list(a).path("totalElements").asInt());
        call(a, unblock(b), 204); call(a, unblock(b), 204);
        assertEquals("UNAVAILABLE", relationship(a, b).path("state").asText());
        assertFalse(relationship(a, b).path("blockedByMe").asBoolean()); assertTrue(relationship(b, a).path("blockedByMe").asBoolean());
        call(a, sendTo(b), 403); call(b, sendTo(a), 403);
        call(b, unblock(a), 204); assertEquals("NOT_FRIENDS", relationship(a, b).path("state").asText());
        jdbc.update("update users set status='SUSPENDED' where id=?", c.id());
        call(a, unblock(c), 204); assertTrue(list(a).path("content").isEmpty());
    }

    @Test
    void communityContentAndReportsSurviveWhileNewDirectInteractionsAreDenied() throws Exception {
        Account a = account("Content A"), b = account("Content B"), c = account("Content C");
        long aPost = postAs(a), bPost = postAs(b), cPost = postAs(c);
        long rootB = call(b, comment(cPost, null), 201).path("id").asLong();
        long replyC = call(c, comment(cPost, rootB), 201).path("id").asLong();
        long ownComment = call(a, comment(bPost, null), 201).path("id").asLong();
        call(a, post("/api/v1/posts/" + bPost + "/like"), 200);
        call(a, post("/api/v1/reports").contentType(MediaType.APPLICATION_JSON)
                .content("{\"targetType\":\"POST\",\"targetId\":" + bPost + ",\"reason\":\"HARASSMENT\"}"), 201);
        var posts = rows("posts"); var comments = rows("comments"); var likes = rows("post_likes"); var reports = rows("reports");
        call(a, block(b), 200);
        assertEquals(posts, rows("posts")); assertEquals(comments, rows("comments"));
        assertEquals(likes, rows("post_likes")); assertEquals(reports, rows("reports"));
        assertEquals("ACTIVE", jdbc.queryForObject("select status from users where id=?", String.class, b.id()));
        // Task 14 user-approved policy: blocked pairs cannot view each other's posts.
        call(a, get("/api/v1/posts/" + bPost), 404);
        assertEquals(2, call(a, get("/api/v1/posts/" + cPost + "/comments"), 200).size());
        var feed = call(a, get("/api/v1/posts").param("size", "100"), 200).path("content");
        boolean visible = false; for (var p : feed) if (p.path("id").asLong() == bPost) visible = true;
        assertFalse(visible, "Task 14: blocked posts must be filtered before feed pagination");
        call(a, post("/api/v1/posts/" + bPost + "/like"), 403); call(b, post("/api/v1/posts/" + aPost + "/like"), 403);
        call(a, comment(bPost, null), 403); call(b, comment(aPost, null), 403);
        call(a, comment(cPost, rootB), 403); call(a, comment(cPost, replyC), 403);
        call(a, comment(cPost, null), 201); call(c, comment(aPost, null), 201);
        call(c, post("/api/v1/posts/" + bPost + "/like"), 200);
        call(a, delete("/api/v1/posts/" + bPost + "/like"), 200);
        call(a, delete("/api/v1/posts/" + bPost + "/comments/" + ownComment), 204);
        call(a, post("/api/v1/reports").contentType(MediaType.APPLICATION_JSON)
                .content("{\"targetType\":\"COMMENT\",\"targetId\":" + rootB + ",\"reason\":\"HARASSMENT\"}"), 201);
    }

    @Test
    void authenticationSelfInvalidTargetsAndPaginationAreHandledWithoutLegacyAuthChanges() throws Exception {
        Account a = account("Validation A"), b = account("Validation B");
        for (var endpoint : List.of(block(b), unblock(b), get("/api/v1/users/me/blocked"))) call(null, endpoint, 401);
        call(null, get("/api/v1/users/search").param("q", "test"), 403);
        call(a, block(a), 400); call(a, unblock(a), 400);
        call(a, post("/api/v1/users/0/block"), 400); call(a, post("/api/v1/users/-1/block"), 400);
        call(a, post("/api/v1/users/abc/block"), 400); call(a, post("/api/v1/users/9223372036854775807/block"), 404);
        for (var p : List.of(Map.entry("page", "-1"), Map.entry("page", "10001"), Map.entry("size", "0"), Map.entry("size", "51"), Map.entry("size", "bad"))) {
            call(a, get("/api/v1/users/me/blocked").param(p.getKey(), p.getValue()), 400);
        }
        jdbc.update("update users set status='SUSPENDED' where id=?", b.id());
        call(a, block(b), 404); call(b, block(a), 401);
    }

    private List<Integer> race(List<Callable<Integer>> actions) throws Exception {
        var pool = Executors.newFixedThreadPool(actions.size());
        var ready = new CountDownLatch(actions.size()); var start = new CountDownLatch(1);
        try {
            List<Future<Integer>> futures = new ArrayList<>();
            for (var action : actions) futures.add(pool.submit(() -> { ready.countDown(); start.await(); return action.call(); }));
            assertTrue(ready.await(10, TimeUnit.SECONDS)); start.countDown();
            List<Integer> result = new ArrayList<>(); for (var f : futures) result.add(f.get(30, TimeUnit.SECONDS));
            Collections.sort(result); return result;
        } finally { start.countDown(); pool.shutdownNow(); }
    }

    @Test
    void concurrentDuplicateBlockAndUnblockStayUniqueAndDirectional() throws Exception {
        Account a = account("Concurrent A"), b = account("Concurrent B");
        assertEquals(List.of(200, 200, 200, 200), race(List.of(() -> perform(a, block(b)), () -> perform(a, block(b)),
                () -> perform(a, block(b)), () -> perform(a, block(b)))));
        assertEquals(1, list(a).path("totalElements").asInt());
        assertEquals(List.of(200, 204), race(List.of(() -> perform(a, block(b)), () -> perform(a, unblock(b)))));
        assertTrue(list(a).path("totalElements").asInt() <= 1);
        call(b, block(a), 200); call(a, unblock(b), 204); assertEquals("UNAVAILABLE", relationship(a, b).path("state").asText());
    }

    @Test
    void blockRacingSendOrAcceptNeverLeavesPendingOrAcceptedRelationship() throws Exception {
        for (boolean pending : List.of(false, true)) {
            Account a = account("Race A"), b = account("Race B");
            var request = pending ? call(a, sendTo(b), 201) : json.nullNode();
            var result = race(List.of(() -> perform(b, block(a)), () -> perform(pending ? b : a, pending ? accept(request) : sendTo(b))));
            assertTrue(result.equals(List.of(200, 200)) || result.equals(List.of(200, 409))
                    || result.equals(List.of(200, 201)) || result.equals(List.of(200, 403)), result.toString());
            assertEquals(0L, jdbc.queryForObject("select count(*) from friendships where user_low_id=? and user_high_id=? and status in ('PENDING','ACCEPTED')",
                    Long.class, Math.min(a.id(), b.id()), Math.max(a.id(), b.id())));
            call(a, sendTo(b), 403); call(b, sendTo(a), 403);
            for (var n : inbox(b).path("content")) assertFalse(n.path("actionable").asBoolean());
        }
    }

    @Test
    void likeAndCommentSeeCommittedBlockDespiteEarlierPostSnapshot() throws Exception {
        UserLockService lockSpy = org.springframework.test.util.AopTestUtils.getUltimateTargetObject(locks);
        for (boolean commenting : List.of(false, true)) {
            Account a = account("Snapshot A"), b = account("Snapshot B"); long postId = postAs(b);
            var readPost = new CountDownLatch(1); var proceed = new CountDownLatch(1);
            doAnswer(invocation -> {
                if (Thread.currentThread().getName().equals("stale-block-write")) {
                    readPost.countDown(); assertTrue(proceed.await(20, TimeUnit.SECONDS));
                }
                return invocation.callRealMethod();
            }).when(lockSpy).lockActiveUsers(anyCollection());
            var worker = Executors.newSingleThreadExecutor(r -> new Thread(r, "stale-block-write"));
            try {
                var delayed = worker.submit(() -> perform(a, commenting ? comment(postId, null) : post("/api/v1/posts/" + postId + "/like")));
                assertTrue(readPost.await(20, TimeUnit.SECONDS));
                call(b, block(a), 200); // Commit between the social write's ordinary post SELECT and its User locks.
                proceed.countDown(); assertEquals(403, delayed.get(30, TimeUnit.SECONDS));
                assertEquals(0L, jdbc.queryForObject("select count(*) from post_likes where user_id=? and post_id=?", Long.class, a.id(), postId));
                assertEquals(0L, jdbc.queryForObject("select count(*) from comments where author_id=? and post_id=?", Long.class, a.id(), postId));
            } finally { proceed.countDown(); worker.shutdownNow(); reset(lockSpy); }
        }
    }

    @Test
    void notificationFailureRollsBackBlockFriendshipAndReadMarker() throws Exception {
        Account a = account("Rollback A"), b = account("Rollback B"); var request = call(a, sendTo(b), 201);
        var before = jdbc.queryForMap("select * from friendships where id=?", request.path("requestId").asLong());
        FriendNotificationService notificationSpy = org.springframework.test.util.AopTestUtils.getUltimateTargetObject(notifications);
        doThrow(new IllegalStateException("Injected notification failure for atomicity test"))
                .when(notificationSpy).resolved(any(Friendship.class), anyLong());
        try { call(b, block(a), 500); } finally { reset(notificationSpy); }
        assertTrue(list(b).path("content").isEmpty());
        assertEquals(before, jdbc.queryForMap("select * from friendships where id=?", request.path("requestId").asLong()));
        assertTrue(inbox(b).path("content").get(0).path("readAt").isNull());
        assertTrue(inbox(b).path("content").get(0).path("actionable").asBoolean());
        call(b, block(a), 200);
    }

    @Test
    void mysqlV8ForeignKeysUniqueAndNoSelfBlockConstraints() throws Exception {
        try (var c = jdbc.getDataSource().getConnection()) {
            assumeTrue(c.getMetaData().getDatabaseProductName().equals("MySQL"), "MySQL-specific V8 constraints");
        }
        Account a = account("Constraint A"), b = account("Constraint B"); call(a, block(b), 200);
        for (String sql : List.of(
                "insert into user_blocks(blocker_id,blocked_id) values(" + a.id() + "," + b.id() + ")",
                "insert into user_blocks(blocker_id,blocked_id) values(" + a.id() + "," + a.id() + ")",
                "insert into user_blocks(blocker_id,blocked_id) values(" + a.id() + ",9223372036854775807)")) {
            assertThrows(org.springframework.dao.DataAccessException.class, () -> jdbc.update(sql));
        }
        call(b, block(a), 200);
        assertEquals(2L, jdbc.queryForObject("select count(*) from user_blocks where blocker_id in (?,?)", Long.class, a.id(), b.id()));
    }
}
