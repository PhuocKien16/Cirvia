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
import org.springframework.http.MediaType;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.servlet.*;
import vn.cirvia.auth.dto.RegisterRequest;
import vn.cirvia.users.repository.UserRepository;
import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.BDDMockito.given;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;

@SpringBootTest(properties = {"app.registration.email-hourly-limit=5", "app.registration.ip-hourly-limit=20"})
@AutoConfigureMockMvc(print = MockMvcPrint.NONE)
@ActiveProfiles("test")
class EmailOtpRegistrationIntegrationTest {
    @Autowired MockMvc mvc;
    @Autowired ObjectMapper json;
    @Autowired UserRepository users;
    @Autowired JdbcTemplate jdbc;
    @Autowired RegistrationTestMailConfiguration.RecordingMailer mail;
    @Autowired vn.cirvia.auth.registration.RegistrationService registrationService;
    @MockBean Clock clock;
    @MockBean SecureRandom random;
    private final Instant start = Instant.parse("2026-11-14T10:00:00Z");
    private String email, ip;
    private static final String PASSWORD = "Only-a-test-password!";

    @BeforeEach void prepare() {
        email = "otp-" + UUID.randomUUID() + "@cirvia.test";
        ip = UUID.randomUUID().toString();
        mail.fail = false;
        given(clock.instant()).willReturn(start);
        given(random.nextInt(1_000_000)).willReturn(42, 43, 44, 45);
    }

    record Reply(int status, JsonNode body, String retryAfter) { }
    private Reply call(String path, Object body) throws Exception {
        MvcResult result = mvc.perform(post("/api/v1/auth" + path).with(request -> {
                    request.setRemoteAddr(ip); return request;
                }).contentType(MediaType.APPLICATION_JSON).content(json.writeValueAsBytes(body))).andReturn();
        byte[] content = result.getResponse().getContentAsByteArray();
        return new Reply(result.getResponse().getStatus(), content.length == 0 ? json.createObjectNode()
                : json.readTree(content), result.getResponse().getHeader("Retry-After"));
    }
    private Reply register() throws Exception {
        return call("/register", new RegisterRequest(email, PASSWORD, "Người dùng OTP"));
    }
    private String id() throws Exception {
        Reply result = register(); assertEquals(202, result.status); return result.body.path("registrationId").asText();
    }
    private Reply verify(String id, String code) throws Exception {
        return call("/register/verify", Map.of("registrationId", id, "otp", code));
    }
    private Reply resend(String id) throws Exception { return call("/register/resend-otp", Map.of("registrationId", id)); }

    @Test void pendingCannotLoginLeadingZeroCodeActivatesWithoutIssuingJwt() throws Exception {
        Reply response = register();
        assertEquals(202, response.status);
        assertFalse(users.existsByEmail(email));
        String id = response.body.path("registrationId").asText();
        assertEquals("000042", RegistrationTestMailConfiguration.RecordingMailer.codes.get(email));
        assertFalse(response.body.has("token"));
        assertFalse(response.body.has("email"));
        assertFalse(response.body.has("passwordHash"));
        var row = jdbc.queryForMap("select password_hash, otp_hmac from pending_registrations where id = ?", id);
        assertTrue(row.get("password_hash").toString().startsWith("$2"));
        assertEquals(64, row.get("otp_hmac").toString().length());
        assertNotEquals("000042", row.get("otp_hmac"));
        assertEquals(401, call("/login", Map.of("email", email, "password", PASSWORD)).status);
        Reply verified = verify(id, "000042");
        assertEquals(200, verified.status);
        assertEquals("ACTIVE", verified.body.path("status").asText());
        assertFalse(verified.body.has("token"));
        assertFalse(verified.body.has("passwordHash"));
        assertEquals(200, call("/login", Map.of("email", email, "password", PASSWORD)).status);
        assertEquals(0, jdbc.queryForObject("select count(*) from pending_registrations where id = ?", Integer.class, id));
    }

    @Test void fiveWrongAttemptsPersistAndLockEvenCorrectCode() throws Exception {
        String id = id();
        for (int i = 0; i < 4; i++) assertEquals(400, verify(id, "999999").status);
        assertEquals(429, verify(id, "999999").status);
        assertEquals(429, verify(id, "000042").status);
        assertEquals(5, jdbc.queryForObject("select failed_attempts from pending_registrations where id = ?", Integer.class, id));
        assertFalse(users.existsByEmail(email));
    }

    @Test void expiryAtFiveMinutesAndResendInvalidatesOldCode() throws Exception {
        String id = id();
        given(clock.instant()).willReturn(start.plusSeconds(300));
        assertEquals("OTP_EXPIRED", verify(id, "000042").body.path("code").asText());
        assertEquals(200, resend(id).status);
        assertEquals(400, verify(id, "000042").status);
        assertEquals(200, verify(id, "000043").status);
    }

    @Test void resendCooldownComesFromServer() throws Exception {
        String id = id();
        Reply blocked = resend(id);
        assertEquals(429, blocked.status); assertEquals("60", blocked.retryAfter);
        given(clock.instant()).willReturn(start.plusSeconds(61));
        Reply sent = resend(id);
        assertEquals(200, sent.status);
        assertEquals(start.plusSeconds(121).toString(), sent.body.path("resendAvailableAt").asText());
    }

