package vn.cirvia.auth.registration;

import jakarta.persistence.*;
import java.time.Instant;

@Entity
@Table(name = "pending_registrations")
public class PendingRegistration {
    @Id @Column(length = 36) String id;
    @Column(nullable = false, unique = true, length = 255) String email;
    @Column(name = "display_name", nullable = false, length = 50) String displayName;
    @Column(name = "password_hash", nullable = false, length = 255) String passwordHash;
    @Column(name = "otp_hmac", length = 64) String otpHmac;
    @Column(name = "expires_at", nullable = false) Instant expiresAt;
    @Column(name = "resend_available_at", nullable = false) Instant resendAvailableAt;
    @Column(name = "failed_attempts", nullable = false) int failedAttempts;
    @Column(name = "created_at", nullable = false) Instant createdAt;

    protected PendingRegistration() { }
}
