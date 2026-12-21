package vn.cirvia.community;

import com.fasterxml.jackson.databind.ObjectMapper;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.http.MediaType;
import org.springframework.mock.web.MockMultipartFile;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.MvcResult;
import vn.cirvia.auth.dto.LoginRequest;
import vn.cirvia.auth.dto.RegisterRequest;
import vn.cirvia.comments.dto.CreateCommentRequest;
import vn.cirvia.comments.entity.Comment;
import vn.cirvia.comments.repository.CommentRepository;
import vn.cirvia.posts.dto.CreatePostRequest;
import vn.cirvia.posts.dto.UpdatePostRequest;
import vn.cirvia.posts.entity.Post;
import vn.cirvia.posts.entity.PostVisibility;
import vn.cirvia.posts.repository.PostRepository;
import vn.cirvia.reports.dto.CreateReportRequest;
import vn.cirvia.reports.entity.Report;
import vn.cirvia.reports.entity.ReportReason;
import vn.cirvia.reports.entity.ReportState;
import vn.cirvia.reports.entity.ReportTargetType;
import vn.cirvia.reports.repository.ReportRepository;

import java.util.UUID;

import static org.junit.jupiter.api.Assertions.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

@SpringBootTest
@AutoConfigureMockMvc
@ActiveProfiles("test")
public class CommunityModuleEndToEndIntegrationTest {

    @Autowired
    private MockMvc mockMvc;

    @Autowired
    private ObjectMapper objectMapper;

    @Autowired
    private PostRepository postRepository;

    @Autowired
    private CommentRepository commentRepository;

    @Autowired
    private ReportRepository reportRepository;

    @Test
    @DisplayName("Task 05: Verify 19-Step Multi-User Community Integration Flow")
    public void testFull19StepCommunityFlow() throws Exception {
        // =========================================================================
        // Step 1: User A logs in
        // =========================================================================
        LoginRequest loginA = new LoginRequest("user@cirvia.vn", "User@Cirvia2026!");
        MvcResult resLoginA = mockMvc.perform(post("/api/v1/auth/login")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(loginA)))
                .andExpect(status().isOk())
                .andReturn();
        String tokenA = objectMapper.readTree(resLoginA.getResponse().getContentAsString()).get("token").asText();
        assertNotNull(tokenA, "Token for User A must not be null");

