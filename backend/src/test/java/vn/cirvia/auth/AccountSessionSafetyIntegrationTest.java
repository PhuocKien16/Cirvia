package vn.cirvia.auth;

import com.fasterxml.jackson.databind.ObjectMapper;
import io.jsonwebtoken.Jwts;
import io.jsonwebtoken.security.Keys;
import jakarta.persistence.EntityManager;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.http.MediaType;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.transaction.annotation.Transactional;
import vn.cirvia.auth.entity.UserSession;
import vn.cirvia.auth.repository.UserSessionRepository;
import vn.cirvia.common.security.TokenHashUtil;
import vn.cirvia.users.entity.User;
import vn.cirvia.users.entity.UserRole;
import vn.cirvia.users.repository.UserRepository;

import java.nio.charset.StandardCharsets;
import java.time.Instant;
import java.util.Date;
import java.util.Map;
import java.util.UUID;

import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@SpringBootTest
@AutoConfigureMockMvc
@ActiveProfiles("test")
@Transactional
class AccountSessionSafetyIntegrationTest {
    private static final String PASSWORD = "Task15FixturePassword!";
    @Autowired MockMvc mvc;
    @Autowired ObjectMapper json;
    @Autowired UserRepository users;
    @Autowired UserSessionRepository sessions;
    @Autowired PasswordEncoder passwords;
    @Autowired EntityManager entityManager;
    @Value("${app.jwt.secret}") String testSecret;

    private User account(String name) {
        return users.save(new User(UUID.randomUUID() + "@task15.test",
                passwords.encode(PASSWORD), name, UserRole.USER));
    }

    private String login(User user) throws Exception {
        var result = mvc.perform(post("/api/v1/auth/login")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(json.writeValueAsString(Map.of("email", user.getEmail(), "password", PASSWORD))))
                .andExpect(status().isOk()).andReturn();
        return json.readTree(result.getResponse().getContentAsString()).get("token").asText();
    }

    @Test
    void privateAccountUsesJwtOwnerAndPublicProfilesNeverExposeEmail() throws Exception {
        User a = account("Task 15 A"), b = account("Task 15 B");
        String token = login(a);
        mvc.perform(get("/api/v1/auth/me").param("userId", b.getId().toString())
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.id").value(a.getId()))
                .andExpect(jsonPath("$.email").value(a.getEmail()))
                .andExpect(jsonPath("$.createdAt").isNotEmpty());
        for (User target : new User[]{a, b}) {
            mvc.perform(get("/api/v1/users/" + target.getId())
                            .header("Authorization", "Bearer " + token))
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$.email").doesNotExist())
                    .andExpect(jsonPath("$.password").doesNotExist())
                    .andExpect(jsonPath("$.passwordHash").doesNotExist());
        }
    }

    @Test
    void logoutRevokesOnlyPresentedSessionAndLeavesOtherAccountsAndSessionsValid() throws Exception {
        User a = account("Task 15 A"), b = account("Task 15 B");
        String first = login(a), second = login(a), other = login(b);
        mvc.perform(post("/api/v1/auth/logout").header("Authorization", "Bearer " + first))
                .andExpect(status().isNoContent());
        // The test transaction spans multiple mock requests. Real HTTP requests
        // each read a new persistence context after the bulk revocation update.
        entityManager.flush();
        entityManager.clear();
        // Keep the existing legacy 403 /auth/me and explicit 401 Saved contract.
        mvc.perform(get("/api/v1/auth/me").header("Authorization", "Bearer " + first))
                .andExpect(status().isForbidden());
        mvc.perform(get("/api/v1/posts/saved").header("Authorization", "Bearer " + first))
                .andExpect(status().isUnauthorized());
        mvc.perform(get("/api/v1/auth/me").header("Authorization", "Bearer " + second))
                .andExpect(status().isOk()).andExpect(jsonPath("$.id").value(a.getId()));
        mvc.perform(get("/api/v1/auth/me").header("Authorization", "Bearer " + other))
                .andExpect(status().isOk()).andExpect(jsonPath("$.id").value(b.getId()));
    }

    @Test
    void expiredSignedJwtIsRejectedEvenWhenItsRegistryEntryHasNotExpired() throws Exception {
        User a = account("Expired Task 15");
        Instant now = Instant.now();
        String expired = Jwts.builder().id(UUID.randomUUID().toString())
                .subject(a.getId().toString()).issuedAt(Date.from(now.minusSeconds(7200)))
                .expiration(Date.from(now.minusSeconds(3600)))
                .signWith(Keys.hmacShaKeyFor(testSecret.getBytes(StandardCharsets.UTF_8))).compact();
        sessions.save(new UserSession(UUID.randomUUID().toString(), a,
                TokenHashUtil.hashToken(expired), now.plusSeconds(3600)));
        mvc.perform(get("/api/v1/auth/me").header("Authorization", "Bearer " + expired))
                .andExpect(status().isForbidden());
        mvc.perform(get("/api/v1/posts/saved").header("Authorization", "Bearer " + expired))
                .andExpect(status().isUnauthorized());
    }
}
