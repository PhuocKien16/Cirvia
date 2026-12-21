package vn.cirvia.notifications;

import com.fasterxml.jackson.databind.*;
import java.time.Instant;
import java.util.*;
import java.util.concurrent.*;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.http.MediaType;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;
import vn.cirvia.auth.dto.*;
import static org.junit.jupiter.api.Assertions.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@SpringBootTest
@AutoConfigureMockMvc
@ActiveProfiles("test")
class FriendNotificationIntegrationTest {
    @Autowired MockMvc mvc;
    @Autowired ObjectMapper json;
    @Autowired JdbcTemplate jdbc;
    private record Account(long id, String email, String token) {}
    private Account account(String name) throws Exception {
        String email = "notification-" + UUID.randomUUID() + "@cirvia.test";
        vn.cirvia.auth.RegistrationTestSupport.verified(mvc, json, new RegisterRequest(email, "NotifyTest@2026!", name));
        return login(email);
    }
    private Account login(String email) throws Exception {
        var session = call(null, post("/api/v1/auth/login").contentType(MediaType.APPLICATION_JSON)
                .content(json.writeValueAsBytes(new LoginRequest(email, "NotifyTest@2026!"))), 200);
        return new Account(session.path("user").path("id").asLong(), email, session.path("token").asText());
    }
    private JsonNode call(Account viewer, MockHttpServletRequestBuilder request, int expected) throws Exception {
        if (viewer != null) request.header("Authorization", "Bearer " + viewer.token());
        byte[] bytes = mvc.perform(request).andExpect(status().is(expected)).andReturn().getResponse().getContentAsByteArray();
        return bytes.length == 0 ? json.nullNode() : json.readTree(bytes);
    }
    private JsonNode send(Account a, Account b, int expected) throws Exception {
        return call(a, post("/api/v1/friends/requests").contentType(MediaType.APPLICATION_JSON)
                .content("{\"receiverId\":" + b.id() + "}"), expected);
    }
    private JsonNode inbox(Account viewer) throws Exception {
        return call(viewer, get("/api/v1/friends/notifications"), 200);
    }
    private long unread(Account viewer) throws Exception {
        return call(viewer, get("/api/v1/friends/notifications/unread-count"), 200).path("unreadCount").asLong();
    }
    private MockHttpServletRequestBuilder action(JsonNode request, String action) {
        return post("/api/v1/friends/requests/" + request.path("requestId").asLong() + "/" + action)
                .contentType(MediaType.APPLICATION_JSON).content("{\"version\":" + request.path("version").asLong() + "}");
    }

    @Test
    void actualJwtFlowPersistsNotificationsAndSynchronizesBothFriendsLists() throws Exception {
        Account a = account("Notification A"), b = account("Notification B"), c = account("Notification C");
        var request = send(a, b, 201);
        long id = request.path("requestId").asLong(), version = request.path("version").asLong();
        var persisted = jdbc.queryForMap("select requester_id,addressee_id,status,created_at,updated_at from friendships where id=?", id);
        assertEquals(a.id(), ((Number) persisted.get("requester_id")).longValue());
        assertEquals(b.id(), ((Number) persisted.get("addressee_id")).longValue());
        assertEquals("PENDING", persisted.get("status"));
        assertNotNull(persisted.get("created_at")); assertNotNull(persisted.get("updated_at"));
        assertEquals(id, call(b, get("/api/v1/friends/requests/incoming"), 200).path("content").get(0).path("id").asLong());
        assertEquals(id, call(a, get("/api/v1/friends/requests/outgoing"), 200).path("content").get(0).path("id").asLong());
        var notification = inbox(b).path("content").get(0);
        long notificationId = notification.path("id").asLong();
        assertEquals(id, notification.path("requestId").asLong());
        assertEquals(version, notification.path("requestVersion").asLong());
        assertEquals(a.id(), notification.path("actor").path("id").asLong());
        assertFalse(notification.path("actor").has("email"));
        assertFalse(notification.path("actor").has("role"));
        assertEquals("FRIEND_REQUEST", notification.path("type").asText());
        assertTrue(notification.path("actionable").asBoolean());
        assertTrue(notification.path("readAt").isNull());
        assertFalse(Instant.parse(notification.path("createdAt").asText()).isAfter(Instant.now()));
        assertEquals(1, unread(b)); assertEquals(0, unread(a)); assertEquals(0, unread(c));
        send(a, b, 409); send(b, a, 409);
        assertEquals(1, inbox(b).path("totalElements").asInt());
        call(c, get("/api/v1/friends/requests/" + id), 404);
        call(a, get("/api/v1/friends/requests/" + id), 404);
        call(c, post("/api/v1/friends/notifications/" + notificationId + "/read"), 404);
        call(a, post("/api/v1/friends/notifications/" + notificationId + "/read"), 404);
        assertTrue(inbox(c).path("content").isEmpty());
        // A forged recipient filter never changes the JWT-scoped inbox.
        assertTrue(call(c, get("/api/v1/friends/notifications").param("recipientId", "" + b.id()), 200).path("content").isEmpty());
        call(b, post("/api/v1/friends/notifications/" + notificationId + "/read"), 204);
        var readAt = inbox(b).path("content").get(0).path("readAt");
        call(b, post("/api/v1/friends/notifications/" + notificationId + "/read"), 204);
        assertEquals(readAt, inbox(b).path("content").get(0).path("readAt"));
        assertEquals(0, unread(b));
        assertEquals(id, call(b, get("/api/v1/friends/requests/" + id), 200).path("id").asLong());
        call(a, action(request, "accept"), 403); call(c, action(request, "accept"), 404);
        call(b, action(request, "accept"), 200); call(b, action(request, "accept"), 409);
        assertFalse(inbox(b).path("content").get(0).path("actionable").asBoolean());
        call(b, get("/api/v1/friends/requests/" + id), 409);
        assertTrue(call(b, get("/api/v1/friends/requests/incoming"), 200).path("content").isEmpty());
        assertTrue(call(a, get("/api/v1/friends/requests/outgoing"), 200).path("content").isEmpty());
        for (var pair : List.of(Map.entry(a, b), Map.entry(b, a))) {
            assertEquals("FRIENDS", call(pair.getKey(), get("/api/v1/friends/relationship/" + pair.getValue().id()), 200).path("state").asText());
            var friends = call(pair.getKey(), get("/api/v1/friends"), 200);
            assertEquals(1, friends.path("totalFriends").asInt());
            assertEquals(pair.getValue().id(), friends.path("content").get(0).path("userId").asLong());
        }
        assertEquals("FRIEND_ACCEPTED", inbox(a).path("content").get(0).path("type").asText());
        assertEquals(1, unread(a));
        // New login sessions retrieve the same persisted state; no client cache is involved.
        assertEquals(inbox(b), inbox(login(b.email())));
        assertEquals(1, call(login(a.email()), get("/api/v1/friends"), 200).path("totalFriends").asInt());
        assertEquals(2L, jdbc.queryForObject("select count(*) from friend_notifications where friendship_id=?", Long.class, id));
    }

