package vn.cirvia.posts;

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
import vn.cirvia.posts.dto.CreatePostRequest;
import vn.cirvia.posts.dto.UpdatePostRequest;

import static org.junit.jupiter.api.Assertions.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

@SpringBootTest
@AutoConfigureMockMvc
@ActiveProfiles("test")
public class MultiUserPermissionsConsistencyTest {

    @Autowired
    private MockMvc mockMvc;

    @Autowired
    private ObjectMapper objectMapper;

    @Test
    public void testCompleteMultiUserConsistencyAndPermissions() throws Exception {
        // Step 1: User A Login
        LoginRequest loginA = new LoginRequest("user@cirvia.vn", "User@Cirvia2026!");
        MvcResult resLoginA = mockMvc.perform(post("/api/v1/auth/login")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(loginA)))
                .andExpect(status().isOk())
                .andReturn();
        String tokenA = objectMapper.readTree(resLoginA.getResponse().getContentAsString()).get("token").asText();

        // Step 2: User A creates a post
        CreatePostRequest postReq = new CreatePostRequest("Bài viết ban đầu của User A", null, "Đà Nẵng");
        MvcResult resPost = mockMvc.perform(post("/api/v1/posts")
                        .header("Authorization", "Bearer " + tokenA)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(postReq)))
                .andExpect(status().isCreated())
                .andReturn();
        long postId = objectMapper.readTree(resPost.getResponse().getContentAsString()).get("id").asLong();

        // Step 3: User A edits the post
        UpdatePostRequest editReq = new UpdatePostRequest();
        editReq.setText("Bài viết của User A sau khi chỉnh sửa");
        editReq.setLocationName("Hội An");
        mockMvc.perform(patch("/api/v1/posts/" + postId)
                        .header("Authorization", "Bearer " + tokenA)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(editReq)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.text").value("Bài viết của User A sau khi chỉnh sửa"))
                .andExpect(jsonPath("$.locationName").value("Hội An"));

        // Step 4: User A adds a comment
        CreateCommentRequest commentReqA = new CreateCommentRequest("Bình luận thứ nhất của User A", null);
        MvcResult resCommentA = mockMvc.perform(post("/api/v1/posts/" + postId + "/comments")
                        .header("Authorization", "Bearer " + tokenA)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(commentReqA)))
                .andExpect(status().isCreated())
                .andReturn();
        long commentAId = objectMapper.readTree(resCommentA.getResponse().getContentAsString()).get("id").asLong();

        // Step 5: User B registers & logs in
        RegisterRequest regB = new RegisterRequest("multi_user_b@cirvia.vn", "UserB@Cirvia2026!", "User B Tester");
        mockMvc.perform(post("/api/v1/auth/register")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(regB)))
                .andExpect(status().isCreated());

        LoginRequest loginB = new LoginRequest("multi_user_b@cirvia.vn", "UserB@Cirvia2026!");
        MvcResult resLoginB = mockMvc.perform(post("/api/v1/auth/login")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(loginB)))
                .andExpect(status().isOk())
                .andReturn();
        String tokenB = objectMapper.readTree(resLoginB.getResponse().getContentAsString()).get("token").asText();

        // Step 6: User B views Post 1 -> sees updated text, likeCount = 0, isLiked = false
        mockMvc.perform(get("/api/v1/posts/" + postId)
                        .header("Authorization", "Bearer " + tokenB))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.text").value("Bài viết của User A sau khi chỉnh sửa"))
                .andExpect(jsonPath("$.likeCount").value(0))
                .andExpect(jsonPath("$.commentCount").value(1))
                .andExpect(jsonPath("$.isLiked").value(false));

        // Step 7: User B likes Post 1
        mockMvc.perform(post("/api/v1/posts/" + postId + "/like")
                        .header("Authorization", "Bearer " + tokenB))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.liked").value(true))
                .andExpect(jsonPath("$.likeCount").value(1));

        // Step 8: User B adds a comment and replies to User A's comment
        CreateCommentRequest commentReqB = new CreateCommentRequest("Bình luận của User B", null);
        mockMvc.perform(post("/api/v1/posts/" + postId + "/comments")
                        .header("Authorization", "Bearer " + tokenB)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(commentReqB)))
                .andExpect(status().isCreated());

        CreateCommentRequest replyReqB = new CreateCommentRequest("User B trả lời bình luận của User A", commentAId);
        MvcResult resReplyB = mockMvc.perform(post("/api/v1/posts/" + postId + "/comments")
                        .header("Authorization", "Bearer " + tokenB)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(replyReqB)))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.parentCommentId").value(commentAId))
                .andReturn();
        long replyBId = objectMapper.readTree(resReplyB.getResponse().getContentAsString()).get("id").asLong();

        // Step 9: User B attempts unauthorized operations
        // 9a. User B tries to edit User A's post -> 403 Forbidden
        mockMvc.perform(patch("/api/v1/posts/" + postId)
                        .header("Authorization", "Bearer " + tokenB)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(editReq)))
                .andExpect(status().isForbidden());

        // 9b. User B tries to delete User A's post -> 403 Forbidden
        mockMvc.perform(delete("/api/v1/posts/" + postId)
                        .header("Authorization", "Bearer " + tokenB))
                .andExpect(status().isForbidden());

        // 9c. User B tries to delete User A's comment -> 403 Forbidden
        mockMvc.perform(delete("/api/v1/posts/" + postId + "/comments/" + commentAId)
                        .header("Authorization", "Bearer " + tokenB))
                .andExpect(status().isForbidden());

        // 9d. User A tries to delete User B's reply -> 403 Forbidden
        mockMvc.perform(delete("/api/v1/posts/" + postId + "/comments/" + replyBId)
                        .header("Authorization", "Bearer " + tokenA))
                .andExpect(status().isForbidden());

        // Step 10: User A views post detail -> likeCount = 1, commentCount = 3, isLiked = false for User A
        mockMvc.perform(get("/api/v1/posts/" + postId)
                        .header("Authorization", "Bearer " + tokenA))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.likeCount").value(1))
                .andExpect(jsonPath("$.commentCount").value(3))
                .andExpect(jsonPath("$.isLiked").value(false));

        // Step 11: User A deletes their post
        mockMvc.perform(delete("/api/v1/posts/" + postId)
                        .header("Authorization", "Bearer " + tokenA))
                .andExpect(status().isNoContent());

        // Step 12: Deleted post is no longer accessible
        mockMvc.perform(get("/api/v1/posts/" + postId)
                        .header("Authorization", "Bearer " + tokenB))
                .andExpect(status().isNotFound());

        // Step 13: Unauthenticated request rejected
        mockMvc.perform(patch("/api/v1/posts/" + postId)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(editReq)))
                .andExpect(status().isForbidden()); // Filter returns 403 / 401 when unauthenticated
    }
}

