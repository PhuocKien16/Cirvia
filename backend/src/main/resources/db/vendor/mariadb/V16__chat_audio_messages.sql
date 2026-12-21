-- V16: owner approved 0042-A and 0042-B on 2026-11-20; apply only after verified backup.
-- Only three CHECK replacements; no tables, columns, rows, FKs or UNIQUE keys changed.

ALTER TABLE chat_attachments
    DROP CONSTRAINT chk_chat_media_type,
    DROP CONSTRAINT chk_chat_ready_metadata,
    ADD CONSTRAINT chk_chat_media_type CHECK (media_type IN ('IMAGE','VIDEO','AUDIO')),
    ADD CONSTRAINT chk_chat_ready_metadata CHECK (
    upload_status NOT IN ('READY','ATTACHED') OR (
        storage_key IS NOT NULL AND mime_type IS NOT NULL AND size_bytes IS NOT NULL
        AND size_bytes = declared_size_bytes AND mime_type = declared_mime_type AND sha256 IS NOT NULL
        AND (
            (media_type IN ('IMAGE','VIDEO') AND width IS NOT NULL AND height IS NOT NULL AND (
                (media_type='IMAGE' AND mime_type IN ('image/jpeg','image/png','image/webp')
                    AND duration_ms IS NULL AND video_codec IS NULL AND audio_codec IS NULL AND rotation_degrees IS NULL)
                OR (media_type='VIDEO' AND mime_type='video/mp4' AND duration_ms IS NOT NULL
                    AND video_codec IS NOT NULL AND video_codec='h264' AND (audio_codec IS NULL OR audio_codec='aac') AND rotation_degrees IS NOT NULL)
            ))
            OR (media_type='AUDIO' AND mime_type='audio/mp4' AND size_bytes<=10485760
                AND duration_ms IS NOT NULL AND duration_ms BETWEEN 1 AND 120000
                AND audio_codec IS NOT NULL AND audio_codec='aac'
                AND width IS NULL AND height IS NULL AND video_codec IS NULL AND rotation_degrees IS NULL)
        )
    )
);

ALTER TABLE chat_messages
    DROP CONSTRAINT chk_chat_message_shape,
    ADD CONSTRAINT chk_chat_message_shape CHECK (
    (message_type='TEXT' AND body IS NOT NULL AND attachment_id IS NULL AND shared_post_id IS NULL)
    OR (message_type IN ('IMAGE','VIDEO') AND attachment_id IS NOT NULL AND shared_post_id IS NULL)
    OR (message_type='SHARED_POST' AND shared_post_id IS NOT NULL AND attachment_id IS NULL AND body IS NULL)
    OR (message_type='AUDIO' AND attachment_id IS NOT NULL AND shared_post_id IS NULL AND body IS NULL)
);
