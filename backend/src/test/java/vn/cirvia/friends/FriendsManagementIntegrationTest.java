package vn.cirvia.friends;

import com.fasterxml.jackson.databind.*;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.dao.DataAccessException;
import org.springframework.http.MediaType;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;
import vn.cirvia.auth.dto.*;
import vn.cirvia.friends.entity.FriendshipStatus;
import vn.cirvia.friends.repository.FriendshipRepository;
import vn.cirvia.users.entity.UserStatus;
import vn.cirvia.users.repository.UserRepository;
import java.sql.SQLException;
import java.util.*;
import java.util.concurrent.*;
import static org.junit.jupiter.api.Assertions.*;
import static org.junit.jupiter.api.Assumptions.assumeTrue;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@SpringBootTest
@AutoConfigureMockMvc
@ActiveProfiles("test")
class FriendsManagementIntegrationTest {
    @Autowired MockMvc mvc;
    @Autowired ObjectMapper json;
    @Autowired FriendshipRepository rows;
    @Autowired UserRepository users;
    @Autowired JdbcTemplate jdbc;
    private record Account(long id, String token) {}
    private Account account(String name) throws Exception {
        String email = "friends-list-" + UUID.randomUUID() + "@cirvia.test";
        vn.cirvia.auth.RegistrationTestSupport.verified(mvc, json, new RegisterRequest(email, "FriendList@2026!", name));
        var session = json.readTree(mvc.perform(post("/api/v1/auth/login").contentType(MediaType.APPLICATION_JSON)
                        .content(json.writeValueAsBytes(new LoginRequest(email, "FriendList@2026!"))))
                .andExpect(status().isOk()).andReturn().getResponse().getContentAsByteArray());
        return new Account(session.get("user").get("id").asLong(), session.get("token").asText());
    }
    private JsonNode call(Account viewer, MockHttpServletRequestBuilder request, int expected) throws Exception {
        if (viewer != null) request.header("Authorization", "Bearer " + viewer.token());
        byte[] body = mvc.perform(request).andExpect(status().is(expected)).andReturn().getResponse().getContentAsByteArray();
        return body.length == 0 ? json.nullNode() : json.readTree(body);
    }
    private JsonNode send(Account from, Account to, int expected) throws Exception {
        return call(from, post("/api/v1/friends/requests").contentType(MediaType.APPLICATION_JSON)
                .content("{\"receiverId\":" + to.id() + "}"), expected);
    }
    private long befriend(Account from, Account to) throws Exception {
        var request = send(from, to, 201);
        call(to, post("/api/v1/friends/requests/" + request.get("requestId").asLong() + "/accept")
                .contentType(MediaType.APPLICATION_JSON).content("{\"version\":" + request.get("version").asLong() + "}"), 200);
        return request.get("requestId").asLong();
    }
    private JsonNode list(Account viewer, String query, int page, int size) throws Exception {
        return call(viewer, get("/api/v1/friends").param("q", query).param("page", "" + page).param("size", "" + size), 200);
    }
    private JsonNode relationship(Account from, Account to) throws Exception {
        return call(from, get("/api/v1/friends/relationship/" + to.id()), 200);
    }
    private MockHttpServletRequestBuilder unfriend(Account target, long version) {
        return delete("/api/v1/friends/" + target.id()).param("version", "" + version);
    }

    @Test
    void acceptedFriendsBothDirectionsSearchCountsAndPublicProjection() throws Exception {
        String key = "K" + UUID.randomUUID().toString().substring(0, 7);
        Account a = account("List A"), b = account("Nguyễn " + key + " %_!"), c = account("Nguyễn " + key + " C");
        befriend(a, b);
        send(a, c, 201);
        var all = list(a, "", 0, 20);
        assertEquals(1, all.get("totalFriends").asInt());
        assertEquals(1, all.get("totalElements").asInt());
        var friend = all.get("content").get(0);
        assertEquals(b.id(), friend.get("userId").asLong());
        Set<String> keys = new HashSet<>(); friend.fieldNames().forEachRemaining(keys::add);
        assertEquals(Set.of("userId", "displayName", "bio", "avatarId", "friendsSince", "version"), keys);
        assertFalse(friend.get("friendsSince").asText().isEmpty());
        assertEquals(1, friend.get("version").asInt());
        assertEquals(a.id(), list(b, "", 0, 20).get("content").get(0).get("userId").asLong());
        for (String q : List.of(key.toLowerCase(Locale.ROOT), "  " + key.toUpperCase(Locale.ROOT) + "  ", "%_!")) {
            assertEquals(b.id(), list(a, q, 0, 20).get("content").get(0).get("userId").asLong());
        }
        assertEquals(1, list(a, "missing-" + key, 0, 20).get("totalFriends").asInt());
        assertEquals(0, list(a, "missing-" + key, 0, 20).get("totalElements").asInt());
        assertTrue(list(c, key, 0, 20).get("content").isEmpty());
        var profile = call(a, get("/api/v1/users/" + b.id()), 200);
        assertEquals(b.id(), profile.get("id").asLong()); assertFalse(profile.has("email"));
    }

