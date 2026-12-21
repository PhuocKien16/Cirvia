package vn.cirvia.reports;

import com.fasterxml.jackson.databind.*;
import java.time.Instant;
import java.util.*;
import org.junit.jupiter.api.*;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.*;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.http.MediaType;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.servlet.MockMvc;
import vn.cirvia.comments.entity.Comment;
import vn.cirvia.comments.repository.CommentRepository;
import vn.cirvia.posts.entity.*;
import vn.cirvia.posts.repository.PostRepository;
import vn.cirvia.reports.entity.*;
import vn.cirvia.reports.repository.ReportRepository;
import vn.cirvia.users.entity.*;
import vn.cirvia.users.repository.UserRepository;
import static org.junit.jupiter.api.Assertions.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

@SpringBootTest(properties="spring.datasource.url=jdbc:h2:mem:t319ReportPrivacy;DB_CLOSE_DELAY=-1;MODE=MySQL")
@AutoConfigureMockMvc(print=MockMvcPrint.NONE) @ActiveProfiles("test")
class T319ReportPrivacyIntegrationTest {
    @Autowired MockMvc mvc;@Autowired ObjectMapper json;@Autowired PostRepository posts;
    @Autowired CommentRepository comments;@Autowired ReportRepository reports;@Autowired UserRepository users;
    String admin,user;User author,reporter;
    @BeforeEach void setup()throws Exception {
        admin=login("admin@cirvia.vn","Admin@Cirvia2026!");user=login("user@cirvia.vn","User@Cirvia2026!");
        reporter=users.findByEmail("user@cirvia.vn").orElseThrow();author=users.saveAndFlush(new User(UUID.randomUUID()+"@fixture.invalid","unused-test-hash","T319 fixture",UserRole.USER));
    }
    String login(String email,String password)throws Exception {return json.readTree(mvc.perform(post("/api/v1/auth/login").contentType(MediaType.APPLICATION_JSON).content(json.writeValueAsBytes(Map.of("email",email,"password",password))))
            .andExpect(status().isOk()).andReturn().getResponse().getContentAsByteArray()).path("token").asText();}
    Post article(){return posts.saveAndFlush(new Post(author,"T319 nguồn tổng hợp cần bảo vệ",null,null));}
    Report report(Post p,Comment c){return reports.saveAndFlush(new Report(reporter,c==null?ReportTargetType.POST:ReportTargetType.COMMENT,c==null?p:null,c,ReportReason.OTHER,null));}
    JsonNode detail(long id)throws Exception{return json.readTree(mvc.perform(get("/api/v1/admin/reports/"+id).header("Authorization","Bearer "+admin)).andExpect(status().isOk()).andReturn().getResponse().getContentAsByteArray());}
    void masked(Report report)throws Exception {
        var detail=detail(report.getId());assertTrue(detail.path("targetText").isNull());assertTrue(detail.at("/report/targetSnippet").isNull());
        var list=json.readTree(mvc.perform(get("/api/v1/admin/reports?size=50").header("Authorization","Bearer "+admin)).andExpect(status().isOk()).andReturn().getResponse().getContentAsByteArray());
        boolean found=false;for(var row:list.path("content"))if(row.path("id").asLong()==report.getId()){assertTrue(row.path("targetSnippet").isNull());found=true;}assertTrue(found);
        mvc.perform(patch("/api/v1/admin/reports/"+report.getId()+"/review").header("Authorization","Bearer "+admin).contentType(MediaType.APPLICATION_JSON).content("{\"expectedState\":\"PENDING\",\"state\":\"REVIEWED\"}"))
                .andExpect(status().isOk()).andExpect(jsonPath("$.report.targetSnippet").isEmpty()).andExpect(jsonPath("$.targetText").isEmpty());
    }
    void reportUnavailable(String type,long id)throws Exception {
        long before=reports.count();String source=type.equals("POST")?posts.findById(id).orElseThrow().getText():comments.findById(id).orElseThrow().getText();
        var response=mvc.perform(post("/api/v1/reports").header("Authorization","Bearer "+user).contentType(MediaType.APPLICATION_JSON).content(json.writeValueAsBytes(Map.of("targetType",type,"targetId",id,"reason","OTHER"))))
                .andExpect(status().isNotFound()).andReturn().getResponse();
        assertFalse(response.getContentAsString().contains(source));assertEquals(before,reports.count());
    }
    @Test void deletedPostMasksDetailListAndReviewSnippet()throws Exception {var p=article();var r=report(p,null);p.setVisibility(PostVisibility.DELETED);p.setDeletedAt(Instant.now());posts.saveAndFlush(p);masked(r);}
    @Test void deletionTimestampAloneCannotLeakPostSnippet()throws Exception {var p=article();var r=report(p,null);p.setDeletedAt(Instant.now());posts.saveAndFlush(p);masked(r);}
    @Test void deletedCommentMasksEveryAdminProjection()throws Exception {var p=article();var c=comments.saveAndFlush(new Comment(p,author,"T319 bình luận đã xóa",null));var r=report(p,c);c.setVisibility(PostVisibility.DELETED);c.setDeletedAt(Instant.now());comments.saveAndFlush(c);masked(r);}
    @Test void deletedParentPostMasksCommentSnippet()throws Exception {var p=article();var c=comments.saveAndFlush(new Comment(p,author,"T319 bình luận dưới nguồn xóa",null));var r=report(p,c);p.setVisibility(PostVisibility.DELETED);p.setDeletedAt(Instant.now());posts.saveAndFlush(p);masked(r);}
    @Test void hiddenPostCannotBeProbedThroughReportCreation()throws Exception {var p=article();p.setVisibility(PostVisibility.HIDDEN);posts.saveAndFlush(p);reportUnavailable("POST",p.getId());}
    @Test void hiddenRootAndParentPostBlockReportsOfTheirReplies()throws Exception {
        var p=article();var root=comments.saveAndFlush(new Comment(p,author,"T319 root",null));var reply=comments.saveAndFlush(new Comment(p,author,"T319 reply",root));
        root.setVisibility(PostVisibility.HIDDEN);comments.saveAndFlush(root);reportUnavailable("COMMENT",root.getId());reportUnavailable("COMMENT",reply.getId());
        root.setVisibility(PostVisibility.PUBLISHED);comments.saveAndFlush(root);p.setVisibility(PostVisibility.HIDDEN);posts.saveAndFlush(p);reportUnavailable("COMMENT",reply.getId());
    }
    @Test void hiddenContextRemainsReadableOnlyInAdminReview()throws Exception {
        var p=article();var r=report(p,null);p.setVisibility(PostVisibility.HIDDEN);posts.saveAndFlush(p);var detail=detail(r.getId());
        assertEquals(p.getText(),detail.path("targetText").asText());assertEquals(p.getText(),detail.at("/report/targetSnippet").asText());
        mvc.perform(get("/api/v1/admin/reports/"+r.getId()).header("Authorization","Bearer "+user)).andExpect(status().isForbidden());
    }
    @Test void publicReportStillWorksAndDoesNotChangeVisibility()throws Exception {
        var p=article();mvc.perform(post("/api/v1/reports").header("Authorization","Bearer "+user).contentType(MediaType.APPLICATION_JSON).content(json.writeValueAsBytes(Map.of("targetType","POST","targetId",p.getId(),"reason","OTHER"))))
                .andExpect(status().isCreated()).andExpect(jsonPath("$.targetSnippet").value(p.getText()));
        assertEquals(PostVisibility.PUBLISHED,posts.findById(p.getId()).orElseThrow().getVisibility());
    }
    @Test void blockedSourceCanBeReportedWithoutReturningItsContent()throws Exception {
        var p=article();var c=comments.saveAndFlush(new Comment(p,author,"T319 blocked comment fixture",null));
        mvc.perform(post("/api/v1/users/"+author.getId()+"/block").header("Authorization","Bearer "+user)).andExpect(status().isOk());
        for(var target:List.of(Map.of("targetType","POST","targetId",p.getId(),"reason","OTHER"),Map.of("targetType","COMMENT","targetId",c.getId(),"reason","OTHER"))){
            var result=json.readTree(mvc.perform(post("/api/v1/reports").header("Authorization","Bearer "+user).contentType(MediaType.APPLICATION_JSON).content(json.writeValueAsBytes(target))).andExpect(status().isCreated()).andReturn().getResponse().getContentAsByteArray());
            assertTrue(result.path("targetSnippet").isNull());assertTrue(result.path("targetAuthorId").isNull());assertTrue(result.path("targetAuthorDisplayName").isNull());
        }
    }
}
