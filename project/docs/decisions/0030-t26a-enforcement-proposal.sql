-- REVIEW PROPOSAL ONLY. Outside Flyway/classpath. DO NOT EXECUTE without owner approval.
-- FIX-T25-T26 read-only DB audit: MariaDB 10.11.16, successful Flyway V1-V12, no enforcement/appeal tables.
-- Candidate version: V14 in the coordinated plan, AFTER proposed T25A V13; both require owner approval.
-- This resolves the earlier proposal-number ambiguity without creating or applying an active migration.
-- Verify actual MySQL/MariaDB version, CHECK/FK support, flyway_schema_history and backups first.
-- No backfill, visibility update, delete, existing-table ALTER or notification delivery is executed here.

CREATE TABLE enforcement_cases (
    id BIGINT AUTO_INCREMENT PRIMARY KEY,
    target_type VARCHAR(7) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    post_id BIGINT NULL,
    comment_id BIGINT NULL,
    revision BIGINT NOT NULL DEFAULT 0,
    active_hide_decision_id BIGINT NULL,
    created_at TIMESTAMP(6) NOT NULL,
    updated_at TIMESTAMP(6) NOT NULL,
    CONSTRAINT fk_enf_case_post FOREIGN KEY (post_id) REFERENCES posts(id) ON DELETE RESTRICT,
    CONSTRAINT fk_enf_case_comment FOREIGN KEY (comment_id) REFERENCES comments(id) ON DELETE RESTRICT,
    CONSTRAINT uq_enf_case_post UNIQUE (post_id),
    CONSTRAINT uq_enf_case_comment UNIQUE (comment_id),
    CONSTRAINT chk_enf_case_target CHECK (
        (target_type = 'POST' AND post_id IS NOT NULL AND comment_id IS NULL) OR
        (target_type = 'COMMENT' AND post_id IS NULL AND comment_id IS NOT NULL)
    ),
    CONSTRAINT chk_enf_case_revision CHECK (revision >= 0)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE enforcement_decisions (
    id BIGINT AUTO_INCREMENT PRIMARY KEY,
    case_id BIGINT NOT NULL,
    case_revision BIGINT NOT NULL,
    actor_id BIGINT NOT NULL,
    command_key CHAR(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    command_fingerprint CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    action VARCHAR(7) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    visibility_before VARCHAR(20) NOT NULL,
    visibility_after VARCHAR(20) NOT NULL,
    public_reason VARCHAR(1000) NOT NULL,
    private_note VARCHAR(1000) NULL,
    source_report_id BIGINT NULL,
    resolves_decision_id BIGINT NULL,
    created_at TIMESTAMP(6) NOT NULL,
    CONSTRAINT fk_enf_decision_case FOREIGN KEY (case_id) REFERENCES enforcement_cases(id) ON DELETE RESTRICT,
    CONSTRAINT fk_enf_decision_actor FOREIGN KEY (actor_id) REFERENCES users(id) ON DELETE RESTRICT,
    CONSTRAINT fk_enf_decision_report FOREIGN KEY (source_report_id) REFERENCES reports(id) ON DELETE RESTRICT,
    CONSTRAINT uq_enf_decision_case_key UNIQUE (id, case_id),
    CONSTRAINT uq_enf_case_revision UNIQUE (case_id, case_revision),
    CONSTRAINT uq_enf_command UNIQUE (actor_id, command_key),
    CONSTRAINT fk_enf_restore_source FOREIGN KEY (resolves_decision_id, case_id)
        REFERENCES enforcement_decisions(id, case_id) ON DELETE RESTRICT,
    CONSTRAINT chk_enf_decision_revision CHECK (case_revision > 0),
    CONSTRAINT chk_enf_reason CHECK (CHAR_LENGTH(TRIM(public_reason)) BETWEEN 1 AND 1000),
    CONSTRAINT chk_enf_decision_transition CHECK (
        (action = 'HIDE' AND visibility_before = 'PUBLISHED' AND visibility_after = 'HIDDEN' AND resolves_decision_id IS NULL)
        OR (action = 'RESTORE' AND visibility_before = 'HIDDEN' AND visibility_after = 'PUBLISHED' AND resolves_decision_id IS NOT NULL)
    ),
    INDEX idx_enf_history (case_id, created_at, id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Only a new proposed table is altered; the circular reference starts NULL on case creation.
ALTER TABLE enforcement_cases ADD CONSTRAINT fk_enf_active_hide
    FOREIGN KEY (active_hide_decision_id, id) REFERENCES enforcement_decisions(id, case_id) ON DELETE RESTRICT;

CREATE TABLE content_appeals (
    id BIGINT AUTO_INCREMENT PRIMARY KEY,
    decision_id BIGINT NOT NULL,
    owner_id BIGINT NOT NULL,
    reason VARCHAR(1000) NOT NULL,
    status VARCHAR(12) CHARACTER SET ascii COLLATE ascii_bin NOT NULL DEFAULT 'SUBMITTED',
    revision BIGINT NOT NULL DEFAULT 0,
    created_at TIMESTAMP(6) NOT NULL,
    updated_at TIMESTAMP(6) NOT NULL,
    CONSTRAINT fk_appeal_decision FOREIGN KEY (decision_id) REFERENCES enforcement_decisions(id) ON DELETE RESTRICT,
    CONSTRAINT fk_appeal_owner FOREIGN KEY (owner_id) REFERENCES users(id) ON DELETE RESTRICT,
    CONSTRAINT uq_appeal_decision UNIQUE (decision_id),
    CONSTRAINT chk_appeal_status CHECK (status IN ('SUBMITTED', 'ACCEPTED', 'REJECTED')),
    CONSTRAINT chk_appeal_revision CHECK (revision >= 0),
    CONSTRAINT chk_appeal_reason CHECK (CHAR_LENGTH(TRIM(reason)) BETWEEN 1 AND 1000),
    INDEX idx_appeal_admin (status, created_at, id),
    INDEX idx_appeal_owner (owner_id, created_at, id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE content_appeal_events (
    id BIGINT AUTO_INCREMENT PRIMARY KEY,
    appeal_id BIGINT NOT NULL,
    appeal_revision BIGINT NOT NULL,
    actor_id BIGINT NOT NULL,
    command_key CHAR(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    command_fingerprint CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    status_before VARCHAR(12) CHARACTER SET ascii COLLATE ascii_bin NULL,
    status_after VARCHAR(12) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    public_reason VARCHAR(1000) NOT NULL,
    private_note VARCHAR(1000) NULL,
    created_at TIMESTAMP(6) NOT NULL,
    CONSTRAINT fk_appeal_event_appeal FOREIGN KEY (appeal_id) REFERENCES content_appeals(id) ON DELETE RESTRICT,
    CONSTRAINT fk_appeal_event_actor FOREIGN KEY (actor_id) REFERENCES users(id) ON DELETE RESTRICT,
    CONSTRAINT uq_appeal_event_revision UNIQUE (appeal_id, appeal_revision),
    CONSTRAINT uq_appeal_command UNIQUE (actor_id, command_key),
    CONSTRAINT chk_appeal_event_revision CHECK (appeal_revision >= 0),
    CONSTRAINT chk_appeal_event_reason CHECK (CHAR_LENGTH(TRIM(public_reason)) BETWEEN 1 AND 1000),
    CONSTRAINT chk_appeal_event_transition CHECK (
        (status_before IS NULL AND status_after = 'SUBMITTED' AND appeal_revision = 0)
        OR (status_before IS NOT NULL AND status_before = 'SUBMITTED' AND status_after IN ('ACCEPTED', 'REJECTED') AND appeal_revision = 1)
    ),
    INDEX idx_appeal_event_history (appeal_id, created_at, id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Durable in-app inbox written in the SAME transaction as a confirmed decision/event.
-- No external push/email, no async delivery success claim, no use of friend_notifications.
CREATE TABLE content_notifications (
    id BIGINT AUTO_INCREMENT PRIMARY KEY,
    recipient_id BIGINT NOT NULL,
    decision_id BIGINT NULL,
    appeal_event_id BIGINT NULL,
    type VARCHAR(20) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    template_version SMALLINT NOT NULL DEFAULT 1,
    created_at TIMESTAMP(6) NOT NULL,
    read_at TIMESTAMP(6) NULL,
    CONSTRAINT fk_content_notice_recipient FOREIGN KEY (recipient_id) REFERENCES users(id) ON DELETE RESTRICT,
    CONSTRAINT fk_content_notice_decision FOREIGN KEY (decision_id) REFERENCES enforcement_decisions(id) ON DELETE RESTRICT,
    CONSTRAINT fk_content_notice_appeal FOREIGN KEY (appeal_event_id) REFERENCES content_appeal_events(id) ON DELETE RESTRICT,
    CONSTRAINT uq_content_notice_decision UNIQUE (recipient_id, decision_id, type),
    CONSTRAINT uq_content_notice_appeal UNIQUE (recipient_id, appeal_event_id, type),
    CONSTRAINT chk_content_notice_template CHECK (template_version = 1),
    CONSTRAINT chk_content_notice_source CHECK (
        (decision_id IS NOT NULL AND appeal_event_id IS NULL AND type IN ('CONTENT_HIDDEN', 'CONTENT_RESTORED'))
        OR (decision_id IS NULL AND appeal_event_id IS NOT NULL AND type IN ('APPEAL_RECEIVED', 'APPEAL_ACCEPTED', 'APPEAL_REJECTED'))
    ),
    INDEX idx_content_notice_inbox (recipient_id, created_at, id),
    INDEX idx_content_notice_unread (recipient_id, read_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Service invariants (FKs alone cannot enforce authorization/business rules):
-- * Only ACTIVE ADMIN can enforce/review. Actor comes from server auth, not request JSON.
-- * Source report must target this same content; do not change ReportState automatically.
-- * RESTORE resolves the current case's HIDE, after checking parent and deletion state under locks.
-- * Appeal submission/event actor and notification recipient must be the content owner.
-- * Review event actors must be authorized admins; the terminal event is append-only.
-- * Same actor/key with a different canonical command fingerprint is 409, never another effect.
-- * A same-state plan with a new key is 409; accepted-command retries replay existing result.
-- * Never attach transient AI observation IDs as durable foreign keys.
-- Recovery: disable new writes first; preserve audit/inbox data and existing visibility. No automatic DROP,
-- no mass RESTORE and no old-version deployment that bypasses required hidden-parent/media checks.
-- No retention purge is approved; audit/case/appeal records are retained pending an explicit policy.
