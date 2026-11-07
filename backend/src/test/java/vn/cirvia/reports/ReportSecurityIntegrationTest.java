package vn.cirvia.reports;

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
import vn.cirvia.reports.dto.CreateReportRequest;
import vn.cirvia.reports.entity.ReportReason;
import vn.cirvia.reports.entity.ReportTargetType;

import java.util.UUID;

import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@SpringBootTest
@AutoConfigureMockMvc
@ActiveProfiles("test")
public class ReportSecurityIntegrationTest {

    @Autowired
    private MockMvc mockMvc;

    @Autowired
    private ObjectMapper objectMapper;

    @Test
    public void testContentReportingAndAdminSecurityFlow() throws Exception {
        // 1. Login User A
        LoginRequest loginA = new LoginRequest("user@cirvia.vn", "User@Cirvia2026!");
        MvcResult resLoginA = mockMvc.perform(post("/api/v1/auth/login")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(loginA)))
                .andExpect(status().isOk())
                .andReturn();
        String tokenA = objectMapper.readTree(resLoginA.getResponse().getContentAsString()).get("token").asText();

        // 2. Register & Login User B
        String userBEmail = "reporter_" + UUID.randomUUID().toString().substring(0, 8) + "@cirvia.vn";
        RegisterRequest registerB = new RegisterRequest(userBEmail, "Password123!", "Reporter B");
        mockMvc.perform(post("/api/v1/auth/register")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(registerB)))
                .andExpect(status().isCreated());

        LoginRequest loginB = new LoginRequest(userBEmail, "Password123!");
        MvcResult resLoginB = mockMvc.perform(post("/api/v1/auth/login")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(loginB)))
                .andExpect(status().isOk())
                .andReturn();
        String tokenB = objectMapper.readTree(resLoginB.getResponse().getContentAsString()).get("token").asText();

        // 3. Login Admin
        LoginRequest loginAdmin = new LoginRequest("admin@cirvia.vn", "Admin@Cirvia2026!");
        MvcResult resLoginAdmin = mockMvc.perform(post("/api/v1/auth/login")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(loginAdmin)))
                .andExpect(status().isOk())
                .andReturn();
        String tokenAdmin = objectMapper.readTree(resLoginAdmin.getResponse().getContentAsString()).get("token").asText();

        // 4. User A creates a post
        CreatePostRequest postReq = new CreatePostRequest("Bài viết cần kiểm tra báo cáo", null, "Đà Nẵng");
        MvcResult resPost = mockMvc.perform(post("/api/v1/posts")
                        .header("Authorization", "Bearer " + tokenA)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(postReq)))
                .andExpect(status().isCreated())
                .andReturn();
        long postId = objectMapper.readTree(resPost.getResponse().getContentAsString()).get("id").asLong();

        // 5. User A creates a comment
        CreateCommentRequest commentReq = new CreateCommentRequest("Bình luận cần kiểm tra báo cáo", null);
        MvcResult resComment = mockMvc.perform(post("/api/v1/posts/" + postId + "/comments")
                        .header("Authorization", "Bearer " + tokenA)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(commentReq)))
                .andExpect(status().isCreated())
                .andReturn();
        long commentId = objectMapper.readTree(resComment.getResponse().getContentAsString()).get("id").asLong();

        // 6. User A tries to report their own post -> Expect 400 Bad Request
        CreateReportRequest selfReportPostReq = new CreateReportRequest(
                ReportTargetType.POST,
                postId,
                ReportReason.SPAM,
                "Tự báo cáo bài của mình"
        );
        mockMvc.perform(post("/api/v1/reports")
                        .header("Authorization", "Bearer " + tokenA)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(selfReportPostReq)))
                .andExpect(status().isBadRequest());

        // 7. User A tries to report their own comment -> Expect 400 Bad Request
        CreateReportRequest selfReportCommentReq = new CreateReportRequest(
                ReportTargetType.COMMENT,
                commentId,
                ReportReason.HARASSMENT,
                "Tự báo cáo comment của mình"
        );
        mockMvc.perform(post("/api/v1/reports")
                        .header("Authorization", "Bearer " + tokenA)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(selfReportCommentReq)))
                .andExpect(status().isBadRequest());

        // 8. User B reports User A's post -> Expect 201 Created
        CreateReportRequest reportPostReq = new CreateReportRequest(
                ReportTargetType.POST,
                postId,
                ReportReason.INAPPROPRIATE,
                "Nội dung không phù hợp quy tắc cộng đồng"
        );
        mockMvc.perform(post("/api/v1/reports")
                        .header("Authorization", "Bearer " + tokenB)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(reportPostReq)))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.id").isNumber())
                .andExpect(jsonPath("$.targetType").value("POST"))
                .andExpect(jsonPath("$.targetId").value(postId))
                .andExpect(jsonPath("$.reason").value("INAPPROPRIATE"))
                .andExpect(jsonPath("$.state").value("PENDING"));

        // 9. User B reports User A's post again while PENDING -> Expect 409 Conflict
        mockMvc.perform(post("/api/v1/reports")
                        .header("Authorization", "Bearer " + tokenB)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(reportPostReq)))
                .andExpect(status().isConflict());

        // 10. User B reports User A's comment -> Expect 201 Created
        CreateReportRequest reportCommentReq = new CreateReportRequest(
                ReportTargetType.COMMENT,
                commentId,
                ReportReason.HARASSMENT,
                "Bình luận có tính xúc phạm"
        );
        mockMvc.perform(post("/api/v1/reports")
                        .header("Authorization", "Bearer " + tokenB)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(reportCommentReq)))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.id").isNumber())
                .andExpect(jsonPath("$.targetType").value("COMMENT"))
                .andExpect(jsonPath("$.targetId").value(commentId))
                .andExpect(jsonPath("$.reason").value("HARASSMENT"))
                .andExpect(jsonPath("$.state").value("PENDING"));

        // 11. User B reports User A's comment again while PENDING -> Expect 409 Conflict
        mockMvc.perform(post("/api/v1/reports")
                        .header("Authorization", "Bearer " + tokenB)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(reportCommentReq)))
                .andExpect(status().isConflict());

        // 12. Report non-existent target -> Expect 404 Not Found
        CreateReportRequest notFoundReport = new CreateReportRequest(
                ReportTargetType.POST,
                99999999L,
                ReportReason.SPAM,
                "Không tồn tại"
        );
        mockMvc.perform(post("/api/v1/reports")
                        .header("Authorization", "Bearer " + tokenB)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(notFoundReport)))
                .andExpect(status().isNotFound());

        // 13. Unauthenticated request -> Expect 401 Unauthorized / 403 Forbidden
        mockMvc.perform(post("/api/v1/reports")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(reportPostReq)))
                .andExpect(status().isForbidden());

        // 14. Regular USER attempts to access Admin Reports API -> Expect 403 Forbidden
        mockMvc.perform(get("/api/v1/admin/reports")
                        .header("Authorization", "Bearer " + tokenB))
                .andExpect(status().isForbidden());

        // 15. ADMIN accesses Admin Reports API -> Expect 200 OK with reports
        mockMvc.perform(get("/api/v1/admin/reports")
                        .header("Authorization", "Bearer " + tokenAdmin))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.content").isArray())
                .andExpect(jsonPath("$.totalElements").isNumber());

        // 16. ADMIN filters reports by state PENDING -> Expect 200 OK
        mockMvc.perform(get("/api/v1/admin/reports?state=PENDING")
                        .header("Authorization", "Bearer " + tokenAdmin))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.content").isArray());
    }
}

