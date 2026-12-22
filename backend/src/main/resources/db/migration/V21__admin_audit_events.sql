-- T34 / decision 0049: additive administrative audit log table; apply after verified backup.
-- Append-only structured audit records written atomically inside admin action transactions.
-- No full content snapshots, secrets, credentials or tokens are stored here.
CREATE TABLE admin_audit_events (
    id BIGINT AUTO_INCREMENT PRIMARY KEY,
    actor_id BIGINT NOT NULL,
    action_type VARCHAR(40) NOT NULL,
    target_type VARCHAR(30) NOT NULL,
    target_id BIGINT NOT NULL,
    previous_state VARCHAR(40) NULL,
    new_state VARCHAR(40) NULL,
    reason VARCHAR(1000) NULL,
    related_type VARCHAR(40) NULL,
    related_id BIGINT NULL,
    correlation_id VARCHAR(64) NULL,
    occurred_at TIMESTAMP(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    CONSTRAINT fk_admin_audit_actor FOREIGN KEY (actor_id) REFERENCES users(id) ON DELETE RESTRICT,
    CONSTRAINT chk_admin_audit_action CHECK (
        action_type IN (
            'ACCOUNT_LOCK',
            'ACCOUNT_UNLOCK',
            'CONTENT_HIDE',
            'CONTENT_RESTORE',
            'CONTENT_DELETE_REQUEST',
            'CONTENT_DELETE_CANCEL',
            'CONTENT_SOFT_DELETE',
            'REPORT_REVIEW',
            'REPORT_RESOLVE',
            'REPORT_DISMISS',
            'APPEAL_ACCEPT',
            'APPEAL_REJECT',
            'MODERATION_REANALYZE'
        )
    ),
    CONSTRAINT chk_admin_audit_target CHECK (
        target_type IN ('USER', 'POST', 'COMMENT', 'REPORT', 'APPEAL', 'MODERATION_JOB')
    ),
    INDEX idx_admin_audit_occurred (occurred_at, id),
    INDEX idx_admin_audit_action (action_type, occurred_at, id),
    INDEX idx_admin_audit_target (target_type, target_id, occurred_at, id),
    INDEX idx_admin_audit_actor (actor_id, occurred_at, id),
    INDEX idx_admin_audit_related (related_type, related_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
