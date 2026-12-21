package vn.cirvia.media;
import com.fasterxml.jackson.databind.ObjectMapper;
import java.time.Instant;
import java.util.*;
import org.junit.jupiter.api.*;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.*;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.http.MediaType;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.servlet.MockMvc;
import vn.cirvia.posts.entity.*;
import vn.cirvia.posts.repository.PostRepository;
import vn.cirvia.users.entity.User;
import vn.cirvia.users.repository.UserRepository;
import static org.junit.jupiter.api.Assertions.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

@SpringBootTest(properties={"spring.datasource.url=jdbc:h2:mem:t319MediaGate;DB_CLOSE_DELAY=-1;MODE=MySQL","app.media.upload-dir=target/t319-media-tests"})
@AutoConfigureMockMvc(print=MockMvcPrint.NONE) @ActiveProfiles("test")
class EnforcementMediaAccessIntegrationTest {
    @Autowired MockMvc mvc;@Autowired ObjectMapper json;@Autowired PostRepository posts;@Autowired UserRepository users;
    String owner,admin;User author;
    @BeforeEach void sessions()throws Exception{owner=login("user@cirvia.vn","User@Cirvia2026!");admin=login("admin@cirvia.vn","Admin@Cirvia2026!");author=users.findByEmail("user@cirvia.vn").orElseThrow();}
    String login(String email,String password)throws Exception{return json.readTree(mvc.perform(post("/api/v1/auth/login").contentType(MediaType.APPLICATION_JSON).content(json.writeValueAsBytes(Map.of("email",email,"password",password)))).andExpect(status().isOk()).andReturn().getResponse().getContentAsByteArray()).path("token").asText();}
    @Test void stagedUploadIsPrivateUntilPublishedAndAdminOwnerCanRead()throws Exception {
        String url=MediaTestSupport.upload(mvc,json,owner);mvc.perform(get(url)).andExpect(status().isNotFound());mvc.perform(get(url).header("Authorization","Bearer "+owner)).andExpect(status().isOk()).andExpect(header().string("Cache-Control",org.hamcrest.Matchers.containsString("no-store")));mvc.perform(get(url).header("Authorization","Bearer "+admin)).andExpect(status().isOk());
        var p=posts.saveAndFlush(new Post(author,"T319 image fixture",url,null));mvc.perform(get(url)).andExpect(status().isOk());mvc.perform(head(url)).andExpect(status().isOk());mvc.perform(get(url).header("Range","bytes=0-9")).andExpect(status().isPartialContent()).andExpect(header().longValue("Content-Length",10));assertEquals(PostVisibility.PUBLISHED,p.getVisibility());
    }
    @Test void previouslyKnownUrlCannotBypassHideWithRangeHeadOrConditionalGet()throws Exception {
        String url=MediaTestSupport.upload(mvc,json,owner);var p=posts.saveAndFlush(new Post(author,"T319 hidden image",url,null));mvc.perform(get(url)).andExpect(status().isOk());p.setVisibility(PostVisibility.HIDDEN);posts.saveAndFlush(p);
        mvc.perform(get(url)).andExpect(status().isNotFound());mvc.perform(head(url)).andExpect(status().isNotFound());mvc.perform(get(url).header("Range","bytes=0-9")).andExpect(status().isNotFound());mvc.perform(get(url).header("If-None-Match","cached-public-etag")).andExpect(status().isNotFound());
        mvc.perform(get(url).header("Authorization","Bearer "+owner)).andExpect(status().isOk());mvc.perform(get(url).header("Authorization","Bearer "+admin)).andExpect(status().isOk());p.setVisibility(PostVisibility.PUBLISHED);posts.saveAndFlush(p);mvc.perform(get(url)).andExpect(status().isOk());
    }
    @Test void publicAvatarCannotOverrideAHiddenPostReference()throws Exception {
        String url=MediaTestSupport.upload(mvc,json,owner);author.setAvatarId(url);users.saveAndFlush(author);mvc.perform(get(url)).andExpect(status().isOk());var p=posts.saveAndFlush(new Post(author,"T319 reused image",url,null));p.setVisibility(PostVisibility.HIDDEN);posts.saveAndFlush(p);mvc.perform(get(url)).andExpect(status().isNotFound());mvc.perform(get(url).header("Authorization","Bearer "+owner)).andExpect(status().isOk());
    }
    @Test void deletedTimestampIsUnavailableEvenIfVisibilityWasNotUpdated()throws Exception {
        String url=MediaTestSupport.upload(mvc,json,owner);var p=posts.saveAndFlush(new Post(author,"T319 timestamp image",url,null));p.setDeletedAt(Instant.now());posts.saveAndFlush(p);mvc.perform(get(url)).andExpect(status().isNotFound());
    }
    @Test void unknownAndTraversalPathsNeverReturnFilesystemBytes()throws Exception {
        mvc.perform(get("/uploads/1-00000000-0000-0000-0000-000000000000.png")).andExpect(status().isNotFound());
        var status=mvc.perform(get("/uploads/%2e%2e/README.md")).andReturn().getResponse().getStatus();assertTrue(status>=400&&status<500);
    }
}
