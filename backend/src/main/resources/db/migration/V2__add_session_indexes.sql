-- V2: Add indexes for token_hash and revoked_at in user_sessions table

CREATE INDEX idx_sessions_token_hash ON user_sessions(token_hash);
CREATE INDEX idx_sessions_revoked_at ON user_sessions(revoked_at);

