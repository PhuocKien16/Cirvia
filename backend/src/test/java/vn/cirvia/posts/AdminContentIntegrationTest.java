package vn.cirvia.posts;

import com.fasterxml.jackson.databind.*;
import java.util.*;
import org.junit.jupiter.api.*;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.autoconfigure.web.servlet.MockMvcPrint;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.http.MediaType;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.servlet.*;
import vn.cirvia.comments.entity.Comment;
import vn.cirvia.comments.repository.CommentRepository;
import vn.cirvia.posts.entity.*;
import vn.cirvia.posts.repository.*;
import vn.cirvia.users.entity.User;
import vn.cirvia.users.repository.UserRepository;
import static org.junit.jupiter.api.Assertions.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

@SpringBootTest
@AutoConfigureMockMvc(print = MockMvcPrint.NONE)
@ActiveProfiles("test")
class AdminContentIntegrationTest {
    @Autowired MockMvc mvc;
    @Autowired ObjectMapper json;
    @Autowired PostRepository posts;
    @Autowired CommentRepository comments;
    @Autowired PostMediaRepository media;
    @Autowired UserRepository users;
    String admin, user;
    User author;
    String marker;
    @BeforeEach void setup() throws Exception {
        admin = login("admin@cirvia.vn", "Admin@Cirvia2026!");
        user = login("user@cirvia.vn", "User@Cirvia2026!");
        author = users.findByEmail("user@cirvia.vn").orElseThrow();
        marker = "T23-" + UUID.randomUUID();
    }
    String login(String email, String password) throws Exception {
        return body(mvc.perform(post("/api/v1/auth/login").contentType(MediaType.APPLICATION_JSON)
                .content(json.writeValueAsString(Map.of("email", email, "password", password))))
                .andExpect(status().isOk())).get("token").asText();
    }
    JsonNode body(ResultActions action) throws Exception { return json.readTree(action.andReturn().getResponse().getContentAsString()); }
    Post article(String text, PostVisibility visibility) {
        Post p = new Post(author, marker + " " + text, "/uploads/legacy-t23.png", null);
        p.setVisibility(visibility); return posts.saveAndFlush(p);
    }
    Comment comment(Post p, String text, Comment parent) { return comments.saveAndFlush(new Comment(p, author, marker + " " + text, parent)); }
    ResultActions getAdmin(String path) throws Exception { return mvc.perform(get(path).header("Authorization", "Bearer " + admin)); }
    ResultActions deleteAdmin(String path) throws Exception { return mvc.perform(delete(path).header("Authorization", "Bearer " + admin)); }
    String commentPath(Post p, Comment c) { return "/api/v1/admin/posts/" + p.getId() + "/comments/" + c.getId(); }

