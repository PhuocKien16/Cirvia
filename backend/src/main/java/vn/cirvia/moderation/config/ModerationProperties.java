package vn.cirvia.moderation.config;

import java.time.Duration;
import java.util.Map;
import jakarta.validation.Valid;
import jakarta.validation.constraints.*;
import org.springframework.boot.context.properties.ConfigurationProperties;
import org.springframework.boot.context.properties.bind.DefaultValue;
import org.springframework.validation.annotation.Validated;

@ConfigurationProperties("app.moderation")
@Validated
public record ModerationProperties(
        @DefaultValue("false") boolean enabled,
        @DefaultValue("") String apiKey,
        @DefaultValue("omni-moderation-latest") @NotBlank String model,
        @DefaultValue("2s") Duration connectTimeout,
        @DefaultValue("5s") Duration readTimeout,
        @DefaultValue("200ms") Duration retryBackoff,
        @DefaultValue("2") @Min(1) @Max(2) int maxAttempts,
        @DefaultValue("2") @Min(1) @Max(4) int workers,
        @DefaultValue("64") @Min(1) @Max(512) int queueCapacity,
        @DefaultValue("512") @Min(1) @Max(10000) int cacheEntries,
        @DefaultValue("1h") Duration cacheTtl,
        @DefaultValue("30s") Duration failureCooldown,
        @DefaultValue("t25a-observe-flags-v1") @NotBlank String ruleVersion,
        @DefaultValue @Valid Ranking ranking) {

    public ModerationProperties {
        if (!positive(connectTimeout, Duration.ofSeconds(10)) || !positive(readTimeout, Duration.ofSeconds(30))
                || retryBackoff == null || retryBackoff.isNegative() || retryBackoff.compareTo(Duration.ofSeconds(2)) > 0
                || !positive(cacheTtl, Duration.ofHours(24)) || !positive(failureCooldown, Duration.ofMinutes(5))) {
            throw new IllegalArgumentException("Invalid moderation timeout or cache duration configuration");
        }
    }
    private static boolean positive(Duration value, Duration maximum) {
        return value != null && !value.isNegative() && !value.isZero() && value.compareTo(maximum) <= 0;
    }
    @Override public String toString() { return "ModerationProperties[configuration redacted]"; }

    public record Ranking(@DefaultValue("false") boolean enabled,
                          @DefaultValue("unconfigured") String version,
                          Map<String, Double> weights, Double mediumThreshold, Double highThreshold) {
        public Ranking {
            weights = weights == null ? Map.of() : Map.copyOf(weights);
            if (enabled && (version == null || version.isBlank() || "unconfigured".equals(version)
                    || weights.isEmpty() || !vn.cirvia.moderation.OpenAiModerationProvider.CATEGORIES.containsAll(weights.keySet())
                    || weights.values().stream().anyMatch(w -> !Double.isFinite(w) || w < 0 || w > 1)
                    || mediumThreshold == null || highThreshold == null || !Double.isFinite(mediumThreshold)
                    || !Double.isFinite(highThreshold) || mediumThreshold < 0 || highThreshold > 100
                    || mediumThreshold >= highThreshold)) {
                throw new IllegalArgumentException("Ranking requires an explicit version, weights and validated 0-100 thresholds");
            }
        }
    }
}
