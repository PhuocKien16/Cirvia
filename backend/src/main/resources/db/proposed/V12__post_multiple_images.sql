-- D6A REVIEW COPY ONLY. Not in Flyway's active migration location.
-- Do not copy/apply before explicit approval of this exact additive proposal.
-- No ALTER/DROP/UPDATE/backfill of posts.image_url; no stored-file deletion.

CREATE TABLE media_uploads (
    id BIGINT AUTO_INCREMENT PRIMARY KEY,
    owner_id BIGINT NOT NULL,
    storage_key VARCHAR(100) NOT NULL,
    url VARCHAR(500) NOT NULL,
    created_at TIMESTAMP(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    CONSTRAINT fk_media_upload_owner FOREIGN KEY (owner_id) REFERENCES users(id) ON DELETE RESTRICT,
    CONSTRAINT uq_media_upload_storage UNIQUE (storage_key),
    CONSTRAINT uq_media_upload_url UNIQUE (url)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE INDEX idx_media_upload_owner_created ON media_uploads(owner_id, created_at, id);

CREATE TABLE post_media (
    id BIGINT AUTO_INCREMENT PRIMARY KEY,
    post_id BIGINT NOT NULL,
    upload_id BIGINT NULL,
    media_type VARCHAR(16) NOT NULL DEFAULT 'IMAGE',
    url VARCHAR(500) NOT NULL,
    sort_order INT NOT NULL,
    created_at TIMESTAMP(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    CONSTRAINT fk_post_media_post FOREIGN KEY (post_id) REFERENCES posts(id) ON DELETE CASCADE,
    CONSTRAINT fk_post_media_upload FOREIGN KEY (upload_id) REFERENCES media_uploads(id) ON DELETE RESTRICT,
    CONSTRAINT uq_post_media_order UNIQUE (post_id, sort_order),
    CONSTRAINT chk_post_media_type CHECK (media_type = 'IMAGE'),
    CONSTRAINT chk_post_media_order CHECK (sort_order >= 0)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE INDEX idx_post_media_upload ON post_media(upload_id);

-- Application service validates <= 5 unique images and commits order 0..N-1.
-- Reordering uses temporary nonnegative slots inside a locked transaction;
-- no intermediate order is visible to other transactions.
-- upload_id is NULL only for an existing legacy attachment retained by its author.
-- Legacy attachments are read from posts.image_url when post_media has no rows.