        // =========================================================================
        // Step 2: User A creates a post
        // =========================================================================
        CreatePostRequest postCreateReq = new CreatePostRequest(
                "Nội dung bài viết ban đầu của User A",
                null,
                "Hà Nội"
        );
        MvcResult resCreatePost = mockMvc.perform(post("/api/v1/posts")
                        .header("Authorization", "Bearer " + tokenA)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(postCreateReq)))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.id").isNumber())
                .andExpect(jsonPath("$.text").value("Nội dung bài viết ban đầu của User A"))
                .andExpect(jsonPath("$.locationName").value("Hà Nội"))
                .andReturn();
        long postId = objectMapper.readTree(resCreatePost.getResponse().getContentAsString()).get("id").asLong();

        // =========================================================================
        // Step 3: User A edits the post
        // =========================================================================
        UpdatePostRequest editReq = new UpdatePostRequest();
        editReq.setText("Nội dung bài viết đã được User A chỉnh sửa thành công!");
        editReq.setLocationName("Đà Nẵng");
        editReq.setRemoveImage(false);

        mockMvc.perform(patch("/api/v1/posts/" + postId)
                        .header("Authorization", "Bearer " + tokenA)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(editReq)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.text").value("Nội dung bài viết đã được User A chỉnh sửa thành công!"))
                .andExpect(jsonPath("$.locationName").value("Đà Nẵng"));

        // =========================================================================
        // Step 4: User A uploads one image and updates post
        // =========================================================================
        var pngOutput = new java.io.ByteArrayOutputStream();
        javax.imageio.ImageIO.write(new java.awt.image.BufferedImage(2, 2, java.awt.image.BufferedImage.TYPE_INT_RGB), "png", pngOutput);
        MockMultipartFile imageFile = new MockMultipartFile(
                "file",
                "community_photo.png",
                "image/png",
                pngOutput.toByteArray()
        );

        MvcResult resUpload = mockMvc.perform(multipart("/api/v1/media/upload")
                        .file(imageFile)
                        .header("Authorization", "Bearer " + tokenA))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.url").isString())
                .andReturn();
        String uploadedUrl = objectMapper.readTree(resUpload.getResponse().getContentAsString()).get("url").asText();
        new java.io.File("." + uploadedUrl).deleteOnExit();
        assertNotNull(uploadedUrl);
        assertTrue(uploadedUrl.startsWith("/uploads/"));

        // Attach image to the post
        UpdatePostRequest addImageReq = new UpdatePostRequest();
        addImageReq.setText("Nội dung bài viết đã được User A chỉnh sửa thành công!");
        addImageReq.setImageUrl(uploadedUrl);
        addImageReq.setLocationName("Đà Nẵng");
        addImageReq.setRemoveImage(false);

        mockMvc.perform(patch("/api/v1/posts/" + postId)
                        .header("Authorization", "Bearer " + tokenA)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(addImageReq)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.imageUrl").value(uploadedUrl));

        // =========================================================================
        // Step 5: User B registers and logs in
        // =========================================================================
        String emailB = "user_b_" + UUID.randomUUID().toString().substring(0, 8) + "@cirvia.vn";
        RegisterRequest registerB = new RegisterRequest(emailB, "UserB@Cirvia2026!", "User B Tester");
        vn.cirvia.auth.RegistrationTestSupport.verified(mockMvc, objectMapper, registerB);

        LoginRequest loginB = new LoginRequest(emailB, "UserB@Cirvia2026!");
        MvcResult resLoginB = mockMvc.perform(post("/api/v1/auth/login")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(loginB)))
                .andExpect(status().isOk())
                .andReturn();
        String tokenB = objectMapper.readTree(resLoginB.getResponse().getContentAsString()).get("token").asText();
        assertNotNull(tokenB);

        // =========================================================================
        // Step 6: User B views the post
        // =========================================================================
        mockMvc.perform(get("/api/v1/posts/" + postId)
                        .header("Authorization", "Bearer " + tokenB))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.id").value(postId))
                .andExpect(jsonPath("$.text").value("Nội dung bài viết đã được User A chỉnh sửa thành công!"))
                .andExpect(jsonPath("$.imageUrl").value(uploadedUrl))
                .andExpect(jsonPath("$.likeCount").value(0))
                .andExpect(jsonPath("$.isLiked").value(false));

        // =========================================================================
        // Step 7: User B likes the post
        // =========================================================================
        mockMvc.perform(post("/api/v1/posts/" + postId + "/like")
                        .header("Authorization", "Bearer " + tokenB))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.liked").value(true))
                .andExpect(jsonPath("$.likeCount").value(1));

        // =========================================================================
        // Step 8: User B comments on the post
        // =========================================================================
        CreateCommentRequest commentReqB = new CreateCommentRequest("Bình luận của User B về ảnh này!", null);
        MvcResult resCommentB = mockMvc.perform(post("/api/v1/posts/" + postId + "/comments")
                        .header("Authorization", "Bearer " + tokenB)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(commentReqB)))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.id").isNumber())
                .andExpect(jsonPath("$.text").value("Bình luận của User B về ảnh này!"))
                .andReturn();
        long commentBId = objectMapper.readTree(resCommentB.getResponse().getContentAsString()).get("id").asLong();

        // =========================================================================
        // Step 9: User A replies to User B's comment
        // =========================================================================
        CreateCommentRequest replyReqA = new CreateCommentRequest("Cảm ơn bạn User B đã quan tâm!", commentBId);
        MvcResult resReplyA = mockMvc.perform(post("/api/v1/posts/" + postId + "/comments")
                        .header("Authorization", "Bearer " + tokenA)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(replyReqA)))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.id").isNumber())
                .andExpect(jsonPath("$.parentCommentId").value(commentBId))
                .andExpect(jsonPath("$.text").value("Cảm ơn bạn User B đã quan tâm!"))
                .andReturn();
        long replyAId = objectMapper.readTree(resReplyA.getResponse().getContentAsString()).get("id").asLong();

        // =========================================================================
        // Step 10: User B deletes their own comment or reply
        // =========================================================================
        mockMvc.perform(delete("/api/v1/posts/" + postId + "/comments/" + commentBId)
                        .header("Authorization", "Bearer " + tokenB))
                .andExpect(status().isNoContent());

        // Verify comment is soft-deleted
        Comment deletedCommentB = commentRepository.findById(commentBId).orElse(null);
        assertNotNull(deletedCommentB);
        assertEquals(PostVisibility.DELETED, deletedCommentB.getVisibility());

        // Verify direct reply was also cascade soft-deleted
        Comment deletedReplyA = commentRepository.findById(replyAId).orElse(null);
        assertNotNull(deletedReplyA);
        assertEquals(PostVisibility.DELETED, deletedReplyA.getVisibility());

        // =========================================================================
        // Step 11: User B reports the post
        // =========================================================================
        CreateReportRequest reportReq = new CreateReportRequest(
                ReportTargetType.POST,
                postId,
                ReportReason.INAPPROPRIATE,
                "Ảnh cần được kiểm duyệt nội dung an toàn."
        );
        MvcResult resReport = mockMvc.perform(post("/api/v1/reports")
                        .header("Authorization", "Bearer " + tokenB)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(reportReq)))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.id").isNumber())
                .andExpect(jsonPath("$.targetType").value("POST"))
                .andExpect(jsonPath("$.targetId").value(postId))
                .andExpect(jsonPath("$.state").value("PENDING"))
                .andReturn();
        long reportId = objectMapper.readTree(resReport.getResponse().getContentAsString()).get("id").asLong();

        // =========================================================================
        // Step 12: Verify the report is persisted
        // =========================================================================
        Report persistedReport = reportRepository.findById(reportId).orElse(null);
        assertNotNull(persistedReport, "Report must be persisted in database");
        assertEquals(ReportState.PENDING, persistedReport.getState());
        assertEquals(ReportReason.INAPPROPRIATE, persistedReport.getReason());
        assertEquals(postId, persistedReport.getPost().getId());

        // Also verify via Admin reports endpoint
        LoginRequest loginAdmin = new LoginRequest("admin@cirvia.vn", "Admin@Cirvia2026!");
        MvcResult resAdminLogin = mockMvc.perform(post("/api/v1/auth/login")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(loginAdmin)))
                .andExpect(status().isOk())
                .andReturn();
        String tokenAdmin = objectMapper.readTree(resAdminLogin.getResponse().getContentAsString()).get("token").asText();

        mockMvc.perform(get("/api/v1/admin/reports")
                        .header("Authorization", "Bearer " + tokenAdmin))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.content").isArray())
                .andExpect(jsonPath("$.totalElements").isNumber());

        // =========================================================================
        // Step 13: User B attempts unauthorized editing
        // =========================================================================
        UpdatePostRequest unauthorizedEdit = new UpdatePostRequest();
        unauthorizedEdit.setText("User B cố tình can thiệp bài viết của User A");
        mockMvc.perform(patch("/api/v1/posts/" + postId)
                        .header("Authorization", "Bearer " + tokenB)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(unauthorizedEdit)))
                .andExpect(status().isForbidden());

        // =========================================================================
        // Step 14: User B attempts unauthorized deletion
        // =========================================================================
        mockMvc.perform(delete("/api/v1/posts/" + postId)
                        .header("Authorization", "Bearer " + tokenB))
                .andExpect(status().isForbidden());

        // =========================================================================
        // Step 15: Verify both unauthorized operations are rejected
        // =========================================================================
        Post stillIntactPost = postRepository.findById(postId).orElse(null);
        assertNotNull(stillIntactPost);
        assertEquals(PostVisibility.PUBLISHED, stillIntactPost.getVisibility());
        assertEquals("Nội dung bài viết đã được User A chỉnh sửa thành công!", stillIntactPost.getText());

        // =========================================================================
        // Step 16: User A deletes the post
        // =========================================================================
        mockMvc.perform(delete("/api/v1/posts/" + postId)
                        .header("Authorization", "Bearer " + tokenA))
                .andExpect(status().isNoContent());

        // =========================================================================
        // Step 17: Verify the post disappears from normal feeds
        // =========================================================================
        // Feed does not show deleted post
        MvcResult feedRes = mockMvc.perform(get("/api/v1/posts")
                        .header("Authorization", "Bearer " + tokenB))
                .andExpect(status().isOk())
                .andReturn();
        String feedContent = feedRes.getResponse().getContentAsString();
        assertFalse(feedContent.contains("\"id\":" + postId), "Feed must not contain deleted post");

        // Direct fetch returns 404
        mockMvc.perform(get("/api/v1/posts/" + postId)
                        .header("Authorization", "Bearer " + tokenB))
                .andExpect(status().isNotFound());

        // =========================================================================
        // Step 18 & 19: Verify data persistence & consistency
        // =========================================================================
        Post finalPost = postRepository.findById(postId).orElse(null);
        assertNotNull(finalPost, "Post record must still exist in DB (soft-delete)");
        assertEquals(PostVisibility.DELETED, finalPost.getVisibility());
        assertNotNull(finalPost.getDeletedAt(), "Soft-delete timestamp must be recorded");

        // Verify report record is PRESERVED (audit integrity preserved under RESTRICT foreign key)
        Report finalReport = reportRepository.findById(reportId).orElse(null);
        assertNotNull(finalReport, "Report must be preserved even after post soft deletion");
        assertEquals(postId, finalReport.getPost().getId());
        assertEquals(ReportState.PENDING, finalReport.getState());
    }
}

