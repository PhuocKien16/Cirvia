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
import org.springframework.test.web.servlet.MvcResult;
import vn.cirvia.auth.dto.LoginRequest;
import vn.cirvia.auth.dto.RegisterRequest;
import vn.cirvia.posts.dto.CreatePostRequest;
import vn.cirvia.users.dto.UpdateProfileRequest;
import vn.cirvia.users.entity.User;
import vn.cirvia.users.entity.UserRole;
import vn.cirvia.users.entity.UserStatus;
import vn.cirvia.users.repository.UserRepository;

import java.util.UUID;

import static org.junit.jupiter.api.Assertions.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

@SpringBootTest
@AutoConfigureMockMvc
@ActiveProfiles("test")
public class UserProfileSecurityIntegrationTest {

    @Autowired
    private MockMvc mockMvc;

    @Autowired
    private ObjectMapper objectMapper;

    @Autowired
    private UserRepository userRepository;

    @Test
    public void testCompleteUserProfileLifecycleAndSecurity() throws Exception {
        // Step 1: Register and login User A
        String emailA = "profile_user_a_" + UUID.randomUUID().toString().substring(0, 8) + "@cirvia.vn";
        RegisterRequest registerA = new RegisterRequest(emailA, "PasswordA@2026!", "User A Original");
        vn.cirvia.auth.RegistrationTestSupport.verified(mockMvc, objectMapper, registerA);

        LoginRequest loginA = new LoginRequest(emailA, "PasswordA@2026!");
        MvcResult resLoginA = mockMvc.perform(post("/api/v1/auth/login")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(loginA)))
                .andExpect(status().isOk())
                .andReturn();
        JsonNode jsonLoginA = objectMapper.readTree(resLoginA.getResponse().getContentAsString());
        String tokenA = jsonLoginA.get("token").asText();
        long userAId = jsonLoginA.get("user").get("id").asLong();

