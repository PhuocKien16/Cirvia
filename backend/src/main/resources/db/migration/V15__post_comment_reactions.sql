-- PROPOSED ONLY -- NOT APPROVED, NOT EXECUTED, NOT AN ACTIVE FLYWAY RESOURCE.
-- Candidate after approval: V15__post_comment_reactions.sql.
-- Recheck active Flyway history/version immediately before allocating V15.
-- Requires a verified backup, maintenance window, preflight and isolated validation.
-- Do not edit V1--V14, run this file now, or silently repair a partially applied migration.

-- Preserve the existing PK, both FKs, every original pair, and created_at.
-- DEFAULT deterministically represents all existing Like rows as LIKE without
-- deleting/copying rows or running an UPDATE/INSERT backfill.
ALTER TABLE post_likes
    ADD COLUMN reaction_type VARCHAR(8) CHARACTER SET ascii COLLATE ascii_bin
        NOT NULL DEFAULT 'LIKE',
    ADD CONSTRAINT chk_post_reaction_type CHECK (
        reaction_type IN ('LIKE', 'LOVE', 'CARE', 'HAHA', 'WOW', 'SAD', 'ANGRY')
    ),
    ADD INDEX idx_post_reaction_summary (post_id, reaction_type);

-- Separate associations follow the existing post_likes convention and enforce
-- real-target integrity without a polymorphic target_id that has no usable FK.
CREATE TABLE comment_reactions (
    user_id BIGINT NOT NULL,
    comment_id BIGINT NOT NULL,
    reaction_type VARCHAR(8) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    created_at TIMESTAMP(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    PRIMARY KEY (user_id, comment_id),
    CONSTRAINT fk_comment_reaction_user FOREIGN KEY (user_id)
        REFERENCES users(id) ON DELETE CASCADE,
    CONSTRAINT fk_comment_reaction_comment FOREIGN KEY (comment_id)
        REFERENCES comments(id) ON DELETE CASCADE,
    CONSTRAINT chk_comment_reaction_type CHECK (
        reaction_type IN ('LIKE', 'LOVE', 'CARE', 'HAHA', 'WOW', 'SAD', 'ANGRY')
    ),
    INDEX idx_comment_reaction_summary (comment_id, reaction_type)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- SQL above is intended to execute once under versioned Flyway control.
-- A subsequent Flyway run skips an already successful V15; do not rerun raw DDL.
-- MySQL/MariaDB DDL can commit partially: on failure STOP, inspect actual metadata
-- and retain backup/data. Never DROP tables/columns or repair history automatically.
-- See ADR 0039 for data verification, compatibility and safe rollback limitations.
