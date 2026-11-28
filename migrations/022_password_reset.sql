BEGIN;

SET LOCAL lock_timeout = '5s';

CREATE TABLE IF NOT EXISTS lutoreco.password_reset_otp (
    email_key VARCHAR(64) PRIMARY KEY,

    user_id INTEGER
        REFERENCES lutoreco.users(user_id)
        ON DELETE CASCADE,

    challenge_id VARCHAR(64) NOT NULL UNIQUE,
    otp_digest VARCHAR(64) NOT NULL,
    old_hash_digest VARCHAR(64),

    expires_at TIMESTAMPTZ NOT NULL,
    sent_at TIMESTAMPTZ NOT NULL,

    failed_attempts INTEGER NOT NULL DEFAULT 0
        CHECK (failed_attempts BETWEEN 0 AND 5),

    window_started TIMESTAMPTZ NOT NULL,

    send_count INTEGER NOT NULL DEFAULT 1
        CHECK (send_count BETWEEN 1 AND 5),

    consumed BOOLEAN NOT NULL DEFAULT FALSE
);

COMMIT;