        // Step 2: User A creates 2 published posts
        CreatePostRequest post1 = new CreatePostRequest("Post 1 by User A", null, "Đà Nẵng");
        mockMvc.perform(post("/api/v1/posts")
                        .header("Authorization", "Bearer " + tokenA)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(post1)))
                .andExpect(status().isCreated());

        String uploadedImage = vn.cirvia.media.MediaTestSupport.upload(mockMvc, objectMapper, tokenA);
        CreatePostRequest post2 = new CreatePostRequest("Post 2 by User A", uploadedImage, "Hà Nội");
        mockMvc.perform(post("/api/v1/posts")
                        .header("Authorization", "Bearer " + tokenA)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(post2)))
                .andExpect(status().isCreated());

        // Step 3: Register and login User B (viewer)
        String emailB = "profile_user_b_" + UUID.randomUUID().toString().substring(0, 8) + "@cirvia.vn";
        RegisterRequest registerB = new RegisterRequest(emailB, "PasswordB@2026!", "User B Viewer");
        vn.cirvia.auth.RegistrationTestSupport.verified(mockMvc, objectMapper, registerB);

        LoginRequest loginB = new LoginRequest(emailB, "PasswordB@2026!");
        MvcResult resLoginB = mockMvc.perform(post("/api/v1/auth/login")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(loginB)))
                .andExpect(status().isOk())
                .andReturn();
        String tokenB = objectMapper.readTree(resLoginB.getResponse().getContentAsString()).get("token").asText();

        // Step 4: Unauthenticated profile update rejected -> 403 Forbidden
        String avatarUrl = objectMapper.readTree(mockMvc.perform(multipart("/api/v1/media/upload")
                        .file(new org.springframework.mock.web.MockMultipartFile("file", "avatar.png", "image/png",
                                ProfileAvatarAndVisibilityIntegrationTest.png()))
                        .header("Authorization", "Bearer " + tokenA))
                .andExpect(status().isCreated()).andReturn().getResponse().getContentAsByteArray()).get("url").asText();
        new java.io.File("." + avatarUrl).deleteOnExit();
        UpdateProfileRequest updateReq = new UpdateProfileRequest("User A Updated", "Xin chào Cirvia!", avatarUrl);
        mockMvc.perform(patch("/api/v1/users/me")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(updateReq)))
                .andExpect(status().isForbidden());

        // Step 5: Invalid profile data rejected -> 400 Bad Request
        // 5a. Empty display name
        UpdateProfileRequest emptyName = new UpdateProfileRequest("", "Bio", null);
        mockMvc.perform(patch("/api/v1/users/me")
                        .header("Authorization", "Bearer " + tokenA)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(emptyName)))
                .andExpect(status().isBadRequest());

        // 5b. Display name > 50 characters
        UpdateProfileRequest longName = new UpdateProfileRequest("A".repeat(51), "Bio", null);
        mockMvc.perform(patch("/api/v1/users/me")
                        .header("Authorization", "Bearer " + tokenA)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(longName)))
                .andExpect(status().isBadRequest());

        // 5c. Bio > 300 characters
        UpdateProfileRequest longBio = new UpdateProfileRequest("Valid Name", "B".repeat(301), null);
        mockMvc.perform(patch("/api/v1/users/me")
                        .header("Authorization", "Bearer " + tokenA)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(longBio)))
                .andExpect(status().isBadRequest());

        // Step 6: User A updates profile successfully -> 200 OK
        mockMvc.perform(patch("/api/v1/users/me")
                        .header("Authorization", "Bearer " + tokenA)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(updateReq)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.id").value(userAId))
                .andExpect(jsonPath("$.displayName").value("User A Updated"))
                .andExpect(jsonPath("$.bio").value("Xin chào Cirvia!"))
                .andExpect(jsonPath("$.avatarId").value(avatarUrl))
                .andExpect(jsonPath("$.role").value("USER"))
                .andExpect(jsonPath("$.status").value("ACTIVE"));

        // Step 7: Verify database persistence
        User persistedA = userRepository.findById(userAId).orElse(null);
        assertNotNull(persistedA);
        assertEquals("User A Updated", persistedA.getDisplayName());
        assertEquals("Xin chào Cirvia!", persistedA.getBio());
        assertEquals(avatarUrl, persistedA.getAvatarId());
        assertEquals(emailA, persistedA.getEmail()); // Email unchanged
        assertEquals(UserRole.USER, persistedA.getRole()); // Role not escalated
        assertEquals(UserStatus.ACTIVE, persistedA.getStatus()); // Status not changed

        // Step 8: User B views User A's public profile -> 200 OK
        MvcResult resPublicA = mockMvc.perform(get("/api/v1/users/" + userAId)
                        .header("Authorization", "Bearer " + tokenB))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.id").value(userAId))
                .andExpect(jsonPath("$.displayName").value("User A Updated"))
                .andExpect(jsonPath("$.bio").value("Xin chào Cirvia!"))
                .andExpect(jsonPath("$.avatarId").value(avatarUrl))
                .andExpect(jsonPath("$.totalPostCount").value(2))
                .andExpect(jsonPath("$.email").doesNotExist()) // Privacy guarantee
                .andExpect(jsonPath("$.passwordHash").doesNotExist()) // Privacy guarantee
                .andExpect(jsonPath("$.role").doesNotExist()) // Privacy guarantee
                .andExpect(jsonPath("$.status").doesNotExist()) // Privacy guarantee
                .andReturn();

        // Step 9: User B views User A's public posts -> 200 OK
        mockMvc.perform(get("/api/v1/users/" + userAId + "/posts?page=0&size=10")
                        .header("Authorization", "Bearer " + tokenB))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.totalElements").value(2))
                .andExpect(jsonPath("$.content[0].text").value("Post 2 by User A"))
                .andExpect(jsonPath("$.content[1].text").value("Post 1 by User A"));

        // Step 10: Nonexistent user lookup -> 404 Not Found
        mockMvc.perform(get("/api/v1/users/9999999")
                        .header("Authorization", "Bearer " + tokenB))
                .andExpect(status().isNotFound());

        mockMvc.perform(get("/api/v1/users/9999999/posts")
                        .header("Authorization", "Bearer " + tokenB))
                .andExpect(status().isNotFound());
    }
}