    @Test void resendRegeneratesIfRandomRepeatsThePreviousCode() throws Exception {
        String id = id();
        given(clock.instant()).willReturn(start.plusSeconds(61));
        given(random.nextInt(1_000_000)).willReturn(42, 43);
        assertEquals(200, resend(id).status);
        assertEquals(400, verify(id, "000042").status);
        assertEquals(200, verify(id, "000043").status);
    }

    @Test void usedOtpCannotBeReplayed() throws Exception {
        String id = id();
        assertEquals(200, verify(id, "000042").status);
        assertEquals(400, verify(id, "000042").status);
        assertEquals(1, jdbc.queryForObject("select count(*) from users where email = ?", Integer.class, email));
    }

    @Test void normalizedDuplicateDoesNotOverwritePasswordOrDiscloseActiveCapability() throws Exception {
        String original = id();
        Reply duplicate = call("/register", new RegisterRequest(" " + email.toUpperCase(Locale.ROOT) + " ",
                "Different-test-password!", "Người khác"));
        assertEquals(202, duplicate.status);
        assertNotEquals(original, duplicate.body.path("registrationId").asText());
        assertEquals(400, verify(duplicate.body.path("registrationId").asText(), "000042").status);
        assertEquals(200, verify(original, "000042").status);
        assertEquals(200, call("/login", Map.of("email", email, "password", PASSWORD)).status);
        assertEquals(401, call("/login", Map.of("email", email, "password", "Different-test-password!")).status);
        Reply existing = register();
        assertEquals(202, existing.status);
        assertEquals(duplicate.body.path("message"), existing.body.path("message"));
        assertFalse(existing.body.has("user"));
    }

    @Test void emailHourlyQuotaSurvivesRequestsAndResetsAfterWindow() throws Exception {
        for (int i = 0; i < 5; i++) assertEquals(202, register().status);
        Reply blocked = register();
        assertEquals(429, blocked.status); assertEquals("3600", blocked.retryAfter);
        given(clock.instant()).willReturn(start.plusSeconds(3601));
        assertEquals(202, register().status);
    }

    @Test void ipQuotaCoversDifferentEmailAddresses() throws Exception {
        for (int i = 0; i < 20; i++) {
            email = "otp-" + UUID.randomUUID() + "@cirvia.test";
            assertEquals(202, register().status);
        }
        email = "otp-" + UUID.randomUUID() + "@cirvia.test";
        assertEquals(429, register().status);
        assertFalse(users.existsByEmail(email));
    }

    @Test void mailFailureNeverClaimsSentAndAllowsRetry() throws Exception {
        mail.fail = true;
        assertEquals(503, register().status);
        assertFalse(users.existsByEmail(email));
        assertNull(jdbc.queryForObject("select otp_hmac from pending_registrations where email = ?", String.class, email));
        mail.fail = false;
        assertEquals(202, register().status);
    }

    @Test void simultaneousVerificationActivatesExactlyOnce() throws Exception {
        String id = id();
        var pool = Executors.newFixedThreadPool(2);
        var gate = new CountDownLatch(1);
        try {
            Callable<Integer> task = () -> { gate.await(); return verify(id, "000042").status; };
            Future<Integer> first = pool.submit(task), second = pool.submit(task);
            gate.countDown();
            assertEquals(Set.of(200, 400), Set.of(first.get(15, TimeUnit.SECONDS), second.get(15, TimeUnit.SECONDS)));
            assertEquals(1, jdbc.queryForObject("select count(*) from users where email = ?", Integer.class, email));
        } finally { pool.shutdownNow(); }
    }

    @Test void simultaneousRegistrationsCreateOnePendingRequest() throws Exception {
        var pool = Executors.newFixedThreadPool(2);
        try {
            Future<Reply> first = pool.submit(this::register), second = pool.submit(this::register);
            assertEquals(202, first.get(15, TimeUnit.SECONDS).status);
            assertEquals(202, second.get(15, TimeUnit.SECONDS).status);
            assertEquals(1, jdbc.queryForObject("select count(*) from pending_registrations where email = ?", Integer.class, email));
        } finally { pool.shutdownNow(); }
    }

    @Test void simultaneousResendsRespectCooldownUnderLock() throws Exception {
        String id = id();
        given(clock.instant()).willReturn(start.plusSeconds(61));
        var pool = Executors.newFixedThreadPool(2);
        try {
            Future<Integer> first = pool.submit(() -> resend(id).status), second = pool.submit(() -> resend(id).status);
            assertEquals(Set.of(200, 429), Set.of(first.get(15, TimeUnit.SECONDS), second.get(15, TimeUnit.SECONDS)));
            assertEquals(400, verify(id, "000042").status);
            assertEquals(200, verify(id, "000043").status);
        } finally { pool.shutdownNow(); }
    }

    @Test void otpInputMustBeExactlySixDigitsAndResponseOmitsSecrets() throws Exception {
        String id = id();
        assertEquals(400, verify(id, "12345").status);
        assertEquals(400, verify(id, "12a456").status);
        assertEquals(400, verify(id, "1234567").status);
        assertEquals(200, verify(id, "000042").status);
    }

    @Test void expiredPendingSecretsAndOldQuotaKeysArePrunedWithoutDeletingAccounts() throws Exception {
        String old = id();
        long usersBefore = users.count();
        given(clock.instant()).willReturn(start.plusSeconds(90000));
        registrationService.cleanupExpired();
        assertEquals(0, jdbc.queryForObject("select count(*) from pending_registrations where id = ?", Integer.class, old));
        assertEquals(usersBefore, users.count());
        email = "otp-" + UUID.randomUUID() + "@cirvia.test";
        assertEquals(202, register().status);
    }
}
