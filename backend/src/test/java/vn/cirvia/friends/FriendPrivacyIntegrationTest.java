package vn.cirvia.friends;

import com.fasterxml.jackson.databind.*;
import java.util.*;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.http.MediaType;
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
class FriendPrivacyIntegrationTest {
    @Autowired MockMvc mvc;
    @Autowired ObjectMapper json;
    record Account(long id, String token) {}
    private Account account(String name) throws Exception {
        String email = "privacy-" + UUID.randomUUID() + "@cirvia.test";
        vn.cirvia.auth.RegistrationTestSupport.verified(mvc, json,
                new RegisterRequest(email, "Privacy@2026!", name));
        var session = call(null, post("/api/v1/auth/login").contentType(MediaType.APPLICATION_JSON)
                .content(json.writeValueAsBytes(new LoginRequest(email, "Privacy@2026!"))), 200);
        return new Account(session.path("user").path("id").asLong(), session.path("token").asText());
    }
    private JsonNode call(Account viewer, MockHttpServletRequestBuilder request, int expected) throws Exception {
        if (viewer != null) request.header("Authorization", "Bearer " + viewer.token());
        byte[] bytes = mvc.perform(request).andExpect(status().is(expected)).andReturn().getResponse().getContentAsByteArray();
        return bytes.length == 0 ? json.nullNode() : json.readTree(bytes);
    }
    private JsonNode profile(Account viewer, Account owner) throws Exception {
        return call(viewer, get("/api/v1/users/" + owner.id()), 200);
    }
    private String list(Account owner) { return "/api/v1/users/" + owner.id() + "/friends"; }
    private JsonNode send(Account from, Account to) throws Exception {
        return call(from, post("/api/v1/friends/requests").contentType(MediaType.APPLICATION_JSON)
                .content("{\"receiverId\":" + to.id() + "}"), 201);
    }
    private void respond(Account receiver, JsonNode request, String action) throws Exception {
        call(receiver, post("/api/v1/friends/requests/" + request.path("requestId").asLong() + "/" + action)
                .contentType(MediaType.APPLICATION_JSON).content("{\"version\":" + request.path("version").asLong() + "}"), 200);
    }
    private void befriend(Account a, Account b) throws Exception { respond(b, send(a, b), "accept"); }

    @Test
    void ownerCanSeeRealZeroButStrangersCannotGetCountOrListOrForgeViewer() throws Exception {
        var a = account("Privacy A"); var b = account("Privacy B"); var c = account("Privacy C");
        assertEquals(0, profile(a, a).path("friendsCount").asLong(-1));
        assertEquals(call(a, get("/api/v1/friends"), 200), call(a, get(list(a)), 200));
        assertFalse(profile(c, b).has("friendsCount"));
        assertFalse(profile(a, b).has("friendsCount"));
        var denied = call(c, get(list(b)).param("viewerId", "" + b.id()).param("recipientId", "" + b.id()), 403);
        assertFalse(denied.has("totalFriends")); assertFalse(denied.has("content"));
        // Preserve the existing /users/** unauthenticated entry point (403).
        call(null, get(list(b)), 403);
        call(a, get("/api/v1/users/9223372036854775807/friends"), 404);
    }

    @Test
    void acceptedFriendCanPageAndSearchPublicRowsButAccessIsNotTransitive() throws Exception {
        var a = account("Viewer A"); var b = account("Owner B"); var c = account("Unique C"); var d = account("Unique D");
        befriend(a, b); befriend(b, c); befriend(d, b);
        assertEquals(1, profile(a, a).path("friendsCount").asLong());
        assertEquals(3, profile(a, b).path("friendsCount").asLong());
        var first = call(a, get(list(b)).param("size", "1"), 200);
        var next = call(a, get(list(b)).param("size", "1").param("page", "1"), 200);
        assertEquals(3, first.path("totalFriends").asInt());
        assertEquals(3, first.path("totalElements").asInt());
        assertEquals(3, first.path("totalPages").asInt());
        assertNotEquals(first.path("content").get(0).path("userId"), next.path("content").get(0).path("userId"));
        call(c, patch("/api/v1/users/me").contentType(MediaType.APPLICATION_JSON).content("{\"displayName\":\"Renamed C\"}"), 200);
        var matches = call(a, get(list(b)).param("q", "Renamed C"), 200);
        assertEquals(3, matches.path("totalFriends").asInt());
        assertEquals(1, matches.path("totalElements").asInt());
        var friend = matches.path("content").get(0);
        assertEquals(c.id(), friend.path("userId").asLong());
        assertEquals("Renamed C", friend.path("displayName").asText());
        assertFalse(friend.has("email")); assertFalse(friend.has("role")); assertFalse(friend.has("passwordHash"));
        assertFalse(profile(a, c).has("friendsCount"));
        call(a, get(list(c)), 403);
        for (var invalid : List.of(Map.entry("page", "-1"), Map.entry("size", "51"), Map.entry("q", "x"))) {
            call(a, get(list(b)).param(invalid.getKey(), invalid.getValue()), 400);
        }
    }

