-- T31.9 / 0045 PROPOSAL ONLY. Outside Flyway; DO NOT EXECUTE before explicit approval.
-- Candidate V19 after actual V18; only 5 new tables, no backfill or old-table ALTER.
-- Permanent erasure/purge is NOT included.

CREATE TABLE enforcement_cases (
    id BIGINT AUTO_INCREMENT PRIMARY KEY,
    target_type VARCHAR(7) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    post_id BIGINT NULL,
    comment_id BIGINT NULL,
    owner_id BIGINT NOT NULL,
    revision BIGINT NOT NULL DEFAULT 0,
    active_hide_decision_id BIGINT NULL,
    deletion_state VARCHAR(16) NOT NULL DEFAULT 'NONE',
    deletion_requested_at TIMESTAMP(6) NULL,
    deletion_eligible_at TIMESTAMP(6) NULL,
    created_at TIMESTAMP(6) NOT NULL,
    updated_at TIMESTAMP(6) NOT NULL,
    CONSTRAINT fk_enf_case_post FOREIGN KEY (post_id) REFERENCES posts(id) ON DELETE RESTRICT,
    CONSTRAINT fk_enf_case_comment FOREIGN KEY (comment_id) REFERENCES comments(id) ON DELETE RESTRICT,
    CONSTRAINT fk_enf_case_owner FOREIGN KEY (owner_id) REFERENCES users(id) ON DELETE RESTRICT,
    INDEX idx_enf_case_owner (owner_id, id),
    CONSTRAINT uq_enf_case_post UNIQUE (post_id),
    CONSTRAINT uq_enf_case_comment UNIQUE (comment_id),
    CONSTRAINT chk_enf_case_target CHECK (
        (target_type = 'POST' AND post_id IS NOT NULL AND comment_id IS NULL) OR
        (target_type = 'COMMENT' AND post_id IS NULL AND comment_id IS NOT NULL)
    ),
    CONSTRAINT chk_enf_case_revision CHECK (revision >= 0),
    CONSTRAINT chk_enf_deletion_state CHECK (
        (deletion_state='NONE' AND deletion_requested_at IS NULL AND deletion_eligible_at IS NULL)
        OR (deletion_state IN ('REQUESTED','SOFT_DELETED') AND deletion_requested_at IS NOT NULL
            AND deletion_eligible_at IS NOT NULL AND deletion_eligible_at >= deletion_requested_at)
    )
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE enforcement_decisions (
    id BIGINT AUTO_INCREMENT PRIMARY KEY,
    case_id BIGINT NOT NULL,
    case_revision BIGINT NOT NULL,
    actor_id BIGINT NOT NULL,
    command_key CHAR(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    command_fingerprint CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    action VARCHAR(16) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    visibility_before VARCHAR(20) NOT NULL,
    visibility_after VARCHAR(20) NOT NULL,
    public_reason VARCHAR(1000) NOT NULL,
    private_note VARCHAR(1000) NULL,
    source_report_id BIGINT NULL,
    related_hide_decision_id BIGINT NULL,
    created_at TIMESTAMP(6) NOT NULL,
    CONSTRAINT fk_enf_decision_case FOREIGN KEY (case_id) REFERENCES enforcement_cases(id) ON DELETE RESTRICT,
    CONSTRAINT fk_enf_decision_actor FOREIGN KEY (actor_id) REFERENCES users(id) ON DELETE RESTRICT,
    CONSTRAINT fk_enf_decision_report FOREIGN KEY (source_report_id) REFERENCES reports(id) ON DELETE RESTRICT,
    CONSTRAINT uq_enf_decision_case_key UNIQUE (id, case_id),
    CONSTRAINT uq_enf_case_revision UNIQUE (case_id, case_revision),
    CONSTRAINT uq_enf_command UNIQUE (actor_id, command_key),
    CONSTRAINT fk_enf_restore_source FOREIGN KEY (related_hide_decision_id, case_id)
        REFERENCES enforcement_decisions(id, case_id) ON DELETE RESTRICT,
    CONSTRAINT chk_enf_decision_revision CHECK (case_revision > 0),
    CONSTRAINT chk_enf_reason CHECK (CHAR_LENGTH(TRIM(public_reason)) BETWEEN 1 AND 1000),
    CONSTRAINT chk_enf_decision_transition CHECK (
        (action = 'HIDE' AND visibility_before = 'PUBLISHED' AND visibility_after = 'HIDDEN' AND related_hide_decision_id IS NULL)
        OR (action = 'RESTORE' AND visibility_before = 'HIDDEN' AND visibility_after = 'PUBLISHED' AND related_hide_decision_id IS NOT NULL)
        OR (action IN ('REQUEST_DELETE','CANCEL_DELETE') AND visibility_before='HIDDEN' AND visibility_after='HIDDEN' AND related_hide_decision_id IS NOT NULL)
        OR (action='SOFT_DELETE' AND visibility_before='HIDDEN' AND visibility_after='DELETED' AND related_hide_decision_id IS NOT NULL)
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
    restoration_decision_id BIGINT NULL,
    created_at TIMESTAMP(6) NOT NULL,
    CONSTRAINT fk_appeal_event_restore FOREIGN KEY (restoration_decision_id) REFERENCES enforcement_decisions(id) ON DELETE RESTRICT,
    CONSTRAINT fk_appeal_event_appeal FOREIGN KEY (appeal_id) REFERENCES content_appeals(id) ON DELETE RESTRICT,
    CONSTRAINT fk_appeal_event_actor FOREIGN KEY (actor_id) REFERENCES users(id) ON DELETE RESTRICT,
    CONSTRAINT uq_appeal_event_revision UNIQUE (appeal_id, appeal_revision),
    CONSTRAINT uq_appeal_command UNIQUE (actor_id, command_key),
    CONSTRAINT chk_appeal_event_revision CHECK (appeal_revision >= 0),
    CONSTRAINT chk_appeal_restoration CHECK (
        (status_after='ACCEPTED' AND restoration_decision_id IS NOT NULL)
        OR (status_after<>'ACCEPTED' AND restoration_decision_id IS NULL)
    ),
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
        (decision_id IS NOT NULL AND appeal_event_id IS NULL AND type IN ('CONTENT_HIDDEN', 'CONTENT_RESTORED', 'DELETE_REQUESTED', 'DELETE_CANCELLED', 'CONTENT_SOFT_DELETED'))
        OR (decision_id IS NULL AND appeal_event_id IS NOT NULL AND type IN ('APPEAL_RECEIVED', 'APPEAL_ACCEPTED', 'APPEAL_REJECTED'))
    ),
    INDEX idx_content_notice_inbox (recipient_id, created_at, id),
    INDEX idx_content_notice_unread (recipient_id, read_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

