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
import vn.cirvia.comments.dto.CreateCommentRequest;
import vn.cirvia.posts.dto.CreatePostRequest;
import vn.cirvia.posts.entity.Post;
import vn.cirvia.posts.repository.PostRepository;

import static org.junit.jupiter.api.Assertions.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

@SpringBootTest
@AutoConfigureMockMvc
@ActiveProfiles("test")
public class MultiUserInteractionFlowTest {

    @Autowired
    private MockMvc mockMvc;

    @Autowired
    private ObjectMapper objectMapper;

    @Autowired
    private PostRepository postRepository;

    @Test
    public void testCompleteMultiUserEndToEndFlow() throws Exception {
        // Step 1: Login with Account A (default seeded user)
        LoginRequest loginA = new LoginRequest("user@cirvia.vn", "User@Cirvia2026!");
        MvcResult resLoginA = mockMvc.perform(post("/api/v1/auth/login")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(loginA)))
                .andExpect(status().isOk())
                .andReturn();
        String tokenA = objectMapper.readTree(resLoginA.getResponse().getContentAsString()).get("token").asText();
        assertNotNull(tokenA);

        // Step 2: Create a text post
        CreatePostRequest textPostReq = new CreatePostRequest("Hôm nay thời tiết Đà Nẵng thật đẹp!", null, "Đà Nẵng");
        mockMvc.perform(post("/api/v1/posts")
                        .header("Authorization", "Bearer " + tokenA)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(textPostReq)))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.text").value("Hôm nay thời tiết Đà Nẵng thật đẹp!"));

        // Step 3: Create a post with one image
        CreatePostRequest imagePostReq = new CreatePostRequest(
                "Khám phá quán cà phê view hồ Tây siêu xinh.",
                "/uploads/cafe_tayho.jpg",
                "Quận Tây Hồ, Hà Nội"
        );
        MvcResult resImgPost = mockMvc.perform(post("/api/v1/posts")
                        .header("Authorization", "Bearer " + tokenA)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(imagePostReq)))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.imageUrl").value("/uploads/cafe_tayho.jpg"))
                .andReturn();
        long postAId = objectMapper.readTree(resImgPost.getResponse().getContentAsString()).get("id").asLong();

        // Step 4 & 5: Refresh the feed and confirm new post appears at the top
        mockMvc.perform(get("/api/v1/posts")
                        .header("Authorization", "Bearer " + tokenA))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.content[0].id").value(postAId))
                .andExpect(jsonPath("$.content[0].text").value("Khám phá quán cà phê view hồ Tây siêu xinh."));

        // Step 6: Like and unlike the post by Account A
        mockMvc.perform(post("/api/v1/posts/" + postAId + "/like")
                        .header("Authorization", "Bearer " + tokenA))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.liked").value(true))
                .andExpect(jsonPath("$.likeCount").value(1));

        mockMvc.perform(delete("/api/v1/posts/" + postAId + "/like")
                        .header("Authorization", "Bearer " + tokenA))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.liked").value(false))
                .andExpect(jsonPath("$.likeCount").value(0));

        // Step 7: Add a comment by Account A
        CreateCommentRequest commentReqA = new CreateCommentRequest("Cà phê ở đây rất thanh mát!", null);
        mockMvc.perform(post("/api/v1/posts/" + postAId + "/comments")
                        .header("Authorization", "Bearer " + tokenA)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(commentReqA)))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.author").value(true));

        // Step 8: Log out Account A
        mockMvc.perform(post("/api/v1/auth/logout")
                        .header("Authorization", "Bearer " + tokenA))
                .andExpect(status().isNoContent());

        // Step 9: Register & Login with Account B
        RegisterRequest registerB = new RegisterRequest("user_b@cirvia.vn", "UserB@Cirvia2026!", "Minh Thư");
        mockMvc.perform(post("/api/v1/auth/register")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(registerB)))
                .andExpect(status().isCreated());

        LoginRequest loginB = new LoginRequest("user_b@cirvia.vn", "UserB@Cirvia2026!");
        MvcResult resLoginB = mockMvc.perform(post("/api/v1/auth/login")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(loginB)))
                .andExpect(status().isOk())
                .andReturn();
        String tokenB = objectMapper.readTree(resLoginB.getResponse().getContentAsString()).get("token").asText();

        // Step 10: View Account A's post as Account B
        mockMvc.perform(get("/api/v1/posts/" + postAId)
                        .header("Authorization", "Bearer " + tokenB))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.id").value(postAId))
                .andExpect(jsonPath("$.isLiked").value(false));

        // Step 11: Like and comment on Account A's post as Account B
        mockMvc.perform(post("/api/v1/posts/" + postAId + "/like")
                        .header("Authorization", "Bearer " + tokenB))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.liked").value(true))
                .andExpect(jsonPath("$.likeCount").value(1));

        CreateCommentRequest commentReqB = new CreateCommentRequest("Quán này địa chỉ ở phố nào thế bạn?", null);
        mockMvc.perform(post("/api/v1/posts/" + postAId + "/comments")
                        .header("Authorization", "Bearer " + tokenB)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(commentReqB)))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.author").value(false)); // Account B is not post author

        // Step 12: Return to Account A (login again)
        MvcResult resReLoginA = mockMvc.perform(post("/api/v1/auth/login")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(loginA)))
                .andExpect(status().isOk())
                .andReturn();
        String freshTokenA = objectMapper.readTree(resReLoginA.getResponse().getContentAsString()).get("token").asText();

        // Step 13: Verify updated engagement counts (1 like from Account B, 2 comments total)
        mockMvc.perform(get("/api/v1/posts/" + postAId)
                        .header("Authorization", "Bearer " + freshTokenA))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.likeCount").value(1))
                .andExpect(jsonPath("$.commentCount").value(2))
                .andExpect(jsonPath("$.isLiked").value(false)); // Account A had unliked earlier

        // Step 14 & 15: Verify data persistence directly via repository
        Post persistedPost = postRepository.findById(postAId).orElse(null);
        assertNotNull(persistedPost);
        assertEquals("Khám phá quán cà phê view hồ Tây siêu xinh.", persistedPost.getText());
        assertEquals("/uploads/cafe_tayho.jpg", persistedPost.getImageUrl());
        assertEquals("Quận Tây Hồ, Hà Nội", persistedPost.getLocationName());
    }
}

