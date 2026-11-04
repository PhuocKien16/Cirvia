package vn.cirvia.auth;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.http.MediaType;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.MvcResult;
import vn.cirvia.auth.dto.LoginRequest;
import vn.cirvia.auth.dto.RegisterRequest;
import vn.cirvia.users.entity.User;
import vn.cirvia.users.entity.UserRole;
import vn.cirvia.users.entity.UserStatus;
import vn.cirvia.users.repository.UserRepository;

import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@SpringBootTest
@AutoConfigureMockMvc
@ActiveProfiles("test")
public class AuthFlowTest {

    @Autowired
    private MockMvc mockMvc;

    @Autowired
    private ObjectMapper objectMapper;

    @Autowired
    private UserRepository userRepository;

    @Test
    public void testCompleteAuthSessionAndRevocationFlow() throws Exception {
        // 1. Register new USER
        RegisterRequest registerReq = new RegisterRequest("newuser@cirvia.vn", "Password123!", "New User");
        mockMvc.perform(post("/api/v1/auth/register")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(registerReq)))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.email").value("newuser@cirvia.vn"))
                .andExpect(jsonPath("$.role").value("USER"));

        // 2. Login as USER
        LoginRequest userLoginReq = new LoginRequest("newuser@cirvia.vn", "Password123!");
        MvcResult userLoginResult = mockMvc.perform(post("/api/v1/auth/login")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(userLoginReq)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.token").isNotEmpty())
                .andReturn();

        JsonNode userJson = objectMapper.readTree(userLoginResult.getResponse().getContentAsString());
        String userToken = userJson.get("token").asText();

        // 3. Access /auth/me with USER token -> 200 OK
        mockMvc.perform(get("/api/v1/auth/me")
                        .header("Authorization", "Bearer " + userToken))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.email").value("newuser@cirvia.vn"))
                .andExpect(jsonPath("$.role").value("USER"));

        // 4. USER attempts to access /admin/users -> Expect 403 Forbidden
        mockMvc.perform(get("/api/v1/admin/users")
                        .header("Authorization", "Bearer " + userToken))
                .andExpect(status().isForbidden());

        // 5. Login as ADMIN
        LoginRequest adminLoginReq = new LoginRequest("admin@cirvia.vn", "Admin@Cirvia2026!");
        MvcResult adminLoginResult = mockMvc.perform(post("/api/v1/auth/login")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(adminLoginReq)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.token").isNotEmpty())
                .andExpect(jsonPath("$.user.role").value("ADMIN"))
                .andReturn();

        JsonNode adminJson = objectMapper.readTree(adminLoginResult.getResponse().getContentAsString());
        String adminToken = adminJson.get("token").asText();

        // 6. ADMIN accesses /admin/users -> Expect 200 OK
        mockMvc.perform(get("/api/v1/admin/users")
                        .header("Authorization", "Bearer " + adminToken))
                .andExpect(status().isOk());

        // 7. USER logs out -> calls POST /api/v1/auth/logout with Bearer token
        mockMvc.perform(post("/api/v1/auth/logout")
                        .header("Authorization", "Bearer " + userToken))
                .andExpect(status().isNoContent());

        // 8. Revoked token can NO LONGER access /auth/me -> Expect 403/401 Forbidden/Unauthorized
        mockMvc.perform(get("/api/v1/auth/me")
                        .header("Authorization", "Bearer " + userToken))
                .andExpect(status().isForbidden());
    }

    @Test
    public void testMissingOrInvalidTokenIsRejected() throws Exception {
        // No token
        mockMvc.perform(get("/api/v1/auth/me"))
                .andExpect(status().isForbidden());

        // Malformed / invalid token
        mockMvc.perform(get("/api/v1/auth/me")
                        .header("Authorization", "Bearer invalid.malformed.token"))
                .andExpect(status().isForbidden());
    }

    @Test
    public void testSuspendedUserCannotAccessOrAuthenticate() throws Exception {
        // Create suspended user
        User suspendedUser = new User(
                "suspended@cirvia.vn",
                "$2a$12$NfQo6p7OqX9hY8jVl.a8wOV8K9Q1j8Y7j6R3g7U5w2G4X4V.jL9O.",
                "Suspended User",
                UserRole.USER
        );
        suspendedUser.setStatus(UserStatus.SUSPENDED);
        userRepository.save(suspendedUser);

        // Attempting to login should fail or reject
        LoginRequest loginReq = new LoginRequest("suspended@cirvia.vn", "AnyPassword");
        mockMvc.perform(post("/api/v1/auth/login")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(loginReq)))
                .andExpect(status().isUnauthorized());
    }
}
