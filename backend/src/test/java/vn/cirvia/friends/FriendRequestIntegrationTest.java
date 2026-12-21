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
import vn.cirvia.friends.entity.*;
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
class FriendRequestIntegrationTest {
    @Autowired MockMvc mvc;
    @Autowired ObjectMapper json;
    @Autowired FriendshipRepository friendships;
    @Autowired UserRepository users;
    @Autowired JdbcTemplate jdbc;
    private record Account(long id, String token) {}

    private Account account(String name) throws Exception {
        String email = "friends-" + UUID.randomUUID() + "@cirvia.test";
        vn.cirvia.auth.RegistrationTestSupport.verified(mvc, json, new RegisterRequest(email, "FriendTest@2026!", name));
        JsonNode session = json.readTree(mvc.perform(post("/api/v1/auth/login").contentType(MediaType.APPLICATION_JSON)
                        .content(json.writeValueAsBytes(new LoginRequest(email, "FriendTest@2026!"))))
                .andExpect(status().isOk()).andReturn().getResponse().getContentAsByteArray());
        return new Account(session.get("user").get("id").asLong(), session.get("token").asText());
    }

    private JsonNode call(Account viewer, MockHttpServletRequestBuilder request, int expected) throws Exception {
        if (viewer != null) request.header("Authorization", "Bearer " + viewer.token());
        byte[] bytes = mvc.perform(request).andExpect(status().is(expected))
                .andReturn().getResponse().getContentAsByteArray();
        return bytes.length == 0 ? json.nullNode() : json.readTree(bytes);
    }

    private JsonNode send(Account from, Account to, int expected) throws Exception {
        return call(from, post("/api/v1/friends/requests").contentType(MediaType.APPLICATION_JSON)
                .content(json.writeValueAsBytes(Map.of("receiverId", to.id()))), expected);
    }
    private MockHttpServletRequestBuilder action(long id, long version, String action) {
        if (action.equals("cancel")) return delete("/api/v1/friends/requests/" + id).param("version", "" + version);
        return post("/api/v1/friends/requests/" + id + "/" + action)
                .contentType(MediaType.APPLICATION_JSON).content("{\"version\":" + version + "}");
    }
    private JsonNode relationship(Account viewer, Account target) throws Exception {
        return call(viewer, get("/api/v1/friends/relationship/" + target.id()), 200);
    }
    private void state(Account viewer, Account target, String expected) throws Exception {
        assertEquals(expected, relationship(viewer, target).get("state").asText());
    }
    private void publicFields(JsonNode user) {
        Set<String> keys = new HashSet<>();
        user.fieldNames().forEachRemaining(keys::add);
        assertEquals(Set.of("id", "displayName", "bio", "avatarId"), keys);
    }

