-- PROPOSED: deliberately outside Flyway's active locations until approval.
-- Additive only. Existing users/statuses/passwords/sessions remain unchanged.
CREATE TABLE pending_registrations (
    id VARCHAR(36) NOT NULL PRIMARY KEY,
    email VARCHAR(255) NOT NULL,
    display_name VARCHAR(50) NOT NULL,
    password_hash VARCHAR(255) NOT NULL,
    otp_hmac VARCHAR(64) NULL,
    expires_at TIMESTAMP(6) NOT NULL,
    resend_available_at TIMESTAMP(6) NOT NULL,
    failed_attempts INT NOT NULL DEFAULT 0,
    created_at TIMESTAMP(6) NOT NULL,
    CONSTRAINT uk_pending_registration_email UNIQUE (email),
    CONSTRAINT chk_pending_attempts CHECK (failed_attempts BETWEEN 0 AND 5)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE INDEX idx_pending_registration_expiry ON pending_registrations(expires_at);

CREATE TABLE registration_rate_limits (
    bucket_key VARCHAR(66) NOT NULL PRIMARY KEY,
    window_started_at TIMESTAMP(6) NOT NULL,
    submissions INT NOT NULL DEFAULT 0
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE INDEX idx_registration_rate_window ON registration_rate_limits(window_started_at);