    @Test
    void unfriendRetainsCanonicalRowAndFutureInvitationsRejectStaleRemovalVersion() throws Exception {
        Account a = account("Unfriend A"), b = account("Unfriend B");
        long id = befriend(a, b);
        var original = rows.findById(id).orElseThrow();
        long acceptedVersion = original.getVersion();
        assertEquals(acceptedVersion, relationship(a, b).get("version").asLong());
        assertEquals("NOT_FRIENDS", call(b, unfriend(a, acceptedVersion), 200).get("state").asText());
        var removed = rows.findById(id).orElseThrow();
        assertEquals(FriendshipStatus.REMOVED, removed.getStatus());
        assertEquals(original.getCreatedAt(), removed.getCreatedAt());
        assertEquals(original.getRespondedAt(), removed.getRespondedAt());
        assertEquals(acceptedVersion + 1, removed.getVersion());
        assertEquals(0, list(a, "", 0, 20).get("totalFriends").asInt());
        assertEquals(0, list(b, "", 0, 20).get("totalFriends").asInt());
        assertEquals("NOT_FRIENDS", relationship(a, b).get("state").asText());
        assertEquals("NOT_FRIENDS", relationship(b, a).get("state").asText());
        call(a, unfriend(b, acceptedVersion), 409);
        long reusedId = befriend(b, a);
        assertEquals(id, reusedId);
        call(a, unfriend(b, acceptedVersion), 409);
        assertEquals("FRIENDS", relationship(a, b).get("state").asText());
        assertEquals(1L, jdbc.queryForObject("select count(*) from friendships where user_low_id=? and user_high_id=?",
                Long.class, Math.min(a.id(), b.id()), Math.max(a.id(), b.id())));
    }

    @Test
    void databasePaginationGlobalCountAndOrderingIncludeBothParticipantRoles() throws Exception {
        Account a = account("Page friend A"), b = account("Page friend B"), c = account("Page friend C");
        befriend(a, b); befriend(c, a);
        var first = list(a, "", 0, 1); var second = list(a, "", 1, 1);
        assertEquals(2, first.get("totalFriends").asInt()); assertEquals(2, first.get("totalPages").asInt());
        assertEquals(2, first.get("totalElements").asInt());
        assertNotEquals(first.get("content").get(0).get("userId"), second.get("content").get(0).get("userId"));
        assertEquals(first, list(a, "", 0, 1)); assertTrue(list(a, "", 2, 1).get("content").isEmpty());
        var filtered = list(a, "friend B", 0, 1);
        assertEquals(1, filtered.get("totalElements").asInt()); assertEquals(2, filtered.get("totalFriends").asInt());
    }

    @Test
    void ownershipAnonymousInvalidInputAndSuspendedPolicyAreEnforced() throws Exception {
        Account a = account("Secure list A"), b = account("Secure list B"), c = account("Secure list C");
        befriend(a, b);
        long version = relationship(a, b).get("version").asLong();
        call(c, unfriend(b, version).param("actingUserId", "" + a.id()), 404);
        assertEquals("FRIENDS", relationship(a, b).get("state").asText());
        call(a, unfriend(a, version), 400);
        call(a, delete("/api/v1/friends/0").param("version", "1"), 400);
        call(a, delete("/api/v1/friends/abc").param("version", "1"), 400);
        call(a, delete("/api/v1/friends/" + b.id()), 400);
        call(a, unfriend(b, -1), 400);
        for (String q : List.of("x", "x".repeat(51))) call(a, get("/api/v1/friends").param("q", q), 400);
        for (String[] invalid : List.of(new String[]{"page", "-1"}, new String[]{"page", "10001"},
                new String[]{"size", "0"}, new String[]{"size", "51"}, new String[]{"page", "bad"})) {
            call(a, get("/api/v1/friends").param(invalid[0], invalid[1]), 400);
        }
        assertEquals("UNAUTHORIZED", call(null, get("/api/v1/friends"), 401).path("code").asText());
        call(null, unfriend(b, version), 401);
        var hidden = users.findById(b.id()).orElseThrow(); hidden.setStatus(UserStatus.SUSPENDED); users.saveAndFlush(hidden);
        assertEquals(0, list(a, "", 0, 20).get("totalFriends").asInt());
        call(a, unfriend(b, version), 404); call(b, get("/api/v1/friends"), 401);
    }

