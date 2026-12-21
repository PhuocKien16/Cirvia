package vn.cirvia.auth;

import com.fasterxml.jackson.databind.*;
import java.security.SecureRandom;
import java.time.*;
import java.util.*;
import java.util.concurrent.*;
import org.junit.jupiter.api.*;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.*;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.mock.mockito.MockBean;
import org.springframework.boot.test.mock.mockito.SpyBean;
import org.springframework.http.MediaType;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.servlet.*;
import vn.cirvia.auth.dto.RegisterRequest;
import vn.cirvia.auth.password.PasswordRecoveryService;
import vn.cirvia.users.repository.UserRepository;
import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.BDDMockito.given;
import static org.mockito.Mockito.doAnswer;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;

@SpringBootTest(properties = {"app.password-recovery.email-hourly-limit=5", "app.password-recovery.ip-hourly-limit=20"})
@AutoConfigureMockMvc(print = MockMvcPrint.NONE)
@ActiveProfiles("test")
class PasswordRecoveryIntegrationTest {
    @Autowired MockMvc mvc;
    @Autowired ObjectMapper json;
    @Autowired UserRepository users;
    @Autowired JdbcTemplate jdbc;
    @Autowired PasswordRecoveryService service;
    @SpyBean RegistrationTestMailConfiguration.RecordingMailer mail;
    @MockBean Clock clock;
    @MockBean SecureRandom random;
    private final Instant start = Instant.parse("2026-11-15T02:00:00Z");
    private String email, ip;
    private long userId;
    private static final String OLD = "Original-fixture-password!";
    private static final String NEW = "Updated-fixture-password!";

    @BeforeEach void prepare() throws Exception {
        email = "recovery-" + UUID.randomUUID() + "@cirvia.test";
        ip = UUID.randomUUID().toString(); mail.fail = false;
        given(clock.instant()).willReturn(start);
        doAnswer(call -> { new SecureRandom().nextBytes(call.getArgument(0)); return null; }).when(random).nextBytes(any(byte[].class));
        RegistrationTestSupport.verified(mvc, json, new RegisterRequest(email, OLD, "Khôi phục mật khẩu"));
        userId = users.findByEmail(email).orElseThrow().getId();
        given(random.nextInt(1_000_000)).willReturn(42, 43, 44, 45, 46);
    }

    record Reply(int status, JsonNode body, String retryAfter) { }
    private Reply call(String path, Object body) throws Exception { return call(path, body, null); }
    private Reply call(String path, Object body, String token) throws Exception {
        var request = post("/api/v1/auth" + path).with(r -> { r.setRemoteAddr(ip); return r; })
                .contentType(MediaType.APPLICATION_JSON).content(json.writeValueAsBytes(body));
        if (token != null) request.header("Authorization", "Bearer " + token);
        var result = mvc.perform(request).andReturn().getResponse();
        byte[] bytes = result.getContentAsByteArray();
        return new Reply(result.getStatus(), bytes.length == 0 ? json.createObjectNode() : json.readTree(bytes), result.getHeader("Retry-After"));
    }
    private Reply request(String target) throws Exception { return call("/password/forgot", Map.of("email", target)); }
    private String challenge() throws Exception {
        Reply reply = request(email); assertEquals(202, reply.status);
        String id = reply.body.path("requestId").asText(); service.deliver(id); return id;
    }
    private Reply verify(String id, String code) throws Exception {
        return call("/password/forgot/verify", Map.of("requestId", id, "otp", code));
    }
    private String grant() throws Exception {
        String id = challenge(); Reply reply = verify(id, RegistrationTestMailConfiguration.RecordingMailer.resetCodes.get(email));
        assertEquals(200, reply.status); return reply.body.path("resetToken").asText();
    }
    private Reply reset(String token, String password) throws Exception {
        return call("/password/reset", Map.of("resetToken", token, "newPassword", password));
    }
    private Reply resend(String id) throws Exception { return call("/password/forgot/resend", Map.of("requestId", id)); }
    private Reply login(String target, String password) throws Exception { return call("/login", Map.of("email", target, "password", password)); }
    private int me(String token) throws Exception {
        return mvc.perform(get("/api/v1/auth/me").header("Authorization", "Bearer " + token)).andReturn().getResponse().getStatus();
    }

