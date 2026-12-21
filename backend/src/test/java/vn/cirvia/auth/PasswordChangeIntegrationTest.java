package vn.cirvia.auth;

import com.fasterxml.jackson.databind.*;
import java.time.Instant;
import java.util.*;
import java.util.concurrent.*;
import java.util.concurrent.atomic.AtomicBoolean;
import org.junit.jupiter.api.*;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.*;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.mock.mockito.SpyBean;
import org.springframework.core.env.Environment;
import org.springframework.http.MediaType;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.security.authentication.*;
import org.springframework.security.core.Authentication;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.servlet.*;
import vn.cirvia.auth.dto.RegisterRequest;
import vn.cirvia.auth.entity.UserSession;
import vn.cirvia.auth.password.PasswordRecoveryService;
import vn.cirvia.auth.repository.UserSessionRepository;
import vn.cirvia.common.security.*;
import vn.cirvia.users.repository.UserRepository;
import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.doAnswer;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;

@SpringBootTest
@AutoConfigureMockMvc(print=MockMvcPrint.NONE)
@ActiveProfiles("test")
class PasswordChangeIntegrationTest {
    @Autowired MockMvc mvc;
    @Autowired ObjectMapper json;
    @Autowired UserRepository users;
    @Autowired UserSessionRepository sessions;
    @Autowired JdbcTemplate jdbc;
    @Autowired Environment environment;
    @Autowired PasswordRecoveryService recovery;
    @Autowired RegistrationTestMailConfiguration.RecordingMailer mail;
    @SpyBean AuthenticationManager authenticationManager;
    private static final String OLD="Original-change-fixture!", NEW="Updated-change-fixture!";
    private String email, jwt;
    private long userId;

    record Reply(int status,JsonNode body) { }
    @BeforeEach void prepare() throws Exception {
        mail.fail=false;email="change-"+UUID.randomUUID()+"@cirvia.test";
        RegistrationTestSupport.verified(mvc,json,new RegisterRequest(email,OLD,"Đổi mật khẩu"));
        userId=users.findByEmail(email).orElseThrow().getId();jwt=login(email,OLD).body.path("token").asText();
    }
    private Reply call(String path,Object body,String token) throws Exception {
        var request=post("/api/v1/auth"+path).contentType(MediaType.APPLICATION_JSON).content(json.writeValueAsBytes(body));
        if(token!=null)request.header("Authorization","Bearer "+token);
        var response=mvc.perform(request).andReturn().getResponse();
        byte[] bytes=response.getContentAsByteArray();return new Reply(response.getStatus(),bytes.length==0?json.createObjectNode():json.readTree(bytes));
    }
    private Reply login(String target,String password) throws Exception {return call("/login",Map.of("email",target,"password",password),null);}
    private Reply change(String current,String next,String token) throws Exception {return call("/password/change",Map.of("currentPassword",current,"newPassword",next),token);}
    private int me(String token) throws Exception {return mvc.perform(get("/api/v1/auth/me").header("Authorization","Bearer "+token)).andReturn().getResponse().getStatus();}
    private String resetGrant() throws Exception {
        var receipt=call("/password/forgot",Map.of("email",email),null);assertEquals(202,receipt.status);
        String id=receipt.body.path("requestId").asText();recovery.deliver(id);
        var verified=call("/password/forgot/verify",Map.of("requestId",id,"otp",RegistrationTestMailConfiguration.RecordingMailer.resetCodes.get(email)),null);
        assertEquals(200,verified.status);return verified.body.path("resetToken").asText();
    }

    @Test void correctCurrentPasswordChangesHashAndRevokesEveryPreviousSession() throws Exception {
        String otherJwt=login(email,OLD).body.path("token").asText();String previousHash=users.findById(userId).orElseThrow().getPasswordHash();
        var reply=change(OLD,NEW,jwt);assertEquals(204,reply.status);assertFalse(reply.body.has("token"));
        assertNotEquals(previousHash,users.findById(userId).orElseThrow().getPasswordHash());
        assertEquals(403,me(jwt));assertEquals(403,me(otherJwt));assertEquals(401,change(NEW,"Another-change-fixture!",jwt).status);
        assertEquals(0,jdbc.queryForObject("select count(*) from user_sessions where user_id=? and revoked_at is null",Integer.class,userId));
        assertEquals(401,login(email,OLD).status);assertEquals(200,login(email,NEW).status);
    }

    @Test void incorrectCurrentPasswordDoesNotChangeHashOrInvalidateSession() throws Exception {
        String hash=users.findById(userId).orElseThrow().getPasswordHash();
        var reply=change("Incorrect-fixture!",NEW,jwt);assertEquals(400,reply.status);
        assertEquals("CURRENT_PASSWORD_INVALID",reply.body.path("code").asText());
        assertEquals(hash,users.findById(userId).orElseThrow().getPasswordHash());assertEquals(200,me(jwt));
        assertEquals(200,login(email,OLD).status);
    }

    @Test void weakEqualOversizedAndMissingFieldsAreRejectedWithoutConsumingSession() throws Exception {
        String hash=users.findById(userId).orElseThrow().getPasswordHash();
        assertEquals(400,change(OLD,"short",jwt).status);assertEquals(400,change(OLD,OLD,jwt).status);
        assertEquals(400,change(OLD,"ă".repeat(40),jwt).status);assertEquals(400,change("",NEW,jwt).status);
        assertEquals(400,call("/password/change",Map.of("newPassword",NEW),jwt).status);
        assertEquals(hash,users.findById(userId).orElseThrow().getPasswordHash());assertEquals(200,me(jwt));
    }

