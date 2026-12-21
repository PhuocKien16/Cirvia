-- REVIEW PROPOSAL ONLY. NOT an active Flyway migration. DO NOT EXECUTE without owner approval.
-- Candidate version: V13, based on repo V1-V12 plus vendor V6 on 2026-11-18.
-- FIX-T25-T26 read-only DB audit: MariaDB 10.11.16, successful Flyway V1-V12, no moderation tables.
-- Coordinated approval plan: this V13 first, enforcement proposal V14 second; neither is applied here.
-- Recheck actual database vendor/version/Flyway history and take a backup before any later application.
-- No user/post/comment/report/notification rows are modified by this proposal.

CREATE TABLE moderation_jobs (
    id BIGINT AUTO_INCREMENT PRIMARY KEY,
    target_type VARCHAR(7) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    post_id BIGINT NULL,
    comment_id BIGINT NULL,
    source_fingerprint CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    configured_model VARCHAR(128) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    rule_version VARCHAR(200) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    redaction_version VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    job_status VARCHAR(20) NOT NULL DEFAULT 'QUEUED',
    attempt_count INT NOT NULL DEFAULT 0,
    next_attempt_at TIMESTAMP(6) NULL,
    locked_until TIMESTAMP(6) NULL,
    created_at TIMESTAMP(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    updated_at TIMESTAMP(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6) ON UPDATE CURRENT_TIMESTAMP(6),
    CONSTRAINT fk_mod_job_post FOREIGN KEY (post_id) REFERENCES posts(id) ON DELETE RESTRICT,
    CONSTRAINT fk_mod_job_comment FOREIGN KEY (comment_id) REFERENCES comments(id) ON DELETE RESTRICT,
    CONSTRAINT chk_mod_job_target CHECK (
        (target_type = 'POST' AND post_id IS NOT NULL AND comment_id IS NULL) OR
        (target_type = 'COMMENT' AND post_id IS NULL AND comment_id IS NOT NULL)
    ),
    CONSTRAINT chk_mod_job_status CHECK (job_status IN ('QUEUED', 'PROCESSING', 'COMPLETED', 'FAILED', 'SUPERSEDED')),
    CONSTRAINT chk_mod_job_attempt CHECK (attempt_count >= 0),
    -- Separate non-null target unique keys avoid MySQL's NULL behavior in a polymorphic composite key.
    CONSTRAINT uq_mod_job_post UNIQUE (post_id, source_fingerprint, configured_model, rule_version, redaction_version),
    CONSTRAINT uq_mod_job_comment UNIQUE (comment_id, source_fingerprint, configured_model, rule_version, redaction_version),
    INDEX idx_mod_dispatch (job_status, next_attempt_at, id),
    INDEX idx_mod_job_post (post_id, job_status),
    INDEX idx_mod_job_comment (comment_id, job_status)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE moderation_analyses (
    id BIGINT AUTO_INCREMENT PRIMARY KEY,
    job_id BIGINT NOT NULL,
    attempt_number INT NOT NULL,
    provider_attempts INT NOT NULL DEFAULT 0,
    analysis_status VARCHAR(20) NOT NULL,
    provider_flagged BOOLEAN NULL,
    category_flags JSON NULL,
    category_scores JSON NULL,
    category_applied_input_types JSON NULL,
    provider_model VARCHAR(200) CHARACTER SET ascii COLLATE ascii_bin NULL,
    provider_request_id VARCHAR(200) CHARACTER SET ascii COLLATE ascii_bin NULL,
    recommended_action VARCHAR(20) NULL,
    priority_level VARCHAR(10) NULL,
    priority_rank TINYINT NULL,
    risk_priority_score DECIMAL(6,3) NULL,
    rule_version VARCHAR(200) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    reason_codes JSON NOT NULL,
    error_code VARCHAR(80) CHARACTER SET ascii COLLATE ascii_bin NULL,
    evaluated_at TIMESTAMP(6) NOT NULL,
    valid_until TIMESTAMP(6) NULL,
    CONSTRAINT fk_mod_analysis_job FOREIGN KEY (job_id) REFERENCES moderation_jobs(id) ON DELETE RESTRICT,
    CONSTRAINT uq_mod_analysis_attempt UNIQUE (job_id, attempt_number),
    CONSTRAINT chk_mod_analysis_attempt CHECK (attempt_number > 0),
    CONSTRAINT chk_mod_provider_attempts CHECK (provider_attempts >= 0 AND provider_attempts <= 2),
    CONSTRAINT chk_mod_analysis_status CHECK (analysis_status IN ('COMPLETED', 'FAILED', 'UNAVAILABLE')),
    CONSTRAINT chk_mod_action CHECK (recommended_action IS NULL OR recommended_action IN ('ALLOW', 'WARNING', 'REVIEW')),
    CONSTRAINT chk_mod_priority CHECK (
        (priority_level IS NULL AND priority_rank IS NULL) OR
        (priority_level IS NOT NULL AND priority_rank IS NOT NULL AND (
            (priority_level = 'LOW' AND priority_rank = 1) OR
            (priority_level = 'MEDIUM' AND priority_rank = 2) OR
            (priority_level = 'HIGH' AND priority_rank = 3)
        ))
    ),
    CONSTRAINT chk_mod_risk_score CHECK (risk_priority_score IS NULL OR (risk_priority_score >= 0 AND risk_priority_score <= 100)),
    CONSTRAINT chk_mod_complete CHECK (
        (analysis_status = 'COMPLETED' AND provider_flagged IS NOT NULL AND category_flags IS NOT NULL
            AND category_scores IS NOT NULL AND category_applied_input_types IS NOT NULL AND provider_model IS NOT NULL
            AND provider_request_id IS NOT NULL AND recommended_action IS NOT NULL AND priority_level IS NOT NULL AND error_code IS NULL)
        OR (analysis_status IN ('FAILED', 'UNAVAILABLE') AND recommended_action IS NULL AND priority_level IS NULL
            AND priority_rank IS NULL AND risk_priority_score IS NULL AND error_code IS NOT NULL)
    ),
    INDEX idx_mod_review (analysis_status, recommended_action, priority_rank, risk_priority_score, evaluated_at, id),
    INDEX idx_mod_analysis_job_time (job_id, evaluated_at, id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Proposed review ordering: priority_rank DESC, risk_priority_score DESC (NULL last), evaluated_at ASC, id ASC.
-- This is a sorted query design, NOT a heap. Exclude superseded jobs and re-check current source fingerprint.
-- Retention and an atomic outbox implementation require approval; no cleanup or dispatcher SQL is executed here.