    @Test
    void sendReceiveAcceptAndOwnershipWithThreeRegisteredAccounts() throws Exception {
        Account a = account("Friend A"), b = account("Friend B"), c = account("Friend C");
        state(a, b, "NOT_FRIENDS");
        // Extra account/status fields cannot impersonate a sender or create an accepted friendship.
        JsonNode request = call(a, post("/api/v1/friends/requests").contentType(MediaType.APPLICATION_JSON)
                .content("{\"receiverId\":" + b.id() + ",\"requesterId\":" + c.id() + ",\"status\":\"ACCEPTED\"}"), 201);
        long id = request.get("requestId").asLong(), version = request.get("version").asLong();
        assertEquals("REQUEST_SENT", request.get("state").asText());
        assertEquals(a.id(), friendships.findById(id).orElseThrow().getRequester().getId());
        state(b, a, "REQUEST_RECEIVED");
        JsonNode incoming = call(b, get("/api/v1/friends/requests/incoming"), 200);
        JsonNode outgoing = call(a, get("/api/v1/friends/requests/outgoing"), 200);
        assertEquals(id, incoming.get("content").get(0).get("id").asLong());
        assertEquals(id, outgoing.get("content").get(0).get("id").asLong());
        publicFields(incoming.get("content").get(0).get("requester"));
        publicFields(incoming.get("content").get(0).get("addressee"));
        send(a, b, 409);
        send(b, a, 409);
        for (String op : List.of("accept", "reject", "cancel")) call(c, action(id, version, op), 404);
        call(a, action(id, version, "accept"), 403);
        call(a, action(id, version, "reject"), 403);
        call(b, action(id, version, "cancel"), 403);
        assertEquals("FRIENDS", call(b, action(id, version, "accept"), 200).get("state").asText());
        state(a, b, "FRIENDS");
        state(b, a, "FRIENDS");
        call(b, action(id, version, "accept"), 409);
        call(a, action(id, version, "cancel"), 409);
        send(a, b, 409);
        send(b, a, 409);
        assertTrue(call(b, get("/api/v1/friends/requests/incoming"), 200).get("content").isEmpty());
        assertTrue(call(a, get("/api/v1/friends/requests/outgoing"), 200).get("content").isEmpty());
        assertNotNull(friendships.findById(id).orElseThrow().getRespondedAt());
    }

    @Test
    void rejectResendCancelAndReverseResendReuseRowButRejectOldVersions() throws Exception {
        Account a = account("Retry A"), c = account("Retry C");
        JsonNode initial = send(a, c, 201);
        long id = initial.get("requestId").asLong(), v0 = initial.get("version").asLong();
        var created = friendships.findById(id).orElseThrow().getCreatedAt();
        assertEquals("NOT_FRIENDS", call(c, action(id, v0, "reject"), 200).get("state").asText());
        call(c, action(id, v0, "accept"), 409);
        JsonNode resent = send(a, c, 201);
        assertEquals(id, resent.get("requestId").asLong());
        long v2 = resent.get("version").asLong();
        assertTrue(v2 > v0);
        assertNull(friendships.findById(id).orElseThrow().getRespondedAt());
        call(c, action(id, v0, "accept"), 409);
        assertEquals("NOT_FRIENDS", call(a, action(id, v2, "cancel"), 200).get("state").asText());
        call(c, action(id, v2, "accept"), 409);
        JsonNode reversed = send(c, a, 201);
        assertEquals(id, reversed.get("requestId").asLong());
        assertEquals(created, friendships.findById(id).orElseThrow().getCreatedAt());
        state(a, c, "REQUEST_RECEIVED");
        state(c, a, "REQUEST_SENT");
        call(a, action(id, v2, "cancel"), 403);
        call(a, action(id, reversed.get("version").asLong(), "reject"), 200);
        assertEquals(1L, jdbc.queryForObject("select count(*) from friendships where user_low_id=? and user_high_id=?",
                Long.class, Math.min(a.id(), c.id()), Math.max(a.id(), c.id())));
    }

    @Test
    void paginationAndAccountVisibilityUseDatabaseState() throws Exception {
        Account a = account("Page A"), b = account("Page B"), c = account("Page C");
        send(a, b, 201); send(a, c, 201); send(b, c, 201);
        for (var test : List.of(Map.entry(a, "outgoing"), Map.entry(c, "incoming"))) {
            JsonNode first = call(test.getKey(), get("/api/v1/friends/requests/" + test.getValue()).param("size", "1"), 200);
            JsonNode second = call(test.getKey(), get("/api/v1/friends/requests/" + test.getValue()).param("size", "1").param("page", "1"), 200);
            assertEquals(2, first.get("totalElements").asInt());
            assertEquals(2, first.get("totalPages").asInt());
            assertNotEquals(first.get("content").get(0).get("id"), second.get("content").get(0).get("id"));
            assertEquals(first, call(test.getKey(), get("/api/v1/friends/requests/" + test.getValue()).param("size", "1"), 200));
            assertTrue(call(test.getKey(), get("/api/v1/friends/requests/" + test.getValue()).param("size", "1").param("page", "2"), 200)
                    .get("content").isEmpty());
        }
        var suspended = users.findById(b.id()).orElseThrow();
        suspended.setStatus(UserStatus.SUSPENDED); users.saveAndFlush(suspended);
        assertEquals(1, call(a, get("/api/v1/friends/requests/outgoing"), 200).get("totalElements").asInt());
        assertEquals(1, call(c, get("/api/v1/friends/requests/incoming"), 200).get("totalElements").asInt());
        send(c, b, 404);
        call(a, get("/api/v1/friends/relationship/" + b.id()), 404);
        call(b, get("/api/v1/friends/requests/incoming"), 401);
    }

