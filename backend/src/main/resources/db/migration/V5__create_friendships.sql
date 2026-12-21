-- Task 09: additive canonical relationship table; existing records are untouched.
CREATE TABLE friendships (
    id BIGINT AUTO_INCREMENT PRIMARY KEY,
    requester_id BIGINT NOT NULL,
    addressee_id BIGINT NOT NULL,
    user_low_id BIGINT NOT NULL,
    user_high_id BIGINT NOT NULL,
    status VARCHAR(20) NOT NULL,
    version BIGINT NOT NULL DEFAULT 0,
    created_at TIMESTAMP(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    updated_at TIMESTAMP(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    responded_at TIMESTAMP(6) NULL,
    CONSTRAINT fk_friendship_requester FOREIGN KEY (requester_id) REFERENCES users(id) ON DELETE RESTRICT,
    CONSTRAINT fk_friendship_addressee FOREIGN KEY (addressee_id) REFERENCES users(id) ON DELETE RESTRICT,
    CONSTRAINT uq_friendship_pair UNIQUE (user_low_id, user_high_id),
    CONSTRAINT chk_friendship_pair CHECK (
        user_low_id < user_high_id AND
        ((requester_id = user_low_id AND addressee_id = user_high_id) OR
         (requester_id = user_high_id AND addressee_id = user_low_id))
    ),
    CONSTRAINT chk_friendship_status CHECK (status IN ('PENDING', 'ACCEPTED', 'REJECTED', 'CANCELED')),
    CONSTRAINT chk_friendship_version CHECK (version >= 0),
    CONSTRAINT chk_friendship_response CHECK (
        (status = 'PENDING' AND responded_at IS NULL) OR
        (status <> 'PENDING' AND responded_at IS NOT NULL)
    )
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE INDEX idx_friendship_incoming ON friendships(addressee_id, status, updated_at, id);
CREATE INDEX idx_friendship_outgoing ON friendships(requester_id, status, updated_at, id);