    @Test void allFiveRoutesRejectUserAndAnonymous() throws Exception {
        Post p = article("protected", PostVisibility.PUBLISHED); Comment c = comment(p, "protected", null);
        for (String path : List.of("/api/v1/admin/posts", "/api/v1/admin/posts/" + p.getId(), "/api/v1/admin/comments")) {
            mvc.perform(get(path)).andExpect(status().isForbidden());
            mvc.perform(get(path).header("Authorization", "Bearer " + user)).andExpect(status().isForbidden());
        }
        for (String path : List.of("/api/v1/admin/posts/" + p.getId(), commentPath(p,c))) {
            mvc.perform(delete(path)).andExpect(status().isForbidden());
            mvc.perform(delete(path).header("Authorization", "Bearer " + user)).andExpect(status().isForbidden());
        }
        assertEquals(PostVisibility.PUBLISHED, posts.findById(p.getId()).orElseThrow().getVisibility());
    }
    @Test void paginatesAllStatesAndSearchesAcrossPages() throws Exception {
        for (int i=0;i<17;i++) article(i == 0 ? "literal 100%_! needle" : "row " + i, PostVisibility.values()[i%3]);
        JsonNode page = body(mvc.perform(get("/api/v1/admin/posts").header("Authorization","Bearer "+admin)
                .param("q", marker).param("page","2").param("size","5")).andExpect(status().isOk()));
        assertEquals(17,page.get("totalElements").asInt()); assertEquals(4,page.get("totalPages").asInt());
        assertEquals(2,page.get("number").asInt()); assertEquals(5,page.get("content").size());
        getAdmin("/api/v1/admin/posts?q="+marker+"&visibility=HIDDEN").andExpect(jsonPath("$.totalElements").value(6));
        mvc.perform(get("/api/v1/admin/posts").header("Authorization","Bearer "+admin).param("q", "100%_!"))
                .andExpect(status().isOk()).andExpect(jsonPath("$.totalElements").value(1));
        getAdmin("/api/v1/admin/posts?q=Cirvia%20Demo%20User").andExpect(status().isOk());
        mvc.perform(get("/api/v1/admin/posts").header("Authorization","Bearer "+admin).param("q", author.getDisplayName()))
                .andExpect(status().isOk()).andExpect(jsonPath("$.totalElements").value(org.hamcrest.Matchers.greaterThanOrEqualTo(17)));
    }
    @Test void detailsPreserveLegacyAndOrderedMediaForHiddenDeletedPosts() throws Exception {
        Post legacy = article("<script>alert(1)</script>", PostVisibility.HIDDEN);
        getAdmin("/api/v1/admin/posts/"+legacy.getId()).andExpect(status().isOk())
                .andExpect(jsonPath("$.visibility").value("HIDDEN")).andExpect(jsonPath("$.imageUrl").value("/uploads/legacy-t23.png"))
                .andExpect(jsonPath("$.media[0].url").value("/uploads/legacy-t23.png"))
                .andExpect(jsonPath("$.passwordHash").doesNotExist()).andExpect(jsonPath("$.token").doesNotExist());
        Post multiple = article("multi", PostVisibility.DELETED);
        media.saveAllAndFlush(List.of(new PostMedia(multiple.getId(),null,"/uploads/two.png",1),new PostMedia(multiple.getId(),null,"/uploads/one.png",0)));
        getAdmin("/api/v1/admin/posts/"+multiple.getId()).andExpect(status().isOk())
                .andExpect(jsonPath("$.media[0].url").value("/uploads/one.png")).andExpect(jsonPath("$.media[1].url").value("/uploads/two.png"));
    }
    @Test void commentsPageIncludesPostParentAndRealVisibility() throws Exception {
        Post p=article("context",PostVisibility.PUBLISHED), other=article("other",PostVisibility.PUBLISHED);
        Comment parent=comment(p,"root",null);
        for(int i=0;i<12;i++) comment(p,"reply "+i,parent);
        comment(other,"outside",null);
        JsonNode page=body(mvc.perform(get("/api/v1/admin/comments").header("Authorization","Bearer "+admin)
                .param("postId",p.getId().toString()).param("q",marker).param("page","1").param("size","5")).andExpect(status().isOk()));
        assertEquals(13,page.get("totalElements").asInt()); assertEquals(5,page.get("content").size());
        assertEquals(p.getId().longValue(),page.at("/content/0/postId").asLong());
        assertEquals(parent.getId().longValue(),page.at("/content/0/parentCommentId").asLong());
        assertEquals("PUBLISHED",page.at("/content/0/visibility").asText());
        mvc.perform(get("/api/v1/admin/comments").header("Authorization","Bearer "+admin).param("q","missing-"+marker))
                .andExpect(jsonPath("$.totalElements").value(0));
    }
    @Test void deletingPostIsSoftIdempotentAndDoesNotDeleteCommentsOrMedia() throws Exception {
        Post p=article("delete",PostVisibility.PUBLISHED); Comment c=comment(p,"retained",null);
        media.saveAndFlush(new PostMedia(p.getId(),null,"/uploads/keep.png",0));
        long postCount=posts.count(), commentCount=comments.count(), mediaCount=media.count();
        deleteAdmin("/api/v1/admin/posts/"+p.getId()).andExpect(status().isNoContent());
        var first=posts.findById(p.getId()).orElseThrow().getDeletedAt();
        deleteAdmin("/api/v1/admin/posts/"+p.getId()).andExpect(status().isNoContent());
        assertEquals(PostVisibility.DELETED,posts.findById(p.getId()).orElseThrow().getVisibility());
        assertEquals(first,posts.findById(p.getId()).orElseThrow().getDeletedAt());
        assertEquals(postCount,posts.count()); assertEquals(commentCount,comments.count()); assertEquals(mediaCount,media.count());
        assertEquals(PostVisibility.PUBLISHED,comments.findById(c.getId()).orElseThrow().getVisibility());
        mvc.perform(get("/api/v1/posts/"+p.getId()).header("Authorization","Bearer "+user)).andExpect(status().isNotFound());
    }
    @Test void deletingCommentChecksPostAndOnlySoftDeletesPublishedDirectReplies() throws Exception {
        Post p=article("delete comments",PostVisibility.PUBLISHED), other=article("other",PostVisibility.PUBLISHED);
        Comment root=comment(p,"root",null), reply=comment(p,"reply",root), separate=comment(p,"separate",null);
        Comment hidden=comment(p,"hidden reply",root); hidden.setVisibility(PostVisibility.HIDDEN); comments.saveAndFlush(hidden);
        long count=comments.count();
        deleteAdmin(commentPath(other,root)).andExpect(status().isBadRequest());
        assertEquals(PostVisibility.PUBLISHED,comments.findById(root.getId()).orElseThrow().getVisibility());
        deleteAdmin(commentPath(p,root)).andExpect(status().isNoContent());
        deleteAdmin(commentPath(p,root)).andExpect(status().isNoContent());
        assertEquals(PostVisibility.DELETED,comments.findById(root.getId()).orElseThrow().getVisibility());
        assertEquals(PostVisibility.DELETED,comments.findById(reply.getId()).orElseThrow().getVisibility());
        assertEquals(PostVisibility.PUBLISHED,comments.findById(separate.getId()).orElseThrow().getVisibility());
        assertEquals(PostVisibility.HIDDEN,comments.findById(hidden.getId()).orElseThrow().getVisibility()); assertEquals(count,comments.count());
    }
    @Test void invalidParametersAndMissingTargetsReturnSafeErrors() throws Exception {
        for(String suffix:List.of("page=-1","page=bad","size=0","size=101","visibility=BAD","q="+"a".repeat(121))) {
            getAdmin("/api/v1/admin/posts?"+suffix).andExpect(status().isBadRequest());
            getAdmin("/api/v1/admin/comments?"+suffix).andExpect(status().isBadRequest());
        }
        getAdmin("/api/v1/admin/comments?postId=no").andExpect(status().isBadRequest());
        getAdmin("/api/v1/admin/posts/no").andExpect(status().isBadRequest());
        getAdmin("/api/v1/admin/posts/0").andExpect(status().isBadRequest());
        getAdmin("/api/v1/admin/posts/9223372036854775807").andExpect(status().isNotFound());
        deleteAdmin("/api/v1/admin/posts/9223372036854775807").andExpect(status().isNotFound());
        deleteAdmin("/api/v1/admin/posts/1/comments/9223372036854775807").andExpect(status().isNotFound());
    }
    @Test void existingMobileOwnershipAndCommentContractStayUnchanged() throws Exception {
        Post p=article("mobile",PostVisibility.PUBLISHED); comment(p,"mobile",null);
        mvc.perform(delete("/api/v1/posts/"+p.getId()).header("Authorization","Bearer "+admin)).andExpect(status().isForbidden());
        mvc.perform(get("/api/v1/posts/"+p.getId()+"/comments").header("Authorization","Bearer "+user))
                .andExpect(status().isOk()).andExpect(jsonPath("$[0].parentCommentId").isEmpty()).andExpect(jsonPath("$[0].visibility").doesNotExist());
    }
}
