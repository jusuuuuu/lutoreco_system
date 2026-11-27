BEGIN;

CREATE TABLE IF NOT EXISTS lutoreco.scan_photo (
    history_id INTEGER PRIMARY KEY
        REFERENCES lutoreco.history(history_id)
        ON DELETE CASCADE,

    image_bytes BYTEA NOT NULL,

    mime_type VARCHAR(50) NOT NULL
        DEFAULT 'image/jpeg',

    created_at TIMESTAMPTZ NOT NULL
        DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT scan_photo_size_check
        CHECK (
            octet_length(image_bytes)
            BETWEEN 1 AND 524288
        ),

    CONSTRAINT scan_photo_mime_check
        CHECK (mime_type = 'image/jpeg')
);

COMMIT;