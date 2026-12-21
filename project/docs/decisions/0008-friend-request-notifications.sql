-- Reviewed proposal, approved by the user for isolated test databases only (2026-11-12).
-- Active migration: backend/src/main/resources/db/migration/V7__create_friend_notifications.sql.
-- Additive only; V1-V6 and existing user/friendship records remain intact.
CREATE TABLE friend_notifications (
    id BIGINT AUTO_INCREMENT PRIMARY KEY,
    recipient_id BIGINT NOT NULL,
    actor_id BIGINT NOT NULL,
    friendship_id BIGINT NOT NULL,
    request_version BIGINT NOT NULL,
    type VARCHAR(24) NOT NULL,
    created_at TIMESTAMP(6) NOT NULL,
    read_at TIMESTAMP(6) NULL,
    CONSTRAINT fk_friend_notification_recipient FOREIGN KEY (recipient_id) REFERENCES users(id),
    CONSTRAINT fk_friend_notification_actor FOREIGN KEY (actor_id) REFERENCES users(id),
    CONSTRAINT fk_friend_notification_request FOREIGN KEY (friendship_id) REFERENCES friendships(id),
    CONSTRAINT uq_friend_notification_event UNIQUE (friendship_id, request_version, type),
    CONSTRAINT chk_friend_notification_type CHECK (type IN ('FRIEND_REQUEST', 'FRIEND_ACCEPTED')),
    CONSTRAINT chk_friend_notification_people CHECK (recipient_id <> actor_id),
    CONSTRAINT chk_friend_notification_version CHECK (request_version >= 0)
);
CREATE INDEX idx_friend_notification_inbox ON friend_notifications(recipient_id, created_at, id);
CREATE INDEX idx_friend_notification_unread ON friend_notifications(recipient_id, read_at);

-- Existing pending invitations also get a real notification, once.
INSERT INTO friend_notifications(recipient_id, actor_id, friendship_id, request_version, type, created_at)
SELECT addressee_id, requester_id, id, version, 'FRIEND_REQUEST', updated_at
FROM friendships WHERE status = 'PENDING';
