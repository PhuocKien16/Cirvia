package vn.cirvia.users;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.http.MediaType;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.servlet.MockMvc;
import vn.cirvia.auth.dto.LoginRequest;
import vn.cirvia.auth.dto.RegisterRequest;
import vn.cirvia.users.entity.User;
import vn.cirvia.users.entity.UserStatus;
import vn.cirvia.users.repository.UserRepository;

import java.util.*;

import static org.junit.jupiter.api.Assertions.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

/** Runs unchanged on H2 or an isolated MySQL datasource passed to Maven. */
@SpringBootTest
@AutoConfigureMockMvc
@ActiveProfiles("test")
class UserSearchIntegrationTest {
    @Autowired MockMvc mvc;
    @Autowired ObjectMapper json;
    @Autowired UserRepository users;
    private static final String PASSWORD = "SearchTest@2026!";
    private record Account(long id, String token) {}

    private Account register(String displayName) throws Exception {
        String email = "search-" + UUID.randomUUID() + "@cirvia.vn";
        long id = json.readTree(vn.cirvia.auth.RegistrationTestSupport.verified(mvc, json, new RegisterRequest(email, PASSWORD, displayName)).andReturn().getResponse().getContentAsByteArray())
                .get("id").asLong();
        String token = json.readTree(mvc.perform(post("/api/v1/auth/login")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(json.writeValueAsBytes(new LoginRequest(email, PASSWORD))))
                .andExpect(status().isOk()).andReturn().getResponse().getContentAsByteArray())
                .get("token").asText();
        return new Account(id, token);
    }

    private JsonNode search(String token, String q, int page, int size) throws Exception {
        return json.readTree(mvc.perform(get("/api/v1/users/search")
                        .header("Authorization", "Bearer " + token)
                        .param("q", q).param("page", "" + page).param("size", "" + size))
                .andExpect(status().isOk()).andReturn().getResponse().getContentAsByteArray());
    }

    @Test
    void realAccountsSearchLiteralPartialCasePaginationAndPublicProfile() throws Exception {
        String key = "S" + UUID.randomUUID().toString().substring(0, 8);
        Account a = register(key + " Viewer");
        Account b = register("Nguyễn " + key + " An");
        Account c = register("Nguyễn " + key + " An"); // ID breaks equal-name ties.
        Account suspended = register("Nguyễn " + key + " Hidden");
        User target = users.findById(b.id()).orElseThrow();
        target.setBio("Tiểu sử công khai");
        target.setAvatarId("/uploads/legacy-search-avatar.png");
        users.saveAndFlush(target);
        User hidden = users.findById(suspended.id()).orElseThrow();
        hidden.setStatus(UserStatus.SUSPENDED);
        users.saveAndFlush(hidden);

        JsonNode first = search(a.token(), "  " + key.toLowerCase(Locale.ROOT) + "  ", 0, 1);
        assertEquals(2, first.get("totalElements").asInt());
        assertEquals(2, first.get("totalPages").asInt());
        JsonNode summary = first.get("content").get(0);
        assertEquals(b.id(), summary.get("id").asLong());
        assertEquals("Tiểu sử công khai", summary.get("bio").asText());
        assertEquals("/uploads/legacy-search-avatar.png", summary.get("avatarId").asText());
        Set<String> fields = new HashSet<>();
        summary.fieldNames().forEachRemaining(fields::add);
        assertEquals(Set.of("id", "displayName", "bio", "avatarId"), fields);
        assertEquals(c.id(), search(a.token(), key.toUpperCase(Locale.ROOT), 1, 1)
                .get("content").get(0).get("id").asLong());
        assertTrue(search(a.token(), key, 2, 1).get("content").isEmpty());
        assertEquals(first, search(a.token(), key, 0, 1)); // Stable order.
        assertTrue(search(a.token(), "missing-" + key, 0, 20).get("content").isEmpty());
        assertTrue(search(a.token(), " \t ", 0, 20).get("content").isEmpty());

        mvc.perform(get("/api/v1/users/" + b.id()).header("Authorization", "Bearer " + a.token()))
                .andExpect(status().isOk()).andExpect(jsonPath("$.id").value(b.id()))
                .andExpect(jsonPath("$.bio").value("Tiểu sử công khai"))
                .andExpect(jsonPath("$.email").doesNotExist())
                .andExpect(jsonPath("$.passwordHash").doesNotExist())
                .andExpect(jsonPath("$.role").doesNotExist())
                .andExpect(jsonPath("$.status").doesNotExist())
                .andExpect(jsonPath("$.token").doesNotExist())
                .andExpect(jsonPath("$.sessions").doesNotExist());
        mvc.perform(get("/api/v1/users/" + b.id() + "/posts")
                        .header("Authorization", "Bearer " + a.token()))
                .andExpect(status().isOk()).andExpect(jsonPath("$.content").isArray());
        for (String suffix : List.of("", "/posts")) {
            mvc.perform(get("/api/v1/users/" + suspended.id() + suffix)
                            .header("Authorization", "Bearer " + a.token()))
                    .andExpect(status().isNotFound());
        }
        mvc.perform(get("/api/v1/users/search").param("q", key)
                        .header("Authorization", "Bearer " + suspended.token()))
                .andExpect(status().isForbidden());
        mvc.perform(post("/api/v1/auth/logout").header("Authorization", "Bearer " + b.token()))
                .andExpect(status().isNoContent());
        mvc.perform(get("/api/v1/users/search").param("q", key)
                        .header("Authorization", "Bearer " + b.token()))
                .andExpect(status().isForbidden());
    }

    @Test
    void rejectsAnonymousInvalidQueriesAndTreatsSqlWildcardsLiterally() throws Exception {
        String key = "W" + UUID.randomUUID().toString().substring(0, 8);
        Account a = register(key + " Viewer");
        Account literal = register(key + "%_! Name");
        register(key + "Other Name");
        assertEquals(literal.id(), search(a.token(), key + "%_!", 0, 20)
                .get("content").get(0).get("id").asLong());
        assertEquals(1, search(a.token(), key + "%_!", 0, 20).get("totalElements").asInt());
        for (String q : List.of("x", "x".repeat(51))) {
            mvc.perform(get("/api/v1/users/search").header("Authorization", "Bearer " + a.token())
                            .param("q", q)).andExpect(status().isBadRequest());
        }
        for (String[] invalid : List.of(new String[]{"page", "-1"}, new String[]{"page", "10001"},
                new String[]{"size", "0"}, new String[]{"size", "51"}, new String[]{"page", "abc"},
                new String[]{"size", "2147483648"})) {
            mvc.perform(get("/api/v1/users/search").header("Authorization", "Bearer " + a.token())
                            .param("q", key).param(invalid[0], invalid[1]))
                    .andExpect(status().isBadRequest());
        }
        mvc.perform(get("/api/v1/users/search").param("q", key))
                .andExpect(status().isForbidden());
        mvc.perform(get("/api/v1/users/" + literal.id())).andExpect(status().isForbidden());
        mvc.perform(get("/api/v1/users/" + literal.id() + "/posts")).andExpect(status().isForbidden());
    }
}
