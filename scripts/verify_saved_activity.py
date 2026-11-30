from uuid import uuid4

from fastapi.testclient import TestClient
from sqlalchemy import text
from sqlalchemy.orm import Session

from app.database import engine, get_db
from app.main import app
from app.profile_security import issue_session


# Never execute these tests against Neon.
if engine.url.host not in {
    "localhost",
    "127.0.0.1",
    "::1",
}:
    raise SystemExit(
        "STOP: Tests require a local PostgreSQL database."
    )


passed = 0


def check(condition, label):

    global passed

    if not condition:
        raise AssertionError(label)

    passed += 1

    print(f"PASS {passed}: {label}")


def dish_ids(response):

    assert response.status_code == 200, response.text

    return [
        item["dish"]["id"]
        for item in response.json()
    ]


def history_ids(response):

    assert response.status_code == 200, response.text

    return [
        item["history_id"]
        for item in response.json()
    ]


print("Database:", engine.url.database)
print("Host:", engine.url.host)
print("\n===== SAVED ACTIVITY TESTS =====\n")


with engine.connect() as connection:

    transaction = connection.begin()

    try:

        with Session(
            bind=connection,
            join_transaction_mode="create_savepoint"
        ) as db:

            users = db.execute(
                text("""
                    SELECT user_id
                    FROM lutoreco.users

                    WHERE role = 'user'
                      AND NOT is_banned

                    ORDER BY user_id
                    LIMIT 2
                """)
            ).scalars().all()

            if len(users) < 2:
                raise RuntimeError(
                    "Two active local user accounts are required."
                )

            user_a, user_b = users

            dish_id = db.execute(
                text("""
                    SELECT dish_id
                    FROM lutoreco.filipino_dish
                    ORDER BY dish_id
                    LIMIT 1
                """)
            ).scalar_one()

            # All test modifications are inside
            # an outer transaction that is rolled back.
            db.execute(
                text("""
                    DELETE FROM lutoreco.favorite_dish

                    WHERE dish_id = :did
                      AND user_id IN (:a, :b)
                """),
                {
                    "did": dish_id,
                    "a": user_a,
                    "b": user_b
                }
            )

            history_id = db.execute(
                text("""
                    INSERT INTO lutoreco.history (
                        user_id,
                        scan_image
                    )
                    VALUES (:uid, :image)
                    RETURNING history_id
                """),
                {
                    "uid": user_a,
                    "image": f"test_{uuid4().hex}.jpg"
                }
            ).scalar_one()

            db.commit()

            token_a, _ = issue_session(db, user_a)
            token_b, _ = issue_session(db, user_b)

            headers_a = {
                "Authorization": f"Bearer {token_a}"
            }

            headers_b = {
                "Authorization": f"Bearer {token_b}"
            }

            def test_database():
                yield db

            app.dependency_overrides[get_db] = test_database

            try:

                with TestClient(app) as client:

                    favorites = "/api/profile/favorites"
                    favorite = f"{favorites}/{dish_id}"

                    history = "/api/profile/history"
                    scan = f"{history}/{history_id}"

                    check(
                        client.get(favorites).status_code == 401,
                        "Unauthenticated favorites blocked"
                    )

                    check(
                        client.get(history).status_code == 401,
                        "Unauthenticated history blocked"
                    )

                    check(
                        dish_id in dish_ids(
                            client.put(
                                favorite,
                                headers=headers_a
                            )
                        ),
                        "Favorite saved successfully"
                    )

                    check(
                        dish_ids(
                            client.put(
                                favorite,
                                headers=headers_a
                            )
                        ).count(dish_id) == 1,
                        "Duplicate favorites prevented"
                    )

                    check(
                        dish_id in dish_ids(
                            client.get(
                                favorites,
                                headers=headers_a
                            )
                        ),
                        "Saved favorite retrieved"
                    )

                    check(
                        dish_id not in dish_ids(
                            client.get(
                                favorites,
                                headers=headers_b
                            )
                        ),
                        "Favorites isolated by account"
                    )

                    check(
                        dish_id not in dish_ids(
                            client.delete(
                                favorite,
                                headers=headers_a
                            )
                        ),
                        "Favorite removed successfully"
                    )

                    check(
                        history_id in history_ids(
                            client.get(
                                history,
                                headers=headers_a
                            )
                        ),
                        "Existing history retrieved"
                    )

                    check(
                        history_id not in history_ids(
                            client.get(
                                history,
                                headers=headers_b
                            )
                        ),
                        "History isolated by account"
                    )

                    check(
                        client.delete(
                            scan,
                            headers=headers_b
                        ).status_code == 404,
                        "Another user's history cannot be removed"
                    )

                    check(
                        history_id not in history_ids(
                            client.delete(
                                scan,
                                headers=headers_a
                            )
                        ),
                        "Own history can be hidden"
                    )

                    retained = db.execute(
                        text("""
                            SELECT hidden_from_user
                            FROM lutoreco.history
                            WHERE history_id = :hid
                        """),
                        {"hid": history_id}
                    ).scalar_one()

                    check(
                        retained is True,
                        "Original scan record retained"
                    )

            finally:

                app.dependency_overrides.pop(
                    get_db,
                    None
                )

    finally:

        if transaction.is_active:
            transaction.rollback()
        else:
            raise RuntimeError(
                "Unexpected outer transaction state."
            )

        print("\nTest transaction rolled back.")


print(f"\nRESULT: {passed}/12 TESTS PASSED")