    @Test
    void rejectsAnonymousSelfInvalidInputAndMissingVersion() throws Exception {
        Account a = account("Validation A"), b = account("Validation B");
        send(a, a, 400);
        for (String body : List.of("{}", "{\"receiverId\":null}", "{\"receiverId\":0}", "{\"receiverId\":-1}")) {
            call(a, post("/api/v1/friends/requests").contentType(MediaType.APPLICATION_JSON).content(body), 400);
        }
        call(a, get("/api/v1/friends/relationship/9223372036854775807"), 404);
        call(a, get("/api/v1/friends/relationship/" + a.id()), 400);
        for (String[] param : List.of(new String[]{"page", "-1"}, new String[]{"page", "10001"},
                new String[]{"size", "0"}, new String[]{"size", "51"}, new String[]{"size", "bad"})) {
            call(a, get("/api/v1/friends/requests/incoming").param(param[0], param[1]), 400);
        }
        JsonNode pending = send(a, b, 201);
        long id = pending.get("requestId").asLong();
        call(b, post("/api/v1/friends/requests/" + id + "/accept").contentType(MediaType.APPLICATION_JSON).content("{}"), 400);
        call(a, delete("/api/v1/friends/requests/" + id), 400);
        call(a, delete("/api/v1/friends/requests/" + id).param("version", "-1"), 400);
        call(a, get("/api/v1/friends/relationship/no-number"), 400);
        for (var endpoint : List.of(post("/api/v1/friends/requests").contentType(MediaType.APPLICATION_JSON)
                        .content("{\"receiverId\":" + b.id() + "}"),
                get("/api/v1/friends/relationship/" + b.id()), get("/api/v1/friends/requests/incoming"),
                get("/api/v1/friends/requests/outgoing"), action(id, 0, "accept"), action(id, 0, "reject"), action(id, 0, "cancel"))) {
            // Direct JSON response avoids an /error dispatch changing 401 into the legacy 403.
            assertEquals("UNAUTHORIZED", call(null, endpoint, 401).path("code").asText());
        }
    }

    private List<Integer> race(List<Callable<Integer>> operations) throws Exception {
        ExecutorService pool = Executors.newFixedThreadPool(operations.size());
        CountDownLatch ready = new CountDownLatch(operations.size()), start = new CountDownLatch(1);
        try {
            List<Future<Integer>> futures = new ArrayList<>();
            for (var op : operations) futures.add(pool.submit(() -> { ready.countDown(); start.await(); return op.call(); }));
            assertTrue(ready.await(10, TimeUnit.SECONDS));
            start.countDown();
            List<Integer> result = new ArrayList<>();
            for (var future : futures) result.add(future.get(30, TimeUnit.SECONDS));
            Collections.sort(result);
            return result;
        } finally { start.countDown(); pool.shutdownNow(); }
    }
    private int perform(Account viewer, MockHttpServletRequestBuilder request) throws Exception {
        return mvc.perform(request.header("Authorization", "Bearer " + viewer.token()))
                .andReturn().getResponse().getStatus();
    }

