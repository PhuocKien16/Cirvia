-- V17: separately approved 0043-A Backend and 0043-B migration by owner.
-- Apply after isolated validation and a verified, restorable backup. Preserve all existing data.
CREATE TABLE story_uploads (
    id BIGINT AUTO_INCREMENT PRIMARY KEY,
    uploader_id BIGINT NOT NULL,
    client_upload_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    media_type VARCHAR(16) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    storage_key VARCHAR(100) CHARACTER SET ascii COLLATE ascii_bin NULL,
    declared_mime_type VARCHAR(100) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    declared_size_bytes BIGINT NOT NULL,
    mime_type VARCHAR(100) CHARACTER SET ascii COLLATE ascii_bin NULL,
    size_bytes BIGINT NULL,
    sha256 CHAR(64) CHARACTER SET ascii COLLATE ascii_bin NULL,
    width INT NULL,
    height INT NULL,
    duration_ms BIGINT NULL,
    rotation_degrees SMALLINT NULL,
    video_codec VARCHAR(32) CHARACTER SET ascii COLLATE ascii_bin NULL,
    audio_codec VARCHAR(32) CHARACTER SET ascii COLLATE ascii_bin NULL,
    upload_status VARCHAR(16) NOT NULL DEFAULT 'PENDING',
    upload_version BIGINT NOT NULL DEFAULT 0,
    upload_lease_until TIMESTAMP(6) NULL,
    created_at TIMESTAMP(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    updated_at TIMESTAMP(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    expires_at TIMESTAMP(6) NULL,
    attached_at TIMESTAMP(6) NULL,
    CONSTRAINT fk_story_upload_user FOREIGN KEY (uploader_id) REFERENCES users(id) ON DELETE RESTRICT,
    CONSTRAINT uq_story_client_upload UNIQUE (uploader_id,client_upload_id),
    CONSTRAINT uq_story_storage UNIQUE (storage_key),
    CONSTRAINT uq_story_upload_owner UNIQUE (id,uploader_id),
    CONSTRAINT chk_story_declared CHECK (
        (media_type='IMAGE' AND declared_mime_type IN ('image/jpeg','image/png','image/webp') AND declared_size_bytes BETWEEN 1 AND 5242880)
        OR (media_type='VIDEO' AND declared_mime_type='video/mp4' AND declared_size_bytes BETWEEN 1 AND 10485760)
    ),
    CONSTRAINT chk_story_upload_status CHECK (upload_status IN ('PENDING','UPLOADING','READY','ATTACHED','FAILED','EXPIRED')),
    CONSTRAINT chk_story_upload_version CHECK (upload_version>=0),
    CONSTRAINT chk_story_ready CHECK (upload_status NOT IN ('READY','ATTACHED') OR (
        storage_key IS NOT NULL AND mime_type IS NOT NULL AND mime_type=declared_mime_type
        AND size_bytes IS NOT NULL AND size_bytes=declared_size_bytes AND sha256 IS NOT NULL
        AND width IS NOT NULL AND height IS NOT NULL AND width>0 AND height>0
        AND ((media_type='IMAGE' AND CAST(width AS UNSIGNED)*height<=20000000
            AND duration_ms IS NULL AND rotation_degrees IS NULL AND video_codec IS NULL AND audio_codec IS NULL)
        OR (media_type='VIDEO' AND duration_ms IS NOT NULL AND duration_ms BETWEEN 1 AND 15000
            AND GREATEST(width,height)<=1920 AND LEAST(width,height)<=1080
            AND rotation_degrees IS NOT NULL AND rotation_degrees IN (0,90,180,270)
            AND video_codec IS NOT NULL AND video_codec='h264' AND (audio_codec IS NULL OR audio_codec='aac')))
    )),
    CONSTRAINT chk_story_upload_lifetime CHECK (
        (upload_status='ATTACHED' AND attached_at IS NOT NULL AND expires_at IS NULL)
        OR (upload_status<>'ATTACHED' AND expires_at IS NOT NULL)
    ),
    INDEX idx_story_upload_quota (uploader_id,created_at,id),
    INDEX idx_story_upload_expiry (expires_at,id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE stories (
    id BIGINT AUTO_INCREMENT PRIMARY KEY,
    author_id BIGINT NOT NULL,
    upload_id BIGINT NOT NULL,
    client_story_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    caption TEXT NULL,
    created_at TIMESTAMP(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    expires_at TIMESTAMP(6) NOT NULL,
    deleted_at TIMESTAMP(6) NULL,
    CONSTRAINT fk_story_author FOREIGN KEY (author_id) REFERENCES users(id) ON DELETE RESTRICT,
    CONSTRAINT fk_story_upload_owner FOREIGN KEY (upload_id,author_id) REFERENCES story_uploads(id,uploader_id) ON DELETE RESTRICT,
    CONSTRAINT uq_story_upload_claim UNIQUE (upload_id),
    CONSTRAINT uq_story_client_publish UNIQUE (author_id,client_story_id),
    CONSTRAINT chk_story_caption CHECK (caption IS NULL OR CHAR_LENGTH(caption)<=500),
    CONSTRAINT chk_story_24h CHECK (TIMESTAMPDIFF(MICROSECOND,created_at,expires_at)=86400000000),
    INDEX idx_story_author_created (author_id,created_at,id),
    INDEX idx_story_expiry (expires_at,id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE story_views (
    story_id BIGINT NOT NULL,
    viewer_id BIGINT NOT NULL,
    first_viewed_at TIMESTAMP(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    PRIMARY KEY (story_id,viewer_id),
    CONSTRAINT fk_story_view_story FOREIGN KEY (story_id) REFERENCES stories(id) ON DELETE RESTRICT,
    CONSTRAINT fk_story_view_user FOREIGN KEY (viewer_id) REFERENCES users(id) ON DELETE RESTRICT,
    INDEX idx_story_viewer (viewer_id,story_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

ALTER TABLE chat_messages
    ADD COLUMN story_id BIGINT NULL,
    ADD CONSTRAINT fk_chat_story FOREIGN KEY (story_id) REFERENCES stories(id) ON DELETE RESTRICT,
    ADD INDEX idx_chat_story_replay (story_id,sender_id,client_message_id),
    DROP CONSTRAINT chk_chat_message_shape,
    ADD CONSTRAINT chk_chat_message_shape CHECK (
        (story_id IS NULL AND (
            (message_type='TEXT' AND body IS NOT NULL AND attachment_id IS NULL AND shared_post_id IS NULL)
            OR (message_type IN ('IMAGE','VIDEO') AND attachment_id IS NOT NULL AND shared_post_id IS NULL)
            OR (message_type='SHARED_POST' AND shared_post_id IS NOT NULL AND attachment_id IS NULL AND body IS NULL)
            OR (message_type='AUDIO' AND attachment_id IS NOT NULL AND shared_post_id IS NULL AND body IS NULL)
        ))
        OR (message_type='STORY_REPLY' AND body IS NOT NULL AND CHAR_LENGTH(body) BETWEEN 1 AND 2000
            AND attachment_id IS NULL AND shared_post_id IS NULL)
    );
