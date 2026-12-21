package vn.cirvia.moderation;

import com.fasterxml.jackson.databind.ObjectMapper;
import java.util.Map;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.*;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.mock.mockito.MockBean;
import org.springframework.http.MediaType;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.servlet.MockMvc;
import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;
import static vn.cirvia.moderation.ModerationAnalysis.TargetType.*;

@SpringBootTest(properties = {"app.moderation.enabled=false",
        "spring.datasource.url=jdbc:h2:mem:t25aModerationDisabled;DB_CLOSE_DELAY=-1;MODE=MySQL"})
@AutoConfigureMockMvc(print = MockMvcPrint.NONE)
@ActiveProfiles("test")
class ModerationDisabledApiTest {
    @Autowired MockMvc mvc;
    @Autowired ObjectMapper mapper;
    @Autowired ModerationEngine engine;
    @Autowired vn.cirvia.moderation.config.ModerationProperties properties;
    @Autowired org.springframework.core.env.ConfigurableEnvironment environment;
    @MockBean ModerationProvider provider;
    @Test void testProfileDoesNotImportDeveloperLocalKeyFile() {
        assertFalse(properties.enabled());
        assertEquals("", properties.apiKey());
        environment.getPropertySources().forEach(source -> assertFalse(source.getName().contains(".env.local")));
        verifyNoInteractions(provider);
    }
    @Test void originalPostCommentAndEditApisKeepWorkingWithAiOff() throws Exception {
        var login = mvc.perform(post("/api/v1/auth/login").contentType(MediaType.APPLICATION_JSON)
                .content(mapper.writeValueAsBytes(Map.of("email", "user@cirvia.vn", "password", "User@Cirvia2026!"))))
                .andExpect(status().isOk()).andReturn().getResponse();
        String token = mapper.readTree(login.getContentAsByteArray()).path("token").asText();
        String text = "Bài viết khi tắt AI";
        var post = mapper.readTree(mvc.perform(post("/api/v1/posts").header("Authorization", "Bearer " + token)
                .contentType(MediaType.APPLICATION_JSON).content(mapper.writeValueAsBytes(Map.of("text", text))))
                .andExpect(status().isCreated()).andReturn().getResponse().getContentAsByteArray());
        long id = post.path("id").asLong();
        assertEquals("DISABLED", engine.find(POST, id, text).orElseThrow().provider().errorCode());
        String edited = "Bài viết sửa khi tắt AI";
        mvc.perform(patch("/api/v1/posts/" + id).header("Authorization", "Bearer " + token)
                .contentType(MediaType.APPLICATION_JSON).content(mapper.writeValueAsBytes(Map.of("text", edited))))
                .andExpect(status().isOk()).andExpect(jsonPath("$.visibility").value("PUBLISHED"));
        String comment = "Bình luận khi tắt AI";
        var created = mapper.readTree(mvc.perform(post("/api/v1/posts/" + id + "/comments").header("Authorization", "Bearer " + token)
                .contentType(MediaType.APPLICATION_JSON).content(mapper.writeValueAsBytes(Map.of("text", comment))))
                .andExpect(status().isCreated()).andReturn().getResponse().getContentAsByteArray());
        assertEquals("DISABLED", engine.find(COMMENT, created.path("id").asLong(), comment).orElseThrow().provider().errorCode());
        assertNull(engine.find(POST, id, edited).orElseThrow().decision().recommendedAction());
        verifyNoInteractions(provider);
    }
}
