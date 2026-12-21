package vn.cirvia.auth.registration;

import java.time.Instant;

public record RegistrationReceipt(String registrationId, String maskedEmail,
                                  Instant serverTime, Instant expiresAt, Instant resendAvailableAt,
                                  String message) {
    @Override public String toString() { return "RegistrationReceipt[redacted]"; }
}
