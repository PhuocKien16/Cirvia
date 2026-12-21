package vn.cirvia.comments;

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
import vn.cirvia.comments.dto.CreateCommentRequest;
import vn.cirvia.comments.entity.Comment;
import vn.cirvia.comments.repository.CommentRepository;
import vn.cirvia.posts.dto.CreatePostRequest;
import vn.cirvia.posts.entity.PostVisibility;

import static org.junit.jupiter.api.Assertions.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

// Keep authentication fixtures independent of password-reset suites sharing cirviatest.
@SpringBootTest(properties = "spring.datasource.url=jdbc:h2:mem:commentReplySecurity;DB_CLOSE_DELAY=-1;MODE=MySQL")
@AutoConfigureMockMvc
@ActiveProfiles("test")
public class CommentReplyDeleteSecurityTest {

    @Autowired
    private MockMvc mockMvc;

    @Autowired
    private ObjectMapper objectMapper;

    @Autowired
    private CommentRepository commentRepository;

    @Test
    public void testCommentReplyAndDeletionSecurityFlow() throws Exception {
        // Step 1: Login Account A (seeded: user@cirvia.vn)
        LoginRequest loginA = new LoginRequest("user@cirvia.vn", "User@Cirvia2026!");
        MvcResult resLoginA = mockMvc.perform(post("/api/v1/auth/login")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(loginA)))
                .andExpect(status().isOk())
                .andReturn();
        String tokenA = objectMapper.readTree(resLoginA.getResponse().getContentAsString()).get("token").asText();

        // Step 2: Account A creates a post
        CreatePostRequest postReq = new CreatePostRequest("Bài viết kiểm tra bình luận", null, "Hà Nội");
        MvcResult resPost = mockMvc.perform(post("/api/v1/posts")
                        .header("Authorization", "Bearer " + tokenA)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(postReq)))
                .andExpect(status().isCreated())
                .andReturn();
        long postId = objectMapper.readTree(resPost.getResponse().getContentAsString()).get("id").asLong();

        // Step 3: Account A creates a top-level comment
        CreateCommentRequest topCommentReq = new CreateCommentRequest("Bình luận gốc của User A", null);
        MvcResult resTopComment = mockMvc.perform(post("/api/v1/posts/" + postId + "/comments")
                        .header("Authorization", "Bearer " + tokenA)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(topCommentReq)))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.parentCommentId").doesNotExist())
                .andReturn();
        long topCommentId = objectMapper.readTree(resTopComment.getResponse().getContentAsString()).get("id").asLong();

        // Step 4: Register & Login Account B (user_comment_b@cirvia.vn)
        RegisterRequest regB = new RegisterRequest("user_comment_b@cirvia.vn", "UserB@Cirvia2026!", "User B");
        vn.cirvia.auth.RegistrationTestSupport.verified(mockMvc, objectMapper, regB);

        LoginRequest loginB = new LoginRequest("user_comment_b@cirvia.vn", "UserB@Cirvia2026!");
        MvcResult resLoginB = mockMvc.perform(post("/api/v1/auth/login")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(loginB)))
                .andExpect(status().isOk())
                .andReturn();
        String tokenB = objectMapper.readTree(resLoginB.getResponse().getContentAsString()).get("token").asText();

        // Step 5: User B replies to User A's top-level comment
        CreateCommentRequest replyReqB = new CreateCommentRequest("User B trả lời User A", topCommentId);
        MvcResult resReplyB = mockMvc.perform(post("/api/v1/posts/" + postId + "/comments")
                        .header("Authorization", "Bearer " + tokenB)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(replyReqB)))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.parentCommentId").value(topCommentId))
                .andReturn();
        long replyBId = objectMapper.readTree(resReplyB.getResponse().getContentAsString()).get("id").asLong();

        // Step 6: User A attempts to reply to User B's reply -> backend enforces 1-level limit (parent is flattened to topCommentId)
        CreateCommentRequest nestedReplyReq = new CreateCommentRequest("User A trả lời tiếp trong luồng", replyBId);
        mockMvc.perform(post("/api/v1/posts/" + postId + "/comments")
                        .header("Authorization", "Bearer " + tokenA)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(nestedReplyReq)))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.parentCommentId").value(topCommentId)); // Must be flattened to level 1 parent!

        // Step 7: User A attempts to delete User B's reply -> must be 403 Forbidden
        mockMvc.perform(delete("/api/v1/posts/" + postId + "/comments/" + replyBId)
                        .header("Authorization", "Bearer " + tokenA))
                .andExpect(status().isForbidden());

        // Step 8: User B deletes their own reply -> must succeed with 204 No Content
        mockMvc.perform(delete("/api/v1/posts/" + postId + "/comments/" + replyBId)
                        .header("Authorization", "Bearer " + tokenB))
                .andExpect(status().isNoContent());

        // Step 9: Verify reply is soft-deleted
        Comment deletedReply = commentRepository.findById(replyBId).orElse(null);
        assertNotNull(deletedReply);
        assertEquals(PostVisibility.DELETED, deletedReply.getVisibility());
        assertNotNull(deletedReply.getDeletedAt());

        // Step 10: Attempting to reply to a deleted comment fails with 400 Bad Request
        CreateCommentRequest replyToDeletedReq = new CreateCommentRequest("Trả lời bình luận đã bị xóa", replyBId);
        mockMvc.perform(post("/api/v1/posts/" + postId + "/comments")
                        .header("Authorization", "Bearer " + tokenA)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(replyToDeletedReq)))
                .andExpect(status().isBadRequest());

        // Step 11: User A deletes their top-level comment -> 204 No Content
        mockMvc.perform(delete("/api/v1/posts/" + postId + "/comments/" + topCommentId)
                        .header("Authorization", "Bearer " + tokenA))
                .andExpect(status().isNoContent());

        Comment deletedTopComment = commentRepository.findById(topCommentId).orElse(null);
        assertNotNull(deletedTopComment);
        assertEquals(PostVisibility.DELETED, deletedTopComment.getVisibility());
    }
}

