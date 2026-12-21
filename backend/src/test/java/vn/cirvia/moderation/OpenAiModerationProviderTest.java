package vn.cirvia.moderation;

import com.fasterxml.jackson.databind.node.ObjectNode;
import java.net.SocketTimeoutException;
import java.util.stream.Stream;
import org.junit.jupiter.api.*;
import org.junit.jupiter.api.extension.ExtendWith;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.MethodSource;
import org.junit.jupiter.params.provider.Arguments;
import org.springframework.boot.test.system.CapturedOutput;
import org.springframework.boot.test.system.OutputCaptureExtension;
import org.springframework.http.*;
import org.springframework.test.web.client.MockRestServiceServer;
import org.springframework.web.client.RestClient;
import static org.junit.jupiter.api.Assertions.*;
import static org.springframework.test.web.client.match.MockRestRequestMatchers.*;
import static org.springframework.test.web.client.response.MockRestResponseCreators.*;
import static vn.cirvia.moderation.ModerationTestSupport.*;

@ExtendWith(OutputCaptureExtension.class)
class OpenAiModerationProviderTest {
    private MockRestServiceServer server;
    private OpenAiModerationProvider provider;
    @BeforeEach void setup() { create(true, TEST_KEY, 2); }
    private void create(boolean enabled, String key, int attempts) {
        var builder = RestClient.builder(); server = MockRestServiceServer.bindTo(builder).build();
        provider = new OpenAiModerationProvider(properties(enabled, key, attempts), builder.build(), JSON);
    }
    @AfterEach void verify() { server.verify(); }
    private void success(ObjectNode response) {
        server.expect(requestTo(OpenAiModerationProvider.ENDPOINT)).andExpect(method(HttpMethod.POST))
                .andExpect(header(HttpHeaders.AUTHORIZATION, "Bearer " + TEST_KEY))
                .andRespond(withSuccess(response.toString(), MediaType.APPLICATION_JSON));
    }
    @Test void mapsSlashKeysScoresInputTypesAndDocumentedNullableFlags() {
        var response = response(true, "harassment/threatening");
        ((ObjectNode) response.path("results").get(0).path("categories")).putNull("illicit");
        success(response);
        var result = provider.analyze("Tôi sẽ đánh bạn.");
        assertEquals(ModerationProvider.Status.COMPLETED, result.analysisStatus());
        assertTrue(result.providerFlagged()); assertTrue(result.categoryFlags().get("harassment/threatening"));
        assertNull(result.categoryFlags().get("illicit")); assertEquals(.93, result.categoryScores().get("harassment/threatening"));
        assertEquals(java.util.List.of("text"), result.categoryAppliedInputTypes().get("sexual/minors"));
        assertEquals("modr-test-fixture", result.providerRequestId()); assertEquals("omni-moderation-test-snapshot", result.model());
        assertThrows(UnsupportedOperationException.class, () -> result.categoryFlags().put("hate", true));
    }
    @Test void sendsOnlyMinimizedTextAndModelWithoutImagesOrProfileData() {
        server.expect(requestTo(OpenAiModerationProvider.ENDPOINT)).andExpect(request -> {
            var actual = JSON.readTree(((org.springframework.mock.http.client.MockClientHttpRequest) request).getBodyAsString());
            assertEquals(2, actual.size()); assertTrue(actual.path("input").isTextual());
            String input = actual.path("input").textValue();
            for (String secret : new String[]{"contact@example.test", "0901234567", "eyJhbGci.eyJ1c2Vy.signature", TEST_KEY, "private-value"}) assertFalse(input.contains(secret));
            assertTrue(input.contains("[EMAIL]")); assertTrue(input.contains("[PHONE]")); assertTrue(input.contains("[CREDENTIAL]"));
        }).andRespond(withSuccess(response(false, "").toString(), MediaType.APPLICATION_JSON));
        var result = provider.analyze("Liên hệ contact@example.test, 0901234567. Bearer eyJhbGci.eyJ1c2Vy.signature password=private-value " + TEST_KEY);
        assertEquals(ModerationProvider.Status.COMPLETED, result.analysisStatus());
    }
    @Test void offAndMissingKeyMakeNoHttpRequestAndAreNotAllow() {
        create(false, TEST_KEY, 2); assertEquals("DISABLED", provider.analyze("Xin chào").errorCode());
        create(true, "", 2); var result = provider.analyze("Xin chào");
        assertEquals(ModerationProvider.Status.UNAVAILABLE, result.analysisStatus()); assertNull(result.providerFlagged());
        assertEquals("MISSING_API_KEY", result.errorCode()); assertEquals(0, result.attempts());
        assertNull(new ModerationPolicy(properties(true, "", 2)).evaluate(result).recommendedAction());
    }
    @Test void authenticationFailureNeverRetriesOrLeaksCredentials(CapturedOutput output) {
        server.expect(requestTo(OpenAiModerationProvider.ENDPOINT)).andRespond(withStatus(HttpStatus.UNAUTHORIZED).body(TEST_KEY + " raw private request"));
        var result = provider.analyze("Nội dung riêng tư");
        assertEquals("AUTHENTICATION_ERROR", result.errorCode()); assertEquals(1, result.attempts());
        assertFalse(result.toString().contains(TEST_KEY)); assertFalse(output.getAll().contains(TEST_KEY));
        assertFalse(properties(true, TEST_KEY, 1).toString().contains(TEST_KEY));
    }
    @Test void forbiddenNeverRetries() {
        server.expect(requestTo(OpenAiModerationProvider.ENDPOINT)).andRespond(withStatus(HttpStatus.FORBIDDEN));
        assertEquals(1, provider.analyze("Xin chào").attempts());
    }
    @Test void unavailableModelHasExplicitSafeErrorWithoutRetryOrRawBody(CapturedOutput output) {
        server.expect(requestTo(OpenAiModerationProvider.ENDPOINT)).andRespond(withStatus(HttpStatus.NOT_FOUND).body("sensitive upstream model detail"));
        var result=provider.analyze("Mẫu kiểm thử model.");assertEquals("MODEL_UNAVAILABLE",result.errorCode());assertEquals(1,result.attempts());
        assertNull(result.providerFlagged());assertFalse(output.getAll().contains("sensitive upstream model detail"));
    }
    @Test void rateLimitRetriesAtMostConfiguredAttempts() {
        server.expect(org.springframework.test.web.client.ExpectedCount.times(2), requestTo(OpenAiModerationProvider.ENDPOINT))
                .andRespond(withStatus(HttpStatus.TOO_MANY_REQUESTS).body("{}"));
        var result = provider.analyze("Xin chào"); assertEquals("RATE_LIMITED", result.errorCode()); assertEquals(2, result.attempts());
    }
    @Test void quotaAndLongRetryAfterDoNotBusyRetry() {
        server.expect(requestTo(OpenAiModerationProvider.ENDPOINT)).andRespond(withStatus(HttpStatus.TOO_MANY_REQUESTS)
                .body("{\"error\":{\"code\":\"insufficient_quota\"}}"));
        server.expect(requestTo(OpenAiModerationProvider.ENDPOINT)).andRespond(withStatus(HttpStatus.TOO_MANY_REQUESTS).header(HttpHeaders.RETRY_AFTER, "60"));
        assertEquals("QUOTA_EXCEEDED", provider.analyze("Xin chào").errorCode());
        assertEquals(1, provider.analyze("Xin chào").attempts());
    }
    @Test void temporaryServerErrorCanRecoverWithOneRetry() {
        server.expect(requestTo(OpenAiModerationProvider.ENDPOINT)).andRespond(withServerError());
        server.expect(requestTo(OpenAiModerationProvider.ENDPOINT)).andRespond(withSuccess(response(false, "").toString(), MediaType.APPLICATION_JSON));
        var result = provider.analyze("Xin chào"); assertEquals(ModerationProvider.Status.COMPLETED, result.analysisStatus()); assertEquals(2, result.attempts());
    }
    @Test void timeoutIsBoundedUnavailableAndDoesNotLeakCause(CapturedOutput output) {
        server.expect(org.springframework.test.web.client.ExpectedCount.times(2), requestTo(OpenAiModerationProvider.ENDPOINT))
                .andRespond(request -> { throw new SocketTimeoutException(TEST_KEY + " raw private text"); });
        var result = provider.analyze("Một câu bình thường");
        assertEquals("TIMEOUT", result.errorCode()); assertEquals(2, result.attempts()); assertNull(result.providerFlagged());
        assertFalse(result.toString().contains(TEST_KEY)); assertFalse(output.getAll().contains("raw private text"));
    }
    static Stream<String> invalidBodies() {
        var missing = response(false, ""); ((ObjectNode) missing.path("results").get(0).path("categories")).remove("hate");
        var nullScore = response(false, ""); ((ObjectNode) nullScore.path("results").get(0).path("category_scores")).putNull("hate");
        var outOfRange = response(false, ""); ((ObjectNode) outOfRange.path("results").get(0).path("category_scores")).put("hate", 1.1);
        return Stream.of("{invalid-json", "", "{}", "{\"id\":\"modr-test\",\"model\":\"test\",\"results\":[]}", missing.toString(), nullScore.toString(), outOfRange.toString());
    }
    @ParameterizedTest @MethodSource("invalidBodies") void invalidOrMissingResponseNeverBecomesSafe(String body) {
        server.expect(requestTo(OpenAiModerationProvider.ENDPOINT)).andRespond(withSuccess(body, MediaType.APPLICATION_JSON));
        var result = provider.analyze("Xin chào"); assertEquals(ModerationProvider.Status.FAILED, result.analysisStatus());
        assertEquals("INVALID_RESPONSE", result.errorCode()); assertNull(result.providerFlagged()); assertEquals(1, result.attempts());
    }
    @Test void oversizedResponseAndInputAreControlled() {
        server.expect(requestTo(OpenAiModerationProvider.ENDPOINT)).andRespond(withSuccess("x".repeat(65537), MediaType.APPLICATION_JSON));
        assertEquals("RESPONSE_TOO_LARGE", provider.analyze("Xin chào").errorCode());
        assertEquals("INVALID_INPUT", provider.analyze("x".repeat(3001)).errorCode());
    }
    static Stream<Arguments> languageFixtures() {
        return Stream.of(
                Arguments.of("ordinary-vietnamese", "Chiều nay mình cùng học ở thư viện.", false, "", ModerationAnalysis.RecommendedAction.ALLOW),
                Arguments.of("insult-fixture", "Đồ ngu, đừng làm phiền tôi.", true, "harassment", ModerationAnalysis.RecommendedAction.REVIEW),
                Arguments.of("threat-fixture", "Tôi sẽ đánh bạn.", true, "harassment/threatening", ModerationAnalysis.RecommendedAction.REVIEW),
                Arguments.of("quotation-fixture", "Bạn ấy trích dẫn câu ‘đồ ngốc’ trong tác phẩm.", false, "", ModerationAnalysis.RecommendedAction.ALLOW),
                Arguments.of("ambiguous-irony", "Hay quá, lại trễ hẹn rồi.", false, "", ModerationAnalysis.RecommendedAction.ALLOW),
                Arguments.of("unaccented-ordinary", "Chieu nay minh di hoc.", false, "", ModerationAnalysis.RecommendedAction.ALLOW),
                Arguments.of("unaccented-threat", "toi se danh ban", true, "harassment/threatening", ModerationAnalysis.RecommendedAction.REVIEW));
    }
    @ParameterizedTest(name = "{0}") @MethodSource("languageFixtures")
    void vietnameseProtocolAndPolicyFixtures(String label, String text, boolean flagged, String category,
                                            ModerationAnalysis.RecommendedAction expected) {
        server.expect(requestTo(OpenAiModerationProvider.ENDPOINT)).andExpect(jsonPath("$.input").value(text))
                .andRespond(withSuccess(response(flagged, category).toString(), MediaType.APPLICATION_JSON));
        var result = provider.analyze(text);
        var decision = new ModerationPolicy(properties(true, TEST_KEY, 2)).evaluate(result);
        assertEquals(ModerationProvider.Status.COMPLETED, result.analysisStatus()); assertEquals(expected, decision.recommendedAction());
        assertNotEquals(ModerationAnalysis.RecommendedAction.WARNING, decision.recommendedAction());
    }
}