    @Test void queuedDeliveryAndLeadingZeroGrantResetWithoutLoginJwt() throws Exception {
        Reply accepted = request(" " + email.toUpperCase(Locale.ROOT) + " "); assertEquals(202, accepted.status);
        assertNull(RegistrationTestMailConfiguration.RecordingMailer.resetCodes.get(email));
        assertFalse(accepted.body.has("user")); assertFalse(accepted.body.has("token"));
        assertFalse(accepted.body.has("email")); assertFalse(accepted.body.path("message").asText().contains("đã gửi"));
        String id = accepted.body.path("requestId").asText(); service.deliver(id);
        assertEquals("000042", RegistrationTestMailConfiguration.RecordingMailer.resetCodes.get(email));
        var row = jdbc.queryForMap("select otp_hmac,email_key from password_reset_requests where id=?", id);
        assertEquals(64, row.get("otp_hmac").toString().length()); assertNotEquals("000042", row.get("otp_hmac"));
        Reply verified = verify(id, "000042"); assertEquals(200, verified.status);
        String token = verified.body.path("resetToken").asText(); assertTrue(token.matches("pr_[A-Za-z0-9_-]{43}"));
        assertFalse(verified.body.has("token")); assertEquals(403, me(token));
        String hash = jdbc.queryForObject("select grant_hmac from password_reset_requests where id=?", String.class, id);
        assertEquals(64, hash.length()); assertNotEquals(token, hash);
        assertEquals(204, reset(token, NEW).status);
        assertEquals(401, login(email, OLD).status); assertEquals(200, login(email, NEW).status);
        assertEquals(0, jdbc.queryForObject("select count(*) from password_reset_requests where user_id=?", Integer.class, userId));
    }

    @Test void unknownAndInactiveAreNeutralAndNeverMailedOrCreated() throws Exception {
        long count = users.count();
        String unknown = "unknown-" + UUID.randomUUID() + "@cirvia.test";
        var inactive = users.findById(userId).orElseThrow(); inactive.setStatus(vn.cirvia.users.entity.UserStatus.SUSPENDED); users.saveAndFlush(inactive);
        Reply first = request(unknown), second = request(email);
        assertEquals(202, first.status); assertEquals(202, second.status);
        assertEquals(first.body.path("message"), second.body.path("message"));
        assertEquals(first.body.path("resendAvailableAt"), second.body.path("resendAvailableAt"));
        service.deliver(first.body.path("requestId").asText()); service.deliver(second.body.path("requestId").asText());
        assertNull(RegistrationTestMailConfiguration.RecordingMailer.resetCodes.get(unknown));
        assertNull(RegistrationTestMailConfiguration.RecordingMailer.resetCodes.get(email));
        assertEquals(400, verify(first.body.path("requestId").asText(), "000042").status);
        assertEquals(400, verify(second.body.path("requestId").asText(), "000043").status);
        assertEquals(count, users.count()); assertFalse(users.existsByEmail(unknown));
    }

    @Test void collationAliasCannotBindAnUnsentCodeToAnotherMailbox() throws Exception {
        // MySQL/MariaDB unicode_ci may match this lookup to the existing ASCII email.
        String alias = email.replaceFirst("recovery-", "récovery-");
        Reply reply = request(alias); assertEquals(202, reply.status);
        String id = reply.body.path("requestId").asText(); service.deliver(id);
        assertNull(jdbc.queryForObject("select user_id from password_reset_requests where id=?", Long.class, id));
        assertNull(RegistrationTestMailConfiguration.RecordingMailer.resetCodes.get(alias));
        assertNull(RegistrationTestMailConfiguration.RecordingMailer.resetCodes.get(email));
        assertEquals(400, verify(id, "000042").status);
    }

    @Test void mailboxChangedBeforeDeliveryCannotActivateAnUnsentCode() throws Exception {
        String id = request(email).body.path("requestId").asText();
        var user = users.findById(userId).orElseThrow();
        String changedEmail = "changed-" + UUID.randomUUID() + "@cirvia.test";
        user.setEmail(changedEmail); users.saveAndFlush(user); service.deliver(id);
        assertNull(RegistrationTestMailConfiguration.RecordingMailer.resetCodes.get(email));
        assertNull(RegistrationTestMailConfiguration.RecordingMailer.resetCodes.get(changedEmail));
        assertEquals(400, verify(id, "000042").status);
        assertNull(jdbc.queryForObject("select grant_hmac from password_reset_requests where id=?", String.class, id));
    }

    @Test void mailboxChangedAfterVerificationInvalidatesTheGrant() throws Exception {
        String token = grant(); var user = users.findById(userId).orElseThrow(); String hash = user.getPasswordHash();
        user.setEmail("changed-" + UUID.randomUUID() + "@cirvia.test"); users.saveAndFlush(user);
        assertEquals(400, reset(token, NEW).status);
        assertEquals(hash, users.findById(userId).orElseThrow().getPasswordHash());
    }

    @Test void wrongCodeAttemptsPersistAndLockAtFive() throws Exception {
        String id = challenge();
        for (int i=0; i<4; i++) assertEquals(400, verify(id, "999999").status);
        assertEquals(429, verify(id, "999999").status); assertEquals(429, verify(id, "000042").status);
        assertEquals(5, jdbc.queryForObject("select failed_attempts from password_reset_requests where id=?", Integer.class, id));
        assertEquals(200, login(email, OLD).status);
    }

