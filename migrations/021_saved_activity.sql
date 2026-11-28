BEGIN;

SET LOCAL lock_timeout = '5s';

-- Verify that the existing scan timestamp column is available.
SELECT created_at
FROM lutoreco.scan_photo
LIMIT 0;

-- Store liked recipes per account.
CREATE TABLE IF NOT EXISTS lutoreco.favorite_dish (
    user_id INTEGER NOT NULL,
    dish_id INTEGER NOT NULL,

    saved_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    PRIMARY KEY (user_id, dish_id),

    CONSTRAINT favorite_dish_user_fk
        FOREIGN KEY (user_id)
        REFERENCES lutoreco.users(user_id)
        ON DELETE CASCADE,

    CONSTRAINT favorite_dish_recipe_fk
        FOREIGN KEY (dish_id)
        REFERENCES lutoreco.filipino_dish(dish_id)
        ON DELETE CASCADE
);

-- Allow users to remove scans from their personal history
-- without deleting the underlying scan data.
ALTER TABLE lutoreco.history
ADD COLUMN IF NOT EXISTS hidden_from_user
BOOLEAN NOT NULL DEFAULT FALSE;

COMMIT;