    @Test
    void rejectCancelResendAndOldNotificationCannotActOnNewRequestGeneration() throws Exception {
        Account a = account("Retry notification A"), c = account("Retry notification C");
        var first = send(a, c, 201);
        long id = first.path("requestId").asLong();
        call(c, action(first, "reject"), 200);
        assertEquals(0, unread(c));
        assertFalse(inbox(c).path("content").get(0).path("actionable").asBoolean());
        assertTrue(call(a, get("/api/v1/friends/requests/outgoing"), 200).path("content").isEmpty());
        var second = send(a, c, 201);
        assertEquals(id, second.path("requestId").asLong());
        assertEquals(2, inbox(c).path("totalElements").asInt());
        var notifications = inbox(c).path("content");
        assertTrue(notifications.get(0).path("actionable").asBoolean());
        assertFalse(notifications.get(1).path("actionable").asBoolean());
        call(c, action(first, "accept"), 409);
        call(a, delete("/api/v1/friends/requests/" + id).param("version", second.path("version").asText()), 200);
        assertEquals(0, unread(c));
        assertFalse(inbox(c).path("content").get(0).path("actionable").asBoolean());
        assertEquals(0, inbox(a).path("totalElements").asInt());
    }

    @Test
    void simultaneousRetriesCreateOneNotificationAndUniqueEventIsEnforced() throws Exception {
        Account a = account("Concurrent notification A"), b = account("Concurrent notification B");
        var pool = Executors.newFixedThreadPool(4);
        var ready = new CountDownLatch(4);
        var start = new CountDownLatch(1);
        try {
            List<Future<Integer>> attempts = new ArrayList<>();
            for (int i = 0; i < 4; i++) attempts.add(pool.submit(() -> {
                ready.countDown(); start.await();
                return mvc.perform(post("/api/v1/friends/requests")
                        .header("Authorization", "Bearer " + a.token()).contentType(MediaType.APPLICATION_JSON)
                        .content("{\"receiverId\":" + b.id() + "}"))
                        .andReturn().getResponse().getStatus();
            }));
            assertTrue(ready.await(10, TimeUnit.SECONDS)); start.countDown();
            List<Integer> statuses = new ArrayList<>();
            for (var attempt : attempts) statuses.add(attempt.get(30, TimeUnit.SECONDS));
            Collections.sort(statuses);
            assertEquals(List.of(201, 409, 409, 409), statuses);
        } finally { start.countDown(); pool.shutdownNow(); }
        var notification = inbox(b).path("content").get(0);
        assertEquals(1, inbox(b).path("totalElements").asInt());
        assertEquals(1, unread(b));
        assertThrows(org.springframework.dao.DataAccessException.class, () -> jdbc.update("""
                insert into friend_notifications(recipient_id,actor_id,friendship_id,request_version,type,created_at)
                select recipient_id,actor_id,friendship_id,request_version,type,created_at
                from friend_notifications where id=?
                """, notification.path("id").asLong()));
        assertEquals(1, inbox(b).path("totalElements").asInt());
    }

