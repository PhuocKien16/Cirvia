package vn.cirvia.posts;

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
import vn.cirvia.posts.dto.UpdatePostRequest;
import vn.cirvia.posts.entity.Post;
import vn.cirvia.posts.entity.PostVisibility;
import vn.cirvia.posts.repository.PostRepository;

import static org.junit.jupiter.api.Assertions.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

@SpringBootTest
@AutoConfigureMockMvc
@ActiveProfiles("test")
public class PostEditDeleteSecurityTest {

    @Autowired
    private MockMvc mockMvc;

    @Autowired
    private ObjectMapper objectMapper;

    @Autowired
    private PostRepository postRepository;

    @Test
    public void testPostEditAndDeleteSecurityFlow() throws Exception {
        // Step 1: Login Account A (user@cirvia.vn)
        LoginRequest loginA = new LoginRequest("user@cirvia.vn", "User@Cirvia2026!");
        MvcResult resLoginA = mockMvc.perform(post("/api/v1/auth/login")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(loginA)))
                .andExpect(status().isOk())
                .andReturn();
        String tokenA = objectMapper.readTree(resLoginA.getResponse().getContentAsString()).get("token").asText();
        assertNotNull(tokenA);

        // Step 2: Account A creates a post
        CreatePostRequest createReq = new CreatePostRequest("Bài viết gốc của User A", "/uploads/initial.jpg", "Hà Nội");
        MvcResult resCreate = mockMvc.perform(post("/api/v1/posts")
                        .header("Authorization", "Bearer " + tokenA)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(createReq)))
                .andExpect(status().isCreated())
                .andReturn();
        long postId = objectMapper.readTree(resCreate.getResponse().getContentAsString()).get("id").asLong();

        // Step 3: Register & Login Account B (user_edit_test@cirvia.vn)
        RegisterRequest registerB = new RegisterRequest("user_edit_test@cirvia.vn", "UserB@Cirvia2026!", "User B");
        mockMvc.perform(post("/api/v1/auth/register")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(registerB)))
                .andExpect(status().isCreated());

        LoginRequest loginB = new LoginRequest("user_edit_test@cirvia.vn", "UserB@Cirvia2026!");
        MvcResult resLoginB = mockMvc.perform(post("/api/v1/auth/login")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(loginB)))
                .andExpect(status().isOk())
                .andReturn();
        String tokenB = objectMapper.readTree(resLoginB.getResponse().getContentAsString()).get("token").asText();

        // Step 4: User B attempts to edit User A's post -> must be 403 Forbidden
        UpdatePostRequest unauthorizedEdit = new UpdatePostRequest();
        unauthorizedEdit.setText("User B sửa trộm bài viết");
        mockMvc.perform(patch("/api/v1/posts/" + postId)
                        .header("Authorization", "Bearer " + tokenB)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(unauthorizedEdit)))
                .andExpect(status().isForbidden());

        // Step 5: User B attempts to delete User A's post -> must be 403 Forbidden
        mockMvc.perform(delete("/api/v1/posts/" + postId)
                        .header("Authorization", "Bearer " + tokenB))
                .andExpect(status().isForbidden());

        // Step 6: User A edits their own post -> must succeed with 200 OK
        UpdatePostRequest authorizedEdit = new UpdatePostRequest();
        authorizedEdit.setText("Bài viết đã được User A chỉnh sửa thành công!");
        authorizedEdit.setLocationName("Đà Nẵng");
        authorizedEdit.setRemoveImage(false);

        mockMvc.perform(patch("/api/v1/posts/" + postId)
                        .header("Authorization", "Bearer " + tokenA)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(authorizedEdit)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.text").value("Bài viết đã được User A chỉnh sửa thành công!"))
                .andExpect(jsonPath("$.locationName").value("Đà Nẵng"))
                .andExpect(jsonPath("$.imageUrl").value("/uploads/initial.jpg")); // Kept existing image

        // Step 7: Verify updated post persists in database
        Post editedPost = postRepository.findById(postId).orElse(null);
        assertNotNull(editedPost);
        assertEquals("Bài viết đã được User A chỉnh sửa thành công!", editedPost.getText());
        assertEquals("Đà Nẵng", editedPost.getLocationName());
        assertEquals(PostVisibility.PUBLISHED, editedPost.getVisibility());

        // Step 8: User A deletes their own post -> must succeed with 204 No Content
        mockMvc.perform(delete("/api/v1/posts/" + postId)
                        .header("Authorization", "Bearer " + tokenA))
                .andExpect(status().isNoContent());

        // Step 9: Verify soft-delete status in database
        Post deletedPost = postRepository.findById(postId).orElse(null);
        assertNotNull(deletedPost);
        assertEquals(PostVisibility.DELETED, deletedPost.getVisibility());
        assertNotNull(deletedPost.getDeletedAt());

        // Step 10: Fetching deleted post by ID returns 404
        mockMvc.perform(get("/api/v1/posts/" + postId)
                        .header("Authorization", "Bearer " + tokenA))
                .andExpect(status().isNotFound());

        // Step 11: Attempting to edit a deleted post returns 404
        mockMvc.perform(patch("/api/v1/posts/" + postId)
                        .header("Authorization", "Bearer " + tokenA)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(authorizedEdit)))
                .andExpect(status().isNotFound());
    }
}

