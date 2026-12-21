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
import vn.cirvia.comments.dto.CreateCommentRequest;
import vn.cirvia.posts.dto.CreatePostRequest;

import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

@SpringBootTest
@AutoConfigureMockMvc
@ActiveProfiles("test")
public class PostFlowTest {

    @Autowired
    private MockMvc mockMvc;

    @Autowired
    private ObjectMapper objectMapper;

    @Test
    public void testPostCreationFeedLikeAndCommentFlow() throws Exception {
        // 1. Login as default test user
        LoginRequest loginReq = new LoginRequest("user@cirvia.vn", "User@Cirvia2026!");
        MvcResult loginResult = mockMvc.perform(post("/api/v1/auth/login")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(loginReq)))
                .andExpect(status().isOk())
                .andReturn();

        JsonNode loginJson = objectMapper.readTree(loginResult.getResponse().getContentAsString());
        String token = loginJson.get("token").asText();

        // 2. Create a new post
        String uploadedImage = vn.cirvia.media.MediaTestSupport.upload(mockMvc, objectMapper, token);
        CreatePostRequest postReq = new CreatePostRequest(
                "Chiều hoàng hôn bên bờ biển Mỹ Khê thật bình yên.",
                uploadedImage,
                "Bãi biển Mỹ Khê"
        );
        MvcResult createPostResult = mockMvc.perform(post("/api/v1/posts")
                        .header("Authorization", "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(postReq)))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.id").isNumber())
                .andExpect(jsonPath("$.text").value("Chiều hoàng hôn bên bờ biển Mỹ Khê thật bình yên."))
                .andExpect(jsonPath("$.locationName").value("Bãi biển Mỹ Khê"))
                .andReturn();

        JsonNode postJson = objectMapper.readTree(createPostResult.getResponse().getContentAsString());
        long postId = postJson.get("id").asLong();

        // 3. Fetch Feed
        mockMvc.perform(get("/api/v1/posts")
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.content[0].id").value(postId))
                .andExpect(jsonPath("$.content[0].likeCount").value(0))
                .andExpect(jsonPath("$.content[0].isLiked").value(false));

        // 4. Like Post
        mockMvc.perform(post("/api/v1/posts/" + postId + "/like")
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.liked").value(true))
                .andExpect(jsonPath("$.likeCount").value(1));

        // 5. Add Comment
        CreateCommentRequest commentReq = new CreateCommentRequest("Bãi biển Đà Nẵng mùa này đẹp thật sự!", null);
        mockMvc.perform(post("/api/v1/posts/" + postId + "/comments")
                        .header("Authorization", "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(commentReq)))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.text").value("Bãi biển Đà Nẵng mùa này đẹp thật sự!"))
                .andExpect(jsonPath("$.author").value(true)); // User commented on their own post

        // 6. Get Comments list
        mockMvc.perform(get("/api/v1/posts/" + postId + "/comments")
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$[0].text").value("Bãi biển Đà Nẵng mùa này đẹp thật sự!"));

        // 7. Get Post detail
        mockMvc.perform(get("/api/v1/posts/" + postId)
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.likeCount").value(1))
                .andExpect(jsonPath("$.commentCount").value(1))
                .andExpect(jsonPath("$.isLiked").value(true));

        // 8. Unlike Post
        mockMvc.perform(delete("/api/v1/posts/" + postId + "/like")
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.liked").value(false))
                .andExpect(jsonPath("$.likeCount").value(0));
    }
}

