-- V4: Initialize Reports Schema for Cirvia Community Safety

CREATE TABLE IF NOT EXISTS reports (
    id BIGINT AUTO_INCREMENT PRIMARY KEY,
    reporter_id BIGINT NOT NULL,
    target_type VARCHAR(20) NOT NULL,
    post_id BIGINT NULL,
    comment_id BIGINT NULL,
    reason VARCHAR(50) NOT NULL,
    detail VARCHAR(1000) NULL,
    state VARCHAR(20) NOT NULL DEFAULT 'PENDING',
    reviewed_by BIGINT NULL,
    reviewed_at TIMESTAMP(6) NULL,
    resolution_note VARCHAR(1000) NULL,
    created_at TIMESTAMP(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    updated_at TIMESTAMP(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6) ON UPDATE CURRENT_TIMESTAMP(6),
    CONSTRAINT fk_reports_reporter FOREIGN KEY (reporter_id) REFERENCES users(id) ON DELETE RESTRICT,
    CONSTRAINT fk_reports_post FOREIGN KEY (post_id) REFERENCES posts(id) ON DELETE RESTRICT,
    CONSTRAINT fk_reports_comment FOREIGN KEY (comment_id) REFERENCES comments(id) ON DELETE RESTRICT,
    CONSTRAINT fk_reports_reviewer FOREIGN KEY (reviewed_by) REFERENCES users(id) ON DELETE RESTRICT,
    CONSTRAINT chk_report_target CHECK (
        (target_type = 'POST' AND post_id IS NOT NULL AND comment_id IS NULL) OR
        (target_type = 'COMMENT' AND post_id IS NULL AND comment_id IS NOT NULL)
    ),
    CONSTRAINT chk_report_reason CHECK (
        reason IN ('INAPPROPRIATE', 'SPAM', 'HARASSMENT', 'FALSE_INFORMATION', 'DANGEROUS', 'OTHER')
    ),
    CONSTRAINT chk_report_state CHECK (
        state IN ('PENDING', 'REVIEWED', 'RESOLVED', 'DISMISSED')
    ),
    CONSTRAINT uq_report_reporter_post_state UNIQUE (reporter_id, post_id, state),
    CONSTRAINT uq_report_reporter_comment_state UNIQUE (reporter_id, comment_id, state)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE INDEX idx_reports_reporter ON reports(reporter_id);
CREATE INDEX idx_reports_post ON reports(post_id);
CREATE INDEX idx_reports_comment ON reports(comment_id);
CREATE INDEX idx_reports_state ON reports(state);
CREATE INDEX idx_reports_created ON reports(created_at);

