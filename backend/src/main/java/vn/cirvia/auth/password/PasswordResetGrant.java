package vn.cirvia.auth.password;

import java.time.Instant;

public record PasswordResetGrant(String resetToken, Instant serverTime, Instant expiresAt) {
    @Override public String toString() { return "PasswordResetGrant[redacted]"; }
}