    @Test
    void simultaneousSameAndOppositeSendsCreateExactlyOnePendingRow() throws Exception {
        Account a = account("Concurrent A"), b = account("Concurrent B");
        List<Callable<Integer>> operations = new ArrayList<>();
        for (int i = 0; i < 4; i++) {
            Account sender = i % 2 == 0 ? a : b, recipient = i % 2 == 0 ? b : a;
            operations.add(() -> perform(sender, post("/api/v1/friends/requests").contentType(MediaType.APPLICATION_JSON)
                    .content("{\"receiverId\":" + recipient.id() + "}")));
        }
        assertEquals(List.of(201, 409, 409, 409), race(operations));
        var row = friendships.findByUserLowIdAndUserHighId(Math.min(a.id(), b.id()), Math.max(a.id(), b.id())).orElseThrow();
        assertEquals(FriendshipStatus.PENDING, row.getStatus());
        assertEquals(1L, jdbc.queryForObject("select count(*) from friendships where user_low_id=? and user_high_id=?",
                Long.class, Math.min(a.id(), b.id()), Math.max(a.id(), b.id())));
    }

    @Test
    void racingAcceptAndCancelCannotOverwriteEachOther() throws Exception {
        Account a = account("Race action A"), b = account("Race action B");
        JsonNode pending = send(a, b, 201);
        long id = pending.get("requestId").asLong(), version = pending.get("version").asLong();
        assertEquals(List.of(200, 409), race(List.of(
                () -> perform(b, action(id, version, "accept")),
                () -> perform(a, action(id, version, "cancel")))));
        Friendship row = friendships.findById(id).orElseThrow();
        assertTrue(Set.of(FriendshipStatus.ACCEPTED, FriendshipStatus.CANCELED).contains(row.getStatus()));
        assertEquals(version + 1, row.getVersion());
        assertNotNull(row.getRespondedAt());
    }

    private void mysqlViolation(int code, String sql, Object... args) {
        // MySQL reports CHECK violations as HY000 (UncategorizedSQLException in this Spring version).
        // Verify the server's exact constraint error code rather than a translator-specific subclass.
        var ex = assertThrows(DataAccessException.class, () -> jdbc.update(sql, args));
        assertInstanceOf(SQLException.class, ex.getMostSpecificCause());
        assertEquals(code, ((SQLException) ex.getMostSpecificCause()).getErrorCode());
    }
    @Test
    void mysqlMigrationEnforcesCanonicalPairForeignKeysAndChecks() throws Exception {
        int checkViolation;
        try (var connection = jdbc.getDataSource().getConnection()) {
            var metadata = connection.getMetaData();
            boolean mariaDb = metadata.getDatabaseProductVersion().contains("MariaDB");
            assumeTrue(metadata.getDatabaseProductName().equals("MySQL") || mariaDb,
                    "MySQL/MariaDB-specific constraint verification");
            checkViolation = mariaDb ? 4025 : 3819;
        }
        Account a = account("Constraint A"), b = account("Constraint B"), c = account("Constraint C");
        send(a, b, 201);
        String insert = "insert into friendships(requester_id,addressee_id,user_low_id,user_high_id,status) values(?,?,?,?,?)";
        mysqlViolation(1062, insert, b.id(), a.id(), Math.min(a.id(), b.id()), Math.max(a.id(), b.id()), "PENDING");
        mysqlViolation(checkViolation, insert, a.id(), a.id(), a.id(), a.id(), "PENDING");
        mysqlViolation(checkViolation, insert, a.id(), c.id(), c.id(), a.id(), "PENDING");
        mysqlViolation(checkViolation, insert, a.id(), c.id(), a.id(), c.id(), "UNKNOWN");
        mysqlViolation(checkViolation, insert, a.id(), c.id(), a.id(), c.id(), "ACCEPTED"); // missing responded_at
        mysqlViolation(1452, insert, a.id(), Long.MAX_VALUE, a.id(), Long.MAX_VALUE, "PENDING");
    }
}
