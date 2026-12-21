-- PROPOSED: excluded from runtime Flyway locations pending explicit approval.
-- Additive only; no user, password or session backfill/update.
CREATE TABLE password_reset_requests (
    id VARCHAR(36) NOT NULL PRIMARY KEY,
    email_key VARCHAR(64) NOT NULL,
    user_id BIGINT NULL,
    otp_hmac VARCHAR(64) NULL,
    expires_at TIMESTAMP(6) NOT NULL,
    resend_available_at TIMESTAMP(6) NOT NULL,
    failed_attempts INT NOT NULL DEFAULT 0,
    send_pending BOOLEAN NOT NULL DEFAULT FALSE,
    grant_hmac VARCHAR(64) NULL,
    grant_expires_at TIMESTAMP(6) NULL,
    created_at TIMESTAMP(6) NOT NULL,
    CONSTRAINT uk_password_reset_email UNIQUE (email_key),
    CONSTRAINT uk_password_reset_grant UNIQUE (grant_hmac),
    CONSTRAINT fk_password_reset_user FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE RESTRICT,
    CONSTRAINT chk_password_reset_attempts CHECK (failed_attempts BETWEEN 0 AND 5)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE INDEX idx_password_reset_user ON password_reset_requests(user_id);
CREATE INDEX idx_password_reset_delivery ON password_reset_requests(send_pending, created_at);

-- Existing registration_rate_limits is reused with separate HMAC namespaces.
