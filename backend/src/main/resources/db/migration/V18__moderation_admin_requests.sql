-- T31.8 / decision 0044: explicitly approved; apply after verified backup.
-- Metadata audit for human-requested reanalysis only. No ALTER, content, backfill or enforcement.
CREATE TABLE moderation_admin_requests (
    id BIGINT AUTO_INCREMENT PRIMARY KEY,
    requested_by_id BIGINT NOT NULL,
    client_request_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    job_id BIGINT NOT NULL,
    source_analysis_id BIGINT NULL,
    source_fingerprint CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    action_type VARCHAR(20) NOT NULL,
    reason_code VARCHAR(32) NOT NULL,
    attempt_baseline INT NOT NULL,
    requested_at TIMESTAMP(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    CONSTRAINT fk_mod_request_actor FOREIGN KEY (requested_by_id) REFERENCES users(id) ON DELETE RESTRICT,
    CONSTRAINT fk_mod_request_job FOREIGN KEY (job_id) REFERENCES moderation_jobs(id) ON DELETE RESTRICT,
    CONSTRAINT fk_mod_request_analysis FOREIGN KEY (source_analysis_id) REFERENCES moderation_analyses(id) ON DELETE RESTRICT,
    CONSTRAINT chk_mod_request_action CHECK (action_type='REANALYZE'),
    CONSTRAINT chk_mod_request_reason CHECK (reason_code IN ('RETRY_FAILURE','REVIEW_AGAIN')),
    CONSTRAINT chk_mod_request_attempt CHECK (attempt_baseline>=0),
    CONSTRAINT uq_mod_request_actor_uuid UNIQUE (requested_by_id,client_request_id),
    INDEX idx_mod_request_job (job_id,requested_at,id),
    INDEX idx_mod_request_actor (requested_by_id,requested_at,id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