    @Test
    void pendingRejectedCanceledAndRemovedDoNotGrantAccessAndAcceptanceUpdatesBothCounts() throws Exception {
        var a = account("States A"); var b = account("States B"); var c = account("States C");
        var pending = send(a, b);
        assertFalse(profile(a, b).has("friendsCount")); call(a, get(list(b)), 403);
        respond(b, pending, "reject");
        assertFalse(profile(a, b).has("friendsCount")); call(a, get(list(b)), 403);
        var again = send(a, b);
        call(a, delete("/api/v1/friends/requests/" + again.path("requestId").asLong())
                .param("version", again.path("version").asText()), 200);
        assertFalse(profile(a, b).has("friendsCount")); call(a, get(list(b)), 403);
        befriend(a, b);
        assertEquals(1, profile(a, b).path("friendsCount").asInt());
        assertEquals(1, profile(b, a).path("friendsCount").asInt());
        assertFalse(profile(c, b).has("friendsCount")); call(c, get(list(b)), 403);
        var relation = call(a, get("/api/v1/friends/relationship/" + b.id()), 200);
        call(a, delete("/api/v1/friends/" + b.id()).param("version", relation.path("version").asText()), 200);
        assertFalse(profile(a, b).has("friendsCount"));
        call(a, get(list(b)).param("page", "1"), 403);
        assertEquals(0, profile(a, a).path("friendsCount").asInt());
        assertEquals(0, profile(b, b).path("friendsCount").asInt());
    }

    @Test
    void blockEitherDirectionRevokesCountAndListAndUnblockDoesNotRestoreAccess() throws Exception {
        for (boolean ownerBlocks : List.of(false, true)) {
            var a = account("Block viewer"); var b = account("Block owner");
            befriend(a, b);
            assertEquals(1, call(a, get(list(b)), 200).path("totalFriends").asInt());
            var blocker = ownerBlocks ? b : a; var target = ownerBlocks ? a : b;
            call(blocker, post("/api/v1/users/" + target.id() + "/block"), 200);
            call(a, get("/api/v1/users/" + b.id()), 404);
            var denied = call(a, get(list(b)).param("page", "1"), 404);
            assertFalse(denied.has("content")); assertFalse(denied.has("totalFriends"));
            assertEquals(0, profile(b, b).path("friendsCount").asInt());
            call(blocker, delete("/api/v1/users/" + target.id() + "/block"), 204);
            assertFalse(profile(a, b).has("friendsCount")); call(a, get(list(b)), 403);
        }
    }

    @Test
    void thirdPartyBlocksAreFilteredInDatabaseCountsAndPagesConsistently() throws Exception {
        var a = account("Filtered A"); var b = account("Filtered B"); var c = account("Filtered C");
        befriend(a, b); befriend(c, b);
        assertEquals(2, profile(a, b).path("friendsCount").asInt());
        call(c, post("/api/v1/users/" + a.id() + "/block"), 200);
        var visible = call(a, get(list(b)).param("size", "1"), 200);
        assertEquals(1, visible.path("totalElements").asInt());
        assertEquals(1, visible.path("totalFriends").asInt());
        assertEquals(a.id(), visible.path("content").get(0).path("userId").asLong());
        assertEquals(1, profile(a, b).path("friendsCount").asInt());
        assertEquals(2, profile(b, b).path("friendsCount").asInt());
        assertEquals(2, call(b, get(list(b)), 200).path("totalFriends").asInt());
    }
}