    private List<Integer> race(List<Callable<Integer>> actions) throws Exception {
        var pool = Executors.newFixedThreadPool(actions.size());
        var ready = new CountDownLatch(actions.size()); var start = new CountDownLatch(1);
        try {
            List<Future<Integer>> futures = new ArrayList<>();
            for (var action : actions) futures.add(pool.submit(() -> { ready.countDown(); start.await(); return action.call(); }));
            assertTrue(ready.await(10, TimeUnit.SECONDS)); start.countDown();
            List<Integer> statuses = new ArrayList<>();
            for (var future : futures) statuses.add(future.get(30, TimeUnit.SECONDS));
            Collections.sort(statuses); return statuses;
        } finally { start.countDown(); pool.shutdownNow(); }
    }
    private int perform(Account actor, MockHttpServletRequestBuilder request) throws Exception {
        return mvc.perform(request.header("Authorization", "Bearer " + actor.token())).andReturn().getResponse().getStatus();
    }
    @Test
    void simultaneousUnfriendAndResendCannotDeleteOrCorruptANewerGeneration() throws Exception {
        Account a = account("Race friend A"), b = account("Race friend B"), c = account("Race friend C");
        long id = befriend(a, b), version = relationship(a, b).get("version").asLong();
        assertEquals(List.of(200, 409), race(List.of(() -> perform(a, unfriend(b, version)), () -> perform(b, unfriend(a, version)))));
        assertEquals(FriendshipStatus.REMOVED, rows.findById(id).orElseThrow().getStatus());
        long idAC = befriend(a, c), vAC = relationship(a, c).get("version").asLong();
        List<Integer> result = race(List.of(() -> perform(a, unfriend(c, vAC)), () -> perform(c,
                post("/api/v1/friends/requests").contentType(MediaType.APPLICATION_JSON).content("{\"receiverId\":" + a.id() + "}"))));
        assertTrue(result.equals(List.of(200, 409)) || result.equals(List.of(200, 201)));
        var row = rows.findById(idAC).orElseThrow();
        assertTrue(Set.of(FriendshipStatus.REMOVED, FriendshipStatus.PENDING).contains(row.getStatus()));
        assertEquals(0, list(a, "", 0, 20).get("totalFriends").asInt());
        assertEquals(1L, jdbc.queryForObject("select count(*) from friendships where user_low_id=? and user_high_id=?",
                Long.class, Math.min(a.id(), c.id()), Math.max(a.id(), c.id())));
    }

    @Test
    void mysqlV6AcceptsRemovedAndPreservesOtherConstraints() throws Exception {
        int checkViolation;
        try (var connection = jdbc.getDataSource().getConnection()) {
            var metadata = connection.getMetaData();
            boolean mariaDb = metadata.getDatabaseProductVersion().contains("MariaDB");
            assumeTrue(metadata.getDatabaseProductName().equals("MySQL") || mariaDb);
            checkViolation = mariaDb ? 4025 : 3819;
        }
        Account a = account("Migration friend A"), b = account("Migration friend B");
        long id = befriend(a, b);
        call(a, unfriend(b, relationship(a, b).get("version").asLong()), 200);
        assertEquals("REMOVED", jdbc.queryForObject("select status from friendships where id=?", String.class, id));
        var ex = assertThrows(DataAccessException.class, () -> jdbc.update("update friendships set responded_at=null where id=?", id));
        assertEquals(checkViolation, ((SQLException) ex.getMostSpecificCause()).getErrorCode());
        var invalid = assertThrows(DataAccessException.class, () -> jdbc.update("update friendships set status='UNKNOWN' where id=?", id));
        assertEquals(checkViolation, ((SQLException) invalid.getMostSpecificCause()).getErrorCode());
    }
}