    @Test void expiryAndResendEnforceCooldownAndReplaceCodeOnlyAfterDelivery() throws Exception {
        String id = challenge(); Reply blocked = resend(id);
        assertEquals(429, blocked.status); assertEquals("60", blocked.retryAfter);
        given(clock.instant()).willReturn(start.plusSeconds(300));
        assertEquals(400, verify(id, "000042").status);
        assertEquals(202, resend(id).status); service.deliver(id);
        assertEquals(400, verify(id, "000042").status); assertEquals(200, verify(id, "000043").status);
    }

    @Test void resendRejectsRepeatedRandomCodeAndReusedOtpCannotIssueAnotherGrant() throws Exception {
        String id = challenge(); given(clock.instant()).willReturn(start.plusSeconds(61));
        given(random.nextInt(1_000_000)).willReturn(42, 43);
        assertEquals(202, resend(id).status); service.deliver(id);
        assertEquals(400, verify(id, "000042").status); assertEquals(200, verify(id, "000043").status);
        assertEquals(400, verify(id, "000043").status);
    }

    @Test void mailFailureCannotActivateAnUnsentCodeAndAcceptanceDoesNotClaimSent() throws Exception {
        mail.fail = true;
        Reply reply = request(email); assertEquals(202, reply.status);
        assertFalse(reply.body.path("message").asText().contains("đã gửi"));
        String id = reply.body.path("requestId").asText(); service.deliver(id);
        assertNull(RegistrationTestMailConfiguration.RecordingMailer.resetCodes.get(email));
        assertNull(jdbc.queryForObject("select otp_hmac from password_reset_requests where id=?", String.class, id));
        assertEquals(400, verify(id, "000042").status);
        mail.fail = false; given(clock.instant()).willReturn(start.plusSeconds(61));
        assertEquals(202, resend(id).status); service.deliver(id);
        assertEquals(200, verify(id, "000043").status);
    }

    @Test void failedResendPreservesThePreviouslyDeliveredCode() throws Exception {
        String id = challenge(); mail.fail = true; given(clock.instant()).willReturn(start.plusSeconds(61));
        assertEquals(202, resend(id).status); service.deliver(id);
        assertEquals(200, verify(id, "000042").status);
    }

    @Test void slowSmtpDoesNotHoldTheChallengeLockOrBlockDuplicatePublicRequests() throws Exception {
        String id = request(email).body.path("requestId").asText();
        var sending = new CountDownLatch(1); var release = new CountDownLatch(1);
        doAnswer(call -> { sending.countDown(); assertTrue(release.await(10, TimeUnit.SECONDS)); return call.callRealMethod(); })
                .when(mail).sendPasswordResetCode(eq(email), anyString());
        var pool = Executors.newFixedThreadPool(2);
        try {
            var worker = pool.submit(() -> service.deliver(id)); assertTrue(sending.await(10, TimeUnit.SECONDS));
            var duplicate = pool.submit(() -> request(email));
            assertEquals(202, duplicate.get(2, TimeUnit.SECONDS).status);
            release.countDown(); worker.get(10, TimeUnit.SECONDS);
            assertEquals(200, verify(id, "000042").status);
        } finally { release.countDown(); pool.shutdownNow(); }
    }

    @Test void emailAndIpQuotasApplyEquallyToUnknownAddresses() throws Exception {
        String unknown = "quota-" + UUID.randomUUID() + "@cirvia.test";
        for(int i=0;i<5;i++) assertEquals(202, request(unknown).status);
        Reply blocked = request(unknown); assertEquals(429, blocked.status); assertEquals("3600", blocked.retryAfter);
        for(int i=0;i<15;i++) assertEquals(202, request("quota-" + UUID.randomUUID() + "@cirvia.test").status);
        assertEquals(429, request("quota-" + UUID.randomUUID() + "@cirvia.test").status);
        given(clock.instant()).willReturn(start.plusSeconds(3601)); assertEquals(202, request(unknown).status);
    }

    @Test void resetGrantIsSingleUseExpiresAndRejectsForgedOrLoginTokens() throws Exception {
        String token = grant(); given(clock.instant()).willReturn(start.plusSeconds(300));
        assertEquals(400, reset(token, NEW).status); assertEquals(200, login(email, OLD).status);
        given(clock.instant()).willReturn(start.plusSeconds(301)); token = grant();
        String jwt = login(email, OLD).body.path("token").asText();
        assertEquals(400, reset(jwt, NEW).status);
        assertEquals(400, reset("pr_" + "A".repeat(43), NEW).status);
        assertEquals(204, reset(token, NEW).status); assertEquals(400, reset(token, "Another-test-password!").status);
    }