    @Test void missingForgedAndRevokedJwtAreRejected() throws Exception {
        assertEquals(401,change(OLD,NEW,null).status);assertEquals(401,change(OLD,NEW,jwt+"broken").status);
        assertEquals(204,call("/logout",Map.of(),jwt).status);assertEquals(401,change(OLD,NEW,jwt).status);
        assertEquals(200,login(email,OLD).status);
    }

    @Test void correctlySignedExpiredJwtIsRejected() throws Exception {
        var user=users.findById(userId).orElseThrow();var principal=UserPrincipal.create(user);
        var expiredProvider=new JwtTokenProvider(environment.getRequiredProperty("app.jwt.secret"),-1000L);
        String expired=expiredProvider.generateToken(new UsernamePasswordAuthenticationToken(principal,null,principal.getAuthorities()));
        sessions.saveAndFlush(new UserSession(UUID.randomUUID().toString(),user,TokenHashUtil.hashToken(expired),Instant.now().minusSeconds(1)));
        assertEquals(401,change(OLD,NEW,expired).status);assertEquals(200,me(jwt));
    }

    @Test void suppliedUserIdCannotSelectAnotherAccount() throws Exception {
        String other="other-change-"+UUID.randomUUID()+"@cirvia.test";
        RegistrationTestSupport.verified(mvc,json,new RegisterRequest(other,OLD,"Người dùng B"));
        var b=users.findByEmail(other).orElseThrow();String otherHash=b.getPasswordHash();
        String bJwt=login(other,OLD).body.path("token").asText();
        assertEquals(204,call("/password/change",Map.of("currentPassword",OLD,"newPassword",NEW,"userId",b.getId()),jwt).status);
        assertEquals(otherHash,users.findById(b.getId()).orElseThrow().getPasswordHash());assertEquals(200,me(bJwt));
        assertEquals(200,login(email,NEW).status);assertEquals(401,login(other,NEW).status);
    }

    @Test void successfulChangeInvalidatesOutstandingResetGrantAndDoesNotNeedSmtp() throws Exception {
        String grant=resetGrant();mail.fail=true;
        assertEquals(204,change(OLD,NEW,jwt).status);
        assertEquals(400,call("/password/reset",Map.of("resetToken",grant,"newPassword","Another-change-fixture!"),null).status);
        assertEquals(0,jdbc.queryForObject("select count(*) from password_reset_requests where user_id=?",Integer.class,userId));
        assertEquals(200,login(email,NEW).status);mail.fail=false;
    }

    @Test void failedChangeLeavesExistingResetGrantUsable() throws Exception {
        String grant=resetGrant();assertEquals(400,change("Incorrect-fixture!",NEW,jwt).status);
        assertEquals(204,call("/password/reset",Map.of("resetToken",grant,"newPassword",NEW),null).status);
        assertEquals(403,me(jwt));assertEquals(200,login(email,NEW).status);
    }

    @Test void concurrentPasswordChangesCannotBothAcceptTheOldPassword() throws Exception {
        var pool=Executors.newFixedThreadPool(2);var gate=new CountDownLatch(1);
        try {
            Callable<Integer> operation=()->{gate.await();return change(OLD,NEW,jwt).status;};
            var a=pool.submit(operation);var b=pool.submit(operation);gate.countDown();
            var outcomes=List.of(a.get(20,TimeUnit.SECONDS),b.get(20,TimeUnit.SECONDS));
            assertEquals(1,outcomes.stream().filter(s->s==204).count());assertTrue(outcomes.stream().allMatch(s->s==204||s==400||s==401));
            assertEquals(401,login(email,OLD).status);assertEquals(200,login(email,NEW).status);
        } finally {pool.shutdownNow();}
    }

    @Test void loginValidatedBeforeResetCannotLeaveAUsablePostResetSession() throws Exception {
        String grant=resetGrant();var verified=new CountDownLatch(1);var release=new CountDownLatch(1);var once=new AtomicBoolean(true);
        doAnswer(call->{
            Authentication answer=(Authentication)call.callRealMethod();
            if(once.getAndSet(false)){verified.countDown();assertTrue(release.await(10,TimeUnit.SECONDS));}
            return answer;
        }).when(authenticationManager).authenticate(any(Authentication.class));
        var pool=Executors.newFixedThreadPool(2);
        try {
            var login=pool.submit(()->login(email,OLD));assertTrue(verified.await(10,TimeUnit.SECONDS));
            var reset=pool.submit(()->call("/password/reset",Map.of("resetToken",grant,"newPassword",NEW),null));
            assertThrows(TimeoutException.class,()->reset.get(1200,TimeUnit.MILLISECONDS));
            release.countDown();Reply signedIn=login.get(15,TimeUnit.SECONDS);assertEquals(200,signedIn.status);
            assertEquals(204,reset.get(15,TimeUnit.SECONDS).status);assertEquals(403,me(signedIn.body.path("token").asText()));
            assertEquals(200,login(email,NEW).status);
        } finally {release.countDown();pool.shutdownNow();}
    }

    @Test void sensitiveChangeDtoIsRedactedAndProfileFieldsRemainUntouched() throws Exception {
        var before=users.findById(userId).orElseThrow();String name=before.getDisplayName();var role=before.getRole();var created=before.getCreatedAt();
        assertEquals("ChangePassword[redacted]",new vn.cirvia.auth.password.PasswordRequests.Change(OLD,NEW).toString());
        assertEquals(204,change(OLD,NEW,jwt).status);var after=users.findById(userId).orElseThrow();
        assertEquals(name,after.getDisplayName());assertEquals(role,after.getRole());assertEquals(created,after.getCreatedAt());assertEquals(email,after.getEmail());
    }
}
