package vn.cirvia.dashboard;

import com.fasterxml.jackson.databind.*;
import java.time.Instant;
import java.util.Map;
import org.junit.jupiter.api.*;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.*;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.http.MediaType;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.servlet.*;
import org.springframework.transaction.annotation.Transactional;
import vn.cirvia.users.entity.User;
import vn.cirvia.users.repository.UserRepository;
import vn.cirvia.posts.entity.*;
import vn.cirvia.posts.repository.PostRepository;
import vn.cirvia.reports.entity.*;
import vn.cirvia.reports.repository.ReportRepository;
import static org.junit.jupiter.api.Assertions.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

@SpringBootTest(properties={"spring.datasource.url=jdbc:h2:mem:dashboardactivity;DB_CLOSE_DELAY=-1;MODE=MySQL;INIT=SET TIME ZONE 'UTC'", "spring.flyway.enabled=false"})
@ActiveProfiles("test") @AutoConfigureMockMvc(print=MockMvcPrint.NONE) @Transactional
class DashboardActivityIntegrationTest {
    @Autowired MockMvc mvc; @Autowired ObjectMapper json; @Autowired JdbcTemplate jdbc;
    @Autowired UserRepository users; @Autowired PostRepository posts; @Autowired ReportRepository reports;
    String admin,user;User actor;
    @BeforeEach void setup() throws Exception {
        actor=users.findByEmail("user@cirvia.vn").orElseThrow();
        admin=login("admin@cirvia.vn","Admin@Cirvia2026!");user=login("user@cirvia.vn","User@Cirvia2026!");
    }
    String login(String email,String password)throws Exception {
        return json.readTree(mvc.perform(post("/api/v1/auth/login").contentType(MediaType.APPLICATION_JSON)
            .content(json.writeValueAsBytes(Map.of("email",email,"password",password)))).andExpect(status().isOk()).andReturn().getResponse().getContentAsByteArray()).get("token").asText();
    }
    Post article(String at,PostVisibility visibility) {
        var p=new Post(actor,"Analytics fixture",null,null);p.setVisibility(visibility);
        if(visibility==PostVisibility.DELETED)p.setDeletedAt(Instant.parse(at));
        p=posts.saveAndFlush(p);jdbc.update("update posts set created_at=cast(? as datetime(6)) where id=?",at.replace('T',' ').replace("Z",""),p.getId());return p;
    }
    void report(Post post,String created,ReportState state,String reviewed) {
        var r=new Report(actor,ReportTargetType.POST,post,null,ReportReason.SPAM,null);r.setState(state);
        if(reviewed!=null)r.setReviewedAt(Instant.parse(reviewed));r=reports.saveAndFlush(r);
        jdbc.update("update reports set created_at=cast(? as datetime(6)),reviewed_at=cast(? as datetime(6)) where id=?",
            created.replace('T',' ').replace("Z",""),reviewed==null?null:reviewed.replace('T',' ').replace("Z",""),r.getId());
    }
    JsonNode getActivity(String mode,String period)throws Exception {
        return json.readTree(mvc.perform(get("/api/v1/admin/dashboard/activity").param("mode",mode).param("period",period)
            .header("Authorization","Bearer "+admin)).andExpect(status().isOk()).andExpect(header().string("Cache-Control","private, no-store"))
            .andReturn().getResponse().getContentAsByteArray());
    }
    @Test void adminOnlyAndStrictFilters()throws Exception {
        mvc.perform(get("/api/v1/admin/dashboard/activity")).andExpect(status().isForbidden());
        mvc.perform(get("/api/v1/admin/dashboard/activity").header("Authorization","Bearer "+user)).andExpect(status().isForbidden());
        for(var q: new String[][]{{"CUSTOM","2026"},{"DAY","2026-02-30"},{"MONTH","2026-13"},{"YEAR","1e3"}})
            mvc.perform(get("/api/v1/admin/dashboard/activity").param("mode",q[0]).param("period",q[1]).header("Authorization","Bearer "+admin)).andExpect(status().isBadRequest());
        mvc.perform(get("/api/v1/admin/dashboard/activity").param("from","2026-01-01").header("Authorization","Bearer "+admin)).andExpect(status().isBadRequest());
        mvc.perform(get("/api/v1/admin/dashboard/activity").param("mode","DAY","YEAR").header("Authorization","Bearer "+admin)).andExpect(status().isBadRequest());
    }
    @Test void vnMidnightHalfOpenAndRetainedHiddenDeletedPosts()throws Exception {
        article("2024-02-28T16:59:59.999999Z",PostVisibility.PUBLISHED);
        article("2024-02-28T17:00:00Z",PostVisibility.HIDDEN);
        article("2024-02-29T16:59:59.999999Z",PostVisibility.DELETED);
        article("2024-02-29T17:00:00Z",PostVisibility.PUBLISHED);
        var data=getActivity("DAY","2024-02-29");assertEquals(24,data.get("buckets").size());
        assertEquals(1,data.at("/buckets/0/newPosts").asLong());assertEquals(1,data.at("/buckets/23/newPosts").asLong());
        long sum=0;for(var b:data.get("buckets"))sum+=b.get("newPosts").asLong();assertEquals(2,sum);
    }
    @Test void finalDispositionUsesReviewTimeNotCreationOrIntermediateReviewAndNeverJoinsMultiplicatively()throws Exception {
        var p=article("2024-01-01T00:00:00Z",PostVisibility.HIDDEN);
        report(p,"2024-01-01T01:00:00Z",ReportState.RESOLVED,"2024-02-28T17:00:00Z");
        report(p,"2024-02-28T17:00:00Z",ReportState.DISMISSED,"2024-02-29T16:59:59.999999Z");
        report(p,"2024-02-28T18:00:00Z",ReportState.REVIEWED,"2024-02-28T19:00:00Z");
        report(p,"2024-02-28T19:00:00Z",ReportState.PENDING,null);
        var data=getActivity("DAY","2024-02-29");long created=0,resolved=0;
        for(var b:data.get("buckets")){created+=b.get("newReports").asLong();resolved+=b.get("resolvedReports").asLong();}
        assertEquals(3,created);assertEquals(2,resolved);assertEquals(0,data.at("/buckets/0/newPosts").asLong());
    }
    @Test void monthlyLeapZeroFillAndYearlyDecemberJanuary()throws Exception {
        article("2024-02-28T17:00:00Z",PostVisibility.PUBLISHED);
        var month=getActivity("MONTH","2024-02");assertEquals(29,month.get("buckets").size());
        assertEquals(1,month.at("/buckets/28/newPosts").asLong());assertEquals(0,month.at("/buckets/0/newReports").asLong());
        article("2024-12-31T16:59:59.999999Z",PostVisibility.PUBLISHED);
        article("2024-12-31T17:00:00Z",PostVisibility.PUBLISHED);
        assertEquals(1,getActivity("YEAR","2024").at("/buckets/11/newPosts").asLong());
        assertEquals(1,getActivity("YEAR","2025").at("/buckets/0/newPosts").asLong());
        assertEquals(12,getActivity("YEAR","2100").get("buckets").size());
        var transition=DashboardActivityService.ZONE.getRules().nextTransition(Instant.parse("1971-01-01T00:00:00Z"));
        assertNotNull(transition);
        String transitionMonth=java.time.YearMonth.from(transition.getDateTimeAfter()).toString();
        var localStart=java.time.YearMonth.parse(transitionMonth).atDay(1).atStartOfDay(DashboardActivityService.ZONE);
        article(localStart.toInstant().toString(),PostVisibility.PUBLISHED);
        var historical=getActivity("MONTH",transitionMonth);assertEquals(1,historical.at("/buckets/0/newPosts").asLong());
    }
    @Test void missingFinalTimestampBlocksOnlyResolutionMetricInsteadOfFabricatingZero()throws Exception {
        var p=article("2024-01-01T00:00:00Z",PostVisibility.DELETED);
        report(p,"2024-01-01T01:00:00Z",ReportState.RESOLVED,null);
        var data=getActivity("MONTH","2024-02");assertFalse(data.get("resolvedReportsComplete").asBoolean());
        assertEquals(1,data.get("unbucketedResolvedReports").asLong());
        for(var b:data.get("buckets"))assertTrue(b.get("resolvedReports").isNull());
    }
}
