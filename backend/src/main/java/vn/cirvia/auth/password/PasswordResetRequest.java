package vn.cirvia.auth.password;

import jakarta.persistence.*;
import java.time.Instant;

@Entity
@Table(name = "password_reset_requests")
public class PasswordResetRequest {
    @Id @Column(length = 36) String id;
    @Column(name = "email_key", nullable = false, unique = true, length = 64) String emailKey;
    @Column(name = "user_id") Long userId;
    @Column(name = "otp_hmac", length = 64) String otpHmac;
    @Column(name = "expires_at", nullable = false) Instant expiresAt;
    @Column(name = "resend_available_at", nullable = false) Instant resendAvailableAt;
    @Column(name = "failed_attempts", nullable = false) int failedAttempts;
    @Column(name = "send_pending", nullable = false) boolean sendPending;
    @Column(name = "grant_hmac", unique = true, length = 64) String grantHmac;
    @Column(name = "grant_expires_at") Instant grantExpiresAt;
    @Column(name = "created_at", nullable = false) Instant createdAt;
    protected PasswordResetRequest() { }
}
