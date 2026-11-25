BEGIN;
ALTER TABLE lutoreco.users ADD COLUMN IF NOT EXISTS is_banned BOOLEAN NOT NULL DEFAULT FALSE;
CREATE TABLE IF NOT EXISTS lutoreco.admin_session (
 token_digest VARCHAR(64) PRIMARY KEY,
 user_id INTEGER NOT NULL REFERENCES lutoreco.users(user_id) ON DELETE CASCADE,
 expires_at TIMESTAMPTZ NOT NULL
);
CREATE INDEX IF NOT EXISTS admin_session_user_idx ON lutoreco.admin_session(user_id);
CREATE TABLE IF NOT EXISTS lutoreco.admin_password_otp (
 user_id INTEGER PRIMARY KEY REFERENCES lutoreco.users(user_id) ON DELETE CASCADE,
 challenge_id VARCHAR(64) UNIQUE NOT NULL,
 otp_digest VARCHAR(64) NOT NULL,
 old_hash_digest VARCHAR(64) NOT NULL,
 new_hash VARCHAR(255) NOT NULL,
 expires_at TIMESTAMPTZ NOT NULL,
 sent_at TIMESTAMPTZ NOT NULL,
 failed_attempts INTEGER NOT NULL DEFAULT 0 CHECK (failed_attempts BETWEEN 0 AND 5),
 window_started TIMESTAMPTZ NOT NULL,
 send_count INTEGER NOT NULL CHECK (send_count BETWEEN 1 AND 5),
 consumed BOOLEAN NOT NULL DEFAULT FALSE
);
CREATE TABLE IF NOT EXISTS lutoreco.dish_image (
 image_id VARCHAR(32) PRIMARY KEY,
 image_bytes BYTEA NOT NULL
);
COMMIT;
