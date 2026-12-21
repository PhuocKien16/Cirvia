-- Approved 2026-11-12 for isolated test databases; main database not authorized.
CREATE TABLE user_blocks (
    id BIGINT AUTO_INCREMENT PRIMARY KEY,
    blocker_id BIGINT NOT NULL,
    blocked_id BIGINT NOT NULL,
    created_at TIMESTAMP(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    CONSTRAINT fk_user_block_blocker FOREIGN KEY (blocker_id)
        REFERENCES users(id) ON DELETE RESTRICT,
    CONSTRAINT fk_user_block_blocked FOREIGN KEY (blocked_id)
        REFERENCES users(id) ON DELETE RESTRICT,
    CONSTRAINT uq_user_block_direction UNIQUE (blocker_id, blocked_id),
    CONSTRAINT chk_user_block_distinct CHECK (blocker_id <> blocked_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Blocked list: actor scope, newest first, stable tie-break by id.
CREATE INDEX idx_user_block_list ON user_blocks(blocker_id, created_at, id);
-- Reverse checks and filtering; the unique index already covers forward checks.
CREATE INDEX idx_user_block_reverse ON user_blocks(blocked_id, blocker_id);
