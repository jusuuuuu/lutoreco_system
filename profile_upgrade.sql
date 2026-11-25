BEGIN;
ALTER TABLE lutoreco.users
    ADD COLUMN IF NOT EXISTS preferred_meals JSONB NOT NULL DEFAULT '[]'::jsonb;
-- Enforce the same case-insensitive username uniqueness as the registration UI.
CREATE UNIQUE INDEX IF NOT EXISTS users_username_lower_uidx
    ON lutoreco.users (lower(username));
CREATE TABLE IF NOT EXISTS lutoreco.profile_session (
    token_digest VARCHAR(64) PRIMARY KEY,
    user_id INTEGER NOT NULL REFERENCES lutoreco.users(user_id) ON DELETE CASCADE,
    expires_at TIMESTAMPTZ NOT NULL,
    failed_attempts INTEGER NOT NULL DEFAULT 0,
    locked_until TIMESTAMPTZ
);
CREATE INDEX IF NOT EXISTS profile_session_user_idx ON lutoreco.profile_session(user_id);
COMMIT;
