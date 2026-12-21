package vn.cirvia.auth.password;

import java.time.Instant;

public record PasswordRecoveryReceipt(String requestId, Instant serverTime, Instant expiresAt,
        Instant resendAvailableAt, String message) {
    @Override public String toString() { return "PasswordRecoveryReceipt[redacted]"; }
}
