package vn.cirvia.users;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import java.util.Map;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.autoconfigure.web.servlet.MockMvcPrint;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.http.MediaType;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.ResultActions;
import vn.cirvia.users.entity.User;
import vn.cirvia.users.entity.UserRole;
import vn.cirvia.users.entity.UserStatus;
import vn.cirvia.users.repository.UserRepository;
import static org.junit.jupiter.api.Assertions.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

@SpringBootTest
@AutoConfigureMockMvc(print = MockMvcPrint.NONE)
@ActiveProfiles("test")
class AdminUserManagementIntegrationTest {
    @Autowired MockMvc mvc;
    @Autowired ObjectMapper json;
    @Autowired UserRepository users;
    @Autowired PasswordEncoder passwords;
    private static final String PASSWORD = "Only-a-T22-test-password!";

    private User account(UserRole role) {
        return users.save(new User(UUID.randomUUID() + "@t22.test", passwords.encode(PASSWORD), "T22 account", role));
    }
    private String login(User user) throws Exception {
        return body(mvc.perform(post("/api/v1/auth/login").contentType(MediaType.APPLICATION_JSON)
                .content(json.writeValueAsString(Map.of("email", user.getEmail(), "password", PASSWORD))))
                .andExpect(status().isOk())).get("token").asText();
    }
    private JsonNode body(ResultActions result) throws Exception {
        return json.readTree(result.andReturn().getResponse().getContentAsString());
    }
    private ResultActions change(String token, long id, String state) throws Exception {
        return mvc.perform(patch("/api/v1/admin/users/" + id + "/status")
                .header("Authorization", "Bearer " + token).contentType(MediaType.APPLICATION_JSON)
                .content(json.writeValueAsString(Map.of("status", state))));
    }
    private void deniedToken(String token) throws Exception {
        mvc.perform(get("/api/v1/auth/me").header("Authorization", "Bearer " + token))
                .andExpect(status().isForbidden());
    }

    @Test void adminGetsCompleteSafeList() throws Exception {
        String admin = login(account(UserRole.ADMIN));
        mvc.perform(get("/api/v1/admin/users").header("Authorization", "Bearer " + admin))
                .andExpect(status().isOk()).andExpect(jsonPath("$.length()").value(users.count()))
                .andExpect(jsonPath("$[0].email").exists()).andExpect(jsonPath("$[0].role").exists())
                .andExpect(jsonPath("$..passwordHash").doesNotExist()).andExpect(jsonPath("$..token").doesNotExist());
    }
    @Test void anonymousAndUserCannotListOrChange() throws Exception {
        User target = account(UserRole.USER);
        mvc.perform(get("/api/v1/admin/users")).andExpect(status().isForbidden());
        mvc.perform(patch("/api/v1/admin/users/" + target.getId() + "/status")
                .contentType(MediaType.APPLICATION_JSON).content("{\"status\":\"SUSPENDED\"}"))
                .andExpect(status().isForbidden());
        String token = login(target);
        mvc.perform(get("/api/v1/admin/users").header("Authorization", "Bearer " + token)).andExpect(status().isForbidden());
        change(token, target.getId(), "SUSPENDED").andExpect(status().isForbidden());
        assertEquals(UserStatus.ACTIVE, users.findById(target.getId()).orElseThrow().getStatus());
    }
    @Test void protectsSelfAndOtherAdminsInEitherDirection() throws Exception {
        User actor = account(UserRole.ADMIN), other = account(UserRole.ADMIN);
        String token = login(actor);
        for (String state : new String[]{"ACTIVE", "SUSPENDED"}) {
            change(token, actor.getId(), state).andExpect(status().isForbidden());
            change(token, other.getId(), state).andExpect(status().isForbidden());
        }
    }
    @Test void suspendRevokesAllSessionsAndUnlockRequiresFreshLogin() throws Exception {
        String admin = login(account(UserRole.ADMIN));
        User target = account(UserRole.USER);
        String first = login(target), second = login(target);
        long count = users.count();
        change(admin, target.getId(), "SUSPENDED").andExpect(status().isOk())
                .andExpect(jsonPath("$.status").value("SUSPENDED")).andExpect(jsonPath("$.email").value(target.getEmail()));
        deniedToken(first); deniedToken(second);
        mvc.perform(post("/api/v1/auth/login").contentType(MediaType.APPLICATION_JSON)
                .content(json.writeValueAsString(Map.of("email", target.getEmail(), "password", PASSWORD))))
                .andExpect(status().isUnauthorized());
        change(admin, target.getId(), "ACTIVE").andExpect(status().isOk()).andExpect(jsonPath("$.status").value("ACTIVE"));
        deniedToken(first); deniedToken(second);
        mvc.perform(get("/api/v1/auth/me").header("Authorization", "Bearer " + login(target))).andExpect(status().isOk());
        assertEquals(count, users.count());
    }
    @Test void unlockAlsoRevokesLegacyUnrevokedSuspendedSession() throws Exception {
        String admin = login(account(UserRole.ADMIN));
        User target = account(UserRole.USER);
        String old = login(target);
        target.setStatus(UserStatus.SUSPENDED);
        users.saveAndFlush(target);
        change(admin, target.getId(), "ACTIVE").andExpect(status().isOk());
        deniedToken(old);
    }
    @Test void alreadyActiveIsIdempotentAndCannotEscalateRoleOrChangeEmail() throws Exception {
        String admin = login(account(UserRole.ADMIN));
        User target = account(UserRole.USER);
        String token = login(target);
        mvc.perform(patch("/api/v1/admin/users/" + target.getId() + "/status")
                .header("Authorization", "Bearer " + admin).contentType(MediaType.APPLICATION_JSON)
                .content("{\"status\":\"ACTIVE\",\"role\":\"ADMIN\",\"email\":\"other@t22.test\"}"))
                .andExpect(status().isOk()).andExpect(jsonPath("$.role").value("USER"))
                .andExpect(jsonPath("$.email").value(target.getEmail()));
        mvc.perform(get("/api/v1/auth/me").header("Authorization", "Bearer " + token)).andExpect(status().isOk());
    }
    @Test void invalidMissingStatusAndTargetAreRejected() throws Exception {
        String admin = login(account(UserRole.ADMIN));
        User target = account(UserRole.USER);
        for (String state : new String[]{"ADMIN", "DELETED", ""}) change(admin, target.getId(), state).andExpect(status().isBadRequest());
        mvc.perform(patch("/api/v1/admin/users/" + target.getId() + "/status")
                .header("Authorization", "Bearer " + admin).contentType(MediaType.APPLICATION_JSON).content("{}"))
                .andExpect(status().isBadRequest());
        change(admin, Long.MAX_VALUE, "SUSPENDED").andExpect(status().isNotFound());
        change(admin, -1, "SUSPENDED").andExpect(status().isBadRequest());
    }
    @Test void repeatingSuspensionSucceedsWithoutChangingOtherProfileFields() throws Exception {
        String admin = login(account(UserRole.ADMIN));
        User target = account(UserRole.USER);
        change(admin, target.getId(), "SUSPENDED").andExpect(status().isOk());
        change(admin, target.getId(), "SUSPENDED").andExpect(status().isOk());
        User result = users.findById(target.getId()).orElseThrow();
        assertEquals(target.getEmail(), result.getEmail());
        assertEquals(target.getPasswordHash(), result.getPasswordHash());
        assertEquals(UserRole.USER, result.getRole());
    }
}