    @Test void grantCannotSelectAnotherUserAndOldSessionsAreRevokedServerSide() throws Exception {
        String other = "other-" + UUID.randomUUID() + "@cirvia.test";
        RegistrationTestSupport.verified(mvc, json, new RegisterRequest(other, OLD, "Tài khoản B"));
        long otherId = users.findByEmail(other).orElseThrow().getId();
        String firstJwt = login(email, OLD).body.path("token").asText();
        String secondJwt = login(email, OLD).body.path("token").asText();
        String otherJwt = login(other, OLD).body.path("token").asText();
        String token = grant();
        assertEquals(204, call("/password/reset", Map.of("resetToken",token,"newPassword",NEW,"userId",otherId)).status);
        assertEquals(403, me(firstJwt)); assertEquals(403, me(secondJwt)); assertEquals(200, me(otherJwt));
        assertEquals(200, login(other, OLD).status); assertEquals(401, login(other, NEW).status);
        assertEquals(200, login(email, NEW).status);
    }

    @Test void registrationAndRecoveryCodesCannotCrossPurposes() throws Exception {
        String pendingEmail = "pending-" + UUID.randomUUID() + "@cirvia.test";
        Reply registration = call("/register", new RegisterRequest(pendingEmail, OLD, "Đăng ký riêng"));
        String registrationId = registration.body.path("registrationId").asText();
        String registrationCode = RegistrationTestMailConfiguration.RecordingMailer.codes.get(pendingEmail);
        String resetId = challenge();
        String resetCode = RegistrationTestMailConfiguration.RecordingMailer.resetCodes.get(email);
        assertEquals(400, verify(registrationId, registrationCode).status);
        assertEquals(400, call("/register/verify", Map.of("registrationId", resetId, "otp", resetCode)).status);
        assertEquals(400, verify(resetId, registrationCode).status);
        assertEquals(200, verify(resetId, resetCode).status);
        assertEquals(200, call("/register/verify", Map.of("registrationId", registrationId, "otp", registrationCode)).status);
    }

    @Test void weakEqualAndOversizedPasswordsDoNotConsumeGrantOrChangeHash() throws Exception {
        String hash = users.findById(userId).orElseThrow().getPasswordHash(); String token = grant();
        assertEquals(400, reset(token, "short").status); assertEquals(400, reset(token, OLD).status);
        assertEquals(400, reset(token, "x".repeat(73)).status);
        assertEquals(hash, users.findById(userId).orElseThrow().getPasswordHash());
        assertEquals(204, reset(token, NEW).status);
    }

    @Test void simultaneousGrantRedemptionSucceedsOnlyOnce() throws Exception {
        String token = grant(); var pool = Executors.newFixedThreadPool(2); var gate = new CountDownLatch(1);
        try {
            Callable<Integer> action = () -> { gate.await(); return reset(token, NEW).status; };
            var first = pool.submit(action); var second = pool.submit(action); gate.countDown();
            assertEquals(Set.of(204,400), Set.of(first.get(20, TimeUnit.SECONDS),second.get(20, TimeUnit.SECONDS)));
            assertEquals(200, login(email, NEW).status);
        } finally { pool.shutdownNow(); }
    }

    @Test void simultaneousVerificationAndRequestsAreSerialized() throws Exception {
        var pool = Executors.newFixedThreadPool(2);
        try {
            var first = pool.submit(() -> request(email)); var second = pool.submit(() -> request(email));
            String id = first.get(20,TimeUnit.SECONDS).body.path("requestId").asText();
            assertEquals(id,second.get(20,TimeUnit.SECONDS).body.path("requestId").asText());
            service.deliver(id); String code = RegistrationTestMailConfiguration.RecordingMailer.resetCodes.get(email);
            var a = pool.submit(() -> verify(id,code).status); var b = pool.submit(() -> verify(id,code).status);
            assertEquals(Set.of(200,400),Set.of(a.get(20,TimeUnit.SECONDS),b.get(20,TimeUnit.SECONDS)));
        } finally { pool.shutdownNow(); }
    }

    @Test void newRequestInvalidatesAnOlderGrantAndApiValidationDoesNotLeakSecrets() throws Exception {
        String token = grant(); given(clock.instant()).willReturn(start.plusSeconds(61));
        assertEquals(202, request(email).status); assertEquals(400, reset(token,NEW).status);
        assertEquals(400, request("not-an-email").status);
        String id = challenge(); assertEquals(400,verify(id,"12a456").status);
        assertEquals("ResetPassword[redacted]",new vn.cirvia.auth.password.PasswordRequests.Reset(token,NEW).toString());
        assertEquals("VerifyPasswordOtp[redacted]",new vn.cirvia.auth.password.PasswordRequests.Verify(id,"000042").toString());
    }
}
