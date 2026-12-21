package vn.cirvia.chat;

import com.fasterxml.jackson.databind.*;
import java.util.*;
import org.junit.jupiter.api.*;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.*;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.test.annotation.DirtiesContext;
import org.springframework.test.context.*;
import org.springframework.test.web.servlet.*;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;
import vn.cirvia.users.entity.*;
import vn.cirvia.users.repository.UserRepository;
import static org.junit.jupiter.api.Assertions.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;

/** Close and rebuild the actual Spring/JPA context against a migrated, isolated persistent database. */
@EnabledIfEnvironmentVariable(named="T27_MYSQL_URL",matches=".+")
@SpringBootTest(properties={"app.bootstrap.seed-demo=false","app.chat.cleanup-enabled=false","logging.level.org.hibernate.SQL=WARN"})
@AutoConfigureMockMvc(print=MockMvcPrint.NONE)
@ActiveProfiles("test")
@TestInstance(TestInstance.Lifecycle.PER_CLASS)
@TestMethodOrder(MethodOrderer.OrderAnnotation.class)
class ChatRestartPersistenceTest {
    @Autowired MockMvc mvc;
    @Autowired ObjectMapper json;
    @Autowired UserRepository users;
    @Autowired PasswordEncoder encoder;
    private long conversation;
    private String readerToken;
    private final String body="Restart giữ nguyên 👩🏽‍💻 🇻🇳 "+UUID.randomUUID();
    @DynamicPropertySource static void properties(DynamicPropertyRegistry registry) { ChatRestIntegrationTest.databaseAndMedia(registry); }
    private JsonNode call(String token,MockHttpServletRequestBuilder request,int status)throws Exception {
        if(token!=null)request.header("Authorization","Bearer "+token);
        var response=mvc.perform(request).andReturn().getResponse();assertEquals(status,response.getStatus());
        return json.readTree(response.getContentAsByteArray());
    }
    private MockHttpServletRequestBuilder send(String path,Object payload)throws Exception { return post(path).contentType("application/json").content(json.writeValueAsBytes(payload)); }
    @Test @Order(1) @DirtiesContext(methodMode=DirtiesContext.MethodMode.AFTER_METHOD)
    void writeThenCloseAllApplicationPersistenceResources()throws Exception {
        String password=encoder.encode("T27Restart@2026!");
        User a=users.saveAndFlush(new User("restart-a-"+UUID.randomUUID()+"@fixture.invalid",password,"Restart A",UserRole.USER));
        User b=users.saveAndFlush(new User("restart-b-"+UUID.randomUUID()+"@fixture.invalid",password,"Restart B",UserRole.USER));
        String sender=call(null,send("/api/v1/auth/login",Map.of("email",a.getEmail(),"password","T27Restart@2026!")),200).path("token").asText();
        readerToken=call(null,send("/api/v1/auth/login",Map.of("email",b.getEmail(),"password","T27Restart@2026!")),200).path("token").asText();
        var invitation=call(sender,send("/api/v1/friends/requests",Map.of("receiverId",b.getId())),201);
        call(readerToken,send("/api/v1/friends/requests/"+invitation.path("requestId").asLong()+"/accept",Map.of("version",invitation.path("version").asLong())),200);
        conversation=call(sender,send("/api/v1/conversations",Map.of("recipientId",b.getId())),201).path("id").asLong();
        call(sender,send("/api/v1/conversations/"+conversation+"/messages",Map.of("clientMessageId",UUID.randomUUID().toString(),"type","TEXT","body",body)),201);
    }
    @Test @Order(2)
    void newApplicationContextReadsPersistedHistoryAndSessionAfterRestart()throws Exception {
        assertTrue(conversation>0);assertNotNull(readerToken);
        var response=call(readerToken,get("/api/v1/conversations/"+conversation+"/messages"),200);
        assertEquals(1,response.path("content").size());assertEquals(body,response.path("content").get(0).path("body").asText());
        assertEquals(1,call(readerToken,get("/api/v1/conversations/"+conversation),200).path("unreadCount").asLong());
    }
}
