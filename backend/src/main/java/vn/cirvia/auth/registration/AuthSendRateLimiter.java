package vn.cirvia.auth.registration;

import java.time.Instant;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Component;

/** Shared send quotas; callers own the transaction and purpose-specific namespace. */
@Component
public class AuthSendRateLimiter {
    private final RegistrationStorage storage;
    private final RegistrationRateRepository rates;
    private final RegistrationCrypto crypto;

    public AuthSendRateLimiter(RegistrationStorage storage, RegistrationRateRepository rates, RegistrationCrypto crypto) {
        this.storage = storage; this.rates = rates; this.crypto = crypto;
    }

    public void consume(String purpose, String email, String ip, int emailLimit, int ipLimit, Instant now) {
        boolean registration = purpose.equals("registration");
        String prefix = registration ? "" : "password-reset:";
        String code = registration ? "REGISTRATION_RATE_LIMIT" : "PASSWORD_RESET_RATE_LIMIT";
        bucket((registration ? "e:" : "r:") + crypto.hmac(prefix + "email:" + email), emailLimit, now, code);
        bucket((registration ? "i:" : "s:") + crypto.hmac(prefix + "ip:" + ip), ipLimit, now, code);
    }

    public void consumeResetKey(String emailKey, String ip, int emailLimit, int ipLimit, Instant now) {
        bucket("r:" + emailKey, emailLimit, now, "PASSWORD_RESET_RATE_LIMIT");
        bucket("s:" + crypto.hmac("password-reset:ip:" + ip), ipLimit, now, "PASSWORD_RESET_RATE_LIMIT");
    }

    private void bucket(String key, int limit, Instant now, String code) {
        storage.ensureRateBucket(key, now);
        RegistrationRateBucket bucket = rates.findLocked(key).orElseThrow();
        if (!bucket.windowStartedAt.plusSeconds(3600).isAfter(now)) {
            bucket.windowStartedAt = now; bucket.submissions = 0;
        }
        if (bucket.submissions >= limit) throw new RegistrationException(HttpStatus.TOO_MANY_REQUESTS, code,
                "Đã đạt giới hạn yêu cầu. Vui lòng thử lại sau.",
                Math.max(1, bucket.windowStartedAt.plusSeconds(3600).getEpochSecond() - now.getEpochSecond()));
        bucket.submissions++;
    }
}
