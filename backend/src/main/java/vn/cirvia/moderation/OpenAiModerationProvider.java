package vn.cirvia.moderation;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import java.io.IOException;
import java.net.SocketTimeoutException;
import java.time.Duration;
import java.util.*;
import org.springframework.http.HttpHeaders;
import org.springframework.http.MediaType;
import org.springframework.web.client.ResourceAccessException;
import org.springframework.web.client.RestClient;
import org.springframework.web.client.RestClientException;
import vn.cirvia.moderation.config.ModerationProperties;

public final class OpenAiModerationProvider implements ModerationProvider {
    public static final String ENDPOINT = "https://api.openai.com/v1/moderations";
    public static final Set<String> CATEGORIES = Set.of("harassment", "harassment/threatening", "hate", "hate/threatening",
            "illicit", "illicit/violent", "self-harm", "self-harm/instructions", "self-harm/intent",
            "sexual", "sexual/minors", "violence", "violence/graphic");
    private static final Set<String> NULLABLE_FLAGS = Set.of("illicit", "illicit/violent");
    private static final int MAX_RESPONSE_BYTES = 65536;
    private final ModerationProperties properties;
    private final RestClient client;
    private final ObjectMapper mapper;
    private final TextRedactor redactor = new TextRedactor();

    public OpenAiModerationProvider(ModerationProperties properties, RestClient client, ObjectMapper mapper) {
        this.properties = properties; this.client = client; this.mapper = mapper;
    }
    @Override public Result analyze(String text) {
        if (!properties.enabled()) return Result.unavailable("DISABLED", 0);
        if (properties.apiKey() == null || properties.apiKey().isBlank()) return Result.unavailable("MISSING_API_KEY", 0);
        if (properties.apiKey().chars().anyMatch(c -> c < 33 || c > 126)
                || !properties.model().matches("[A-Za-z0-9._:-]{1,128}")) return Result.failure(Status.FAILED, "INVALID_CONFIGURATION", 0);
        if (text == null || text.isBlank() || text.length() > 3000) return Result.failure(Status.FAILED, "INVALID_INPUT", 0);
        String input = redactor.redact(text.replace(properties.apiKey(), "[CREDENTIAL]"));
        for (int attempt = 1; attempt <= properties.maxAttempts(); attempt++) {
            Attempt outcome;
            try {
                final int number = attempt;
                outcome = client.post().uri(ENDPOINT)
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + properties.apiKey())
                        .contentType(MediaType.APPLICATION_JSON).body(Map.of("model", properties.model(), "input", input))
                        .exchange((request, response) -> {
                            int status = response.getStatusCode().value();
                            if (status == 200) {
                                byte[] body = response.getBody().readNBytes(MAX_RESPONSE_BYTES + 1);
                                if (body.length > MAX_RESPONSE_BYTES) return new Attempt(Result.failure(Status.FAILED, "RESPONSE_TOO_LARGE", number), false);
                                return new Attempt(parse(body, number), false);
                            }
                            if (status == 401 || status == 403) return new Attempt(Result.unavailable("AUTHENTICATION_ERROR", number), false);
                            if (status == 429) {
                                byte[] body = response.getBody().readNBytes(MAX_RESPONSE_BYTES + 1);
                                boolean quota = false;
                                if (body.length <= MAX_RESPONSE_BYTES) {
                                    try { quota = "insufficient_quota".equals(mapper.readTree(body).path("error").path("code").asText()); }
                                    catch (IOException | RuntimeException ignored) { /* Never expose the upstream error body. */ }
                                }
                                String retryAfter = response.getHeaders().getFirst(HttpHeaders.RETRY_AFTER);
                                // A long/unknown Retry-After is not shortened into an immediate retry.
                                boolean retry = retryAfter == null || shortRetryAfter(retryAfter, properties.retryBackoff());
                                return new Attempt(Result.unavailable(quota ? "QUOTA_EXCEEDED" : "RATE_LIMITED", number), !quota && retry);
                            }
                            boolean temporary = status == 500 || status == 502 || status == 503 || status == 504;
                            return new Attempt(Result.failure(temporary ? Status.UNAVAILABLE : Status.FAILED,
                                    temporary ? "UPSTREAM_UNAVAILABLE" : status==404 ? "MODEL_UNAVAILABLE" : "HTTP_" + status, number), temporary);
                        });
            } catch (ResourceAccessException failure) {
                boolean timeout = hasCause(failure, SocketTimeoutException.class);
                outcome = new Attempt(Result.unavailable(timeout ? "TIMEOUT" : "NETWORK_ERROR", attempt), true);
            } catch (RestClientException | IllegalArgumentException failure) {
                outcome = new Attempt(Result.failure(Status.FAILED, "CLIENT_ERROR", attempt), false);
            }
            if (!outcome.retry() || attempt == properties.maxAttempts()) return outcome.result();
            if (Thread.currentThread().isInterrupted()) return Result.unavailable("INTERRUPTED", attempt);
            try { Thread.sleep(properties.retryBackoff().toMillis()); }
            catch (InterruptedException interrupted) { Thread.currentThread().interrupt(); return Result.unavailable("INTERRUPTED", attempt); }
        }
        return Result.unavailable("RETRY_EXHAUSTED", properties.maxAttempts());
    }
    private static boolean shortRetryAfter(String value, Duration backoff) {
        try { long seconds = Long.parseLong(value); return seconds >= 0 && seconds <= backoff.toSeconds(); }
        catch (NumberFormatException ignored) { return false; }
    }
    private static boolean hasCause(Throwable error, Class<? extends Throwable> type) {
        for (Throwable current = error; current != null; current = current.getCause()) if (type.isInstance(current)) return true;
        return false;
    }
    private Result parse(byte[] bytes, int attempts) {
        try {
            JsonNode root = mapper.readTree(bytes);
            if (root == null || !metadata(root.get("id")) || !metadata(root.get("model"))
                    || !root.path("results").isArray() || root.path("results").size() != 1) return invalid(attempts);
            JsonNode result = root.path("results").get(0);
            if (!result.path("flagged").isBoolean() || !result.path("categories").isObject()
                    || !result.path("category_scores").isObject() || !result.path("category_applied_input_types").isObject()) return invalid(attempts);
            var flags = new LinkedHashMap<String, Boolean>();
            var scores = new LinkedHashMap<String, Double>();
            var inputTypes = new LinkedHashMap<String, List<String>>();
            var fields = result.path("categories").fields();
            while (fields.hasNext()) {
                var field = fields.next(); String key = field.getKey(); JsonNode value = field.getValue();
                if (!key.matches("[a-z][a-z0-9/-]{0,79}") || (!value.isBoolean() && !(value.isNull() && NULLABLE_FLAGS.contains(key)))) return invalid(attempts);
                flags.put(key, value.isNull() ? null : value.booleanValue());
            }
            fields = result.path("category_scores").fields();
            while (fields.hasNext()) {
                var field = fields.next(); JsonNode value = field.getValue();
                if (!value.isNumber() || !Double.isFinite(value.doubleValue()) || value.doubleValue() < 0 || value.doubleValue() > 1) return invalid(attempts);
                scores.put(field.getKey(), value.doubleValue());
            }
            fields = result.path("category_applied_input_types").fields();
            while (fields.hasNext()) {
                var field = fields.next(); JsonNode value = field.getValue();
                if (!value.isArray()) return invalid(attempts);
                var types = new ArrayList<String>();
                for (JsonNode type : value) {
                    if (!type.isTextual() || !Set.of("text", "image").contains(type.textValue())) return invalid(attempts);
                    types.add(type.textValue());
                }
                inputTypes.put(field.getKey(), types);
            }
            if (!flags.keySet().containsAll(CATEGORIES) || !flags.keySet().equals(scores.keySet()) || !flags.keySet().equals(inputTypes.keySet())) return invalid(attempts);
            return new Result(Status.COMPLETED, result.path("flagged").booleanValue(), flags, scores, inputTypes,
                    root.path("model").textValue(), root.path("id").textValue(), null, attempts);
        } catch (IOException | RuntimeException ignored) { return invalid(attempts); }
    }
    private static Result invalid(int attempts) { return Result.failure(Status.FAILED, "INVALID_RESPONSE", attempts); }
    private static boolean metadata(JsonNode value) {
        return value != null && value.isTextual() && value.textValue().matches("[A-Za-z0-9._:/-]{1,200}");
    }
    private record Attempt(Result result, boolean retry) {}
}