    @Test
    void openingInboxDoesNotReadAllAndOnlyChosenReadPersistsAcrossSessions() throws Exception {
        Account a = account("Center A"), b = account("Center B"), c = account("Center C");
        var first = send(a, b, 201);
        send(c, b, 201);
        var before = inbox(b);
        assertEquals(2, before.path("totalElements").asInt());
        assertEquals(2, unread(b));
        assertEquals(before, inbox(b));
        assertEquals(2, unread(b));
        var notices = before.path("content");
        long chosen = notices.get(0).path("id").asLong();
        long other = notices.get(1).path("id").asLong();
        call(c, post("/api/v1/friends/notifications/" + chosen + "/read").param("recipientId", "" + b.id()), 404);
        assertTrue(call(c, get("/api/v1/friends/notifications").param("recipientId", "" + b.id()), 200).path("content").isEmpty());
        call(b, post("/api/v1/friends/notifications/" + chosen + "/read"), 204);
        var timestamp = jdbc.queryForObject("select read_at from friend_notifications where id=?", java.sql.Timestamp.class, chosen);
        assertNotNull(timestamp);
        assertNull(jdbc.queryForObject("select read_at from friend_notifications where id=?", java.sql.Timestamp.class, other));
        assertEquals(1, unread(b));
        call(b, post("/api/v1/friends/notifications/" + chosen + "/read"), 204);
        assertEquals(timestamp, jdbc.queryForObject("select read_at from friend_notifications where id=?", java.sql.Timestamp.class, chosen));
        assertEquals(1, unread(login(b.email())));
        assertEquals(inbox(b), inbox(login(b.email())));
        send(a, b, 409);
        assertEquals(2, inbox(b).path("totalElements").asInt());
        assertEquals(1L, jdbc.queryForObject("select count(*) from friend_notifications where friendship_id=?", Long.class, first.path("requestId").asLong()));
    }

    @Test
    void inboxUsesCurrentSenderIdentityAndBlockingInvalidatesTheExistingReference() throws Exception {
        Account a = account("Original sender"), b = account("Center recipient"), c = account("Unrelated C");
        var request = send(a, b, 201);
        var original = inbox(b).path("content").get(0);
        call(a, patch("/api/v1/users/me").contentType(MediaType.APPLICATION_JSON)
                .content("{\"displayName\":\"Renamed sender\"}"), 200);
        var updated = inbox(b).path("content").get(0);
        assertEquals(original.path("id"), updated.path("id"));
        assertEquals("Renamed sender", updated.path("actor").path("displayName").asText());
        assertFalse(updated.path("actor").has("email"));
        assertTrue(inbox(c).path("content").isEmpty());
        call(a, post("/api/v1/users/" + b.id() + "/block"), 200);
        var history = inbox(b).path("content").get(0);
        assertEquals(updated.path("id"), history.path("id"));
        assertFalse(history.path("actionable").asBoolean());
        assertFalse(history.path("readAt").isNull());
        assertFalse(history.path("actor").has("email"));
        assertEquals(0, unread(b));
        call(b, get("/api/v1/friends/requests/" + request.path("requestId").asLong()), 404);
        call(b, action(request, "accept"), 409);
        call(b, post("/api/v1/friends/notifications/" + updated.path("id").asLong() + "/read"), 204);
        assertNotNull(jdbc.queryForObject("select read_at from friend_notifications where id=?", java.sql.Timestamp.class, updated.path("id").asLong()));
    }

    @Test
    void authenticationPaginationAndActorRestrictionsAreEnforced() throws Exception {
        Account a = account("Page notification A"), b = account("Page notification B"), c = account("Page notification C");
        send(a, b, 201); send(c, b, 201);
        var first = call(b, get("/api/v1/friends/notifications").param("size", "1"), 200);
        var second = call(b, get("/api/v1/friends/notifications").param("size", "1").param("page", "1"), 200);
        assertEquals(2, first.path("totalElements").asInt());
        assertNotEquals(first.path("content").get(0).path("id"), second.path("content").get(0).path("id"));
        for (var endpoint : List.of(get("/api/v1/friends/notifications"), get("/api/v1/friends/notifications/unread-count"),
                post("/api/v1/friends/notifications/1/read"), get("/api/v1/friends/requests/1"))) call(null, endpoint, 401);
        for (var parameter : List.of(Map.entry("page", "-1"), Map.entry("page", "10001"), Map.entry("size", "0"), Map.entry("size", "51"), Map.entry("size", "bad"))) {
            call(b, get("/api/v1/friends/notifications").param(parameter.getKey(), parameter.getValue()), 400);
        }
        call(b, post("/api/v1/friends/notifications/no-id/read"), 400);
        jdbc.update("update users set status='SUSPENDED' where id=?", a.id());
        assertEquals(1, unread(b)); assertEquals(1, inbox(b).path("totalElements").asInt());
        call(a, get("/api/v1/friends/notifications"), 401);
    }
}
