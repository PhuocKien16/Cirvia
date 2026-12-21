-- Proposed V9__create_saved_posts.sql. Main database application requires explicit approval.
-- Additive: keep existing users, posts, likes, comments and all prior migrations unchanged.
CREATE TABLE saved_posts (
    id BIGINT AUTO_INCREMENT PRIMARY KEY,
    user_id BIGINT NOT NULL,
    post_id BIGINT NOT NULL,
    created_at TIMESTAMP(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    CONSTRAINT fk_saved_post_user FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE RESTRICT,
    CONSTRAINT fk_saved_post_post FOREIGN KEY (post_id) REFERENCES posts(id) ON DELETE RESTRICT,
    CONSTRAINT uq_saved_post_user_post UNIQUE (user_id, post_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE INDEX idx_saved_post_list ON saved_posts(user_id, created_at, id);
CREATE INDEX idx_saved_post_post ON saved_posts(post_id);
