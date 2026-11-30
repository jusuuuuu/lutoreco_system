from unittest.mock import patch
from uuid import uuid4

from fastapi.testclient import TestClient
from sqlalchemy import text
from sqlalchemy.orm import Session

from app.database import engine, get_db


if engine.url.host not in {
    "localhost",
    "127.0.0.1",
    "::1"
}:
    raise SystemExit(
        "STOP: Tests require local PostgreSQL."
    )

from app.main import app
from app import models
from app.password_security import hash_password
from app.profile_security import digest
from app.admin_security import issue_admin_token


LOGIN = "/api/auth/login"
RESUME = "/api/auth/session/resume"
LOGOUT = "/api/auth/logout"

passed = 0


def check(condition, label):

    global passed

    if not condition:
        raise AssertionError(label)

    passed += 1

    print(f"PASS {passed}: {label}")


def headers(token):

    return {
        "Authorization": f"Bearer {token}"
    }


with engine.connect() as connection:

    transaction = connection.begin()

    try:

        with Session(
            bind=connection,
            join_transaction_mode="create_savepoint"
        ) as db:

            suffix = uuid4().hex[:10]

            email = f"session_{suffix}@example.com"
            password = "SessionTest!123"

            user = models.User(
                username=f"idle_{suffix}",
                email=email,
                password=hash_password(password),
                role="user",
                is_banned=False
            )

            db.add(user)
            db.flush()

            uid = user.user_id

            admin_uid = db.execute(
                text("""
                    SELECT user_id
                    FROM lutoreco.users
                    WHERE role = 'admin'
                      AND NOT is_banned
                    ORDER BY user_id
                    LIMIT 1
                """)
            ).scalar_one()

            db.commit()


            def test_database():
                yield db


            app.dependency_overrides[get_db] = test_database


            def session_info(token, role="user"):

                table = (
                    "admin_session"
                    if role == "admin"
                    else "profile_session"
                )

                return db.execute(
                    text(f"""
                        SELECT
                            idle_managed,
                            EXTRACT(
                                EPOCH FROM
                                expires_at - clock_timestamp()
                            ) AS seconds

                        FROM lutoreco.{table}

                        WHERE token_digest = :token
                    """),
                    {"token": digest(token)}
                ).mappings().one()


            def set_expiry(token, seconds, role="user"):

                table = (
                    "admin_session"
                    if role == "admin"
                    else "profile_session"
                )

                db.execute(
                    text(f"""
                        UPDATE lutoreco.{table}

                        SET expires_at =
                            clock_timestamp()
                            + make_interval(secs => :seconds)

                        WHERE token_digest = :token
                    """),
                    {
                        "token": digest(token),
                        "seconds": seconds
                    }
                )

                db.commit()


            try:

                with patch(
                    "app.main.security.verify_captcha",
                    return_value=None
                ):

                    with TestClient(app) as client:


                        def login(managed=None):

                            payload = {
                                "identifier": email,
                                "password": password,
                                "captcha_token": "local-test"
                            }

                            if managed is not None:
                                payload["idle_managed"] = managed

                            result = client.post(
                                LOGIN,
                                json=payload
                            )

                            assert result.status_code == 200, result.text

                            return result.json()["profile_token"]


                        def resume(token, role="user"):

                            return client.post(
                                RESUME,
                                json={"role": role},
                                headers=headers(token)
                            )


                        # 1. Authentication required.

                        check(
                            client.post(
                                RESUME,
                                json={"role": "user"}
                            ).status_code == 401,

                            "Unauthenticated restoration blocked"
                        )


                        # 2. Existing APK compatibility.

                        legacy = login()

                        info = session_info(legacy)

                        check(
                            not info["idle_managed"]
                            and 28700 <= info["seconds"] <= 28800,

                            "Legacy APK retains eight-hour session"
                        )


                        # 3. Legacy sessions cannot be renewed
                        # through the new endpoint.

                        check(
                            resume(legacy).status_code == 401,

                            "Legacy token cannot use managed renewal"
                        )


                        # 4. Updated application session.

                        token = login(True)

                        info = session_info(token)

                        check(
                            info["idle_managed"]
                            and 3500 <= info["seconds"] <= 3600,

                            "New user session expires after one hour"
                        )


                        # 5. Restore account information.

                        result = resume(token)

                        check(
                            result.status_code == 200
                            and result.json()["user"]["user_id"] == uid
                            and result.json()["expires_in"] == 3600,

                            "Valid session restores correct account"
                        )


                        # 6. Renew after recorded activity.

                        set_expiry(token, 120)

                        result = resume(token)

                        check(
                            result.status_code == 200
                            and session_info(token)["seconds"] >= 3500,

                            "User activity renews the session"
                        )


                        # 7. Prevent role confusion.

                        check(
                            resume(token, "admin").status_code == 401,

                            "Regular-user token cannot restore admin"
                        )


                        # 8. Reject expired session restoration.

                        set_expiry(token, -1)

                        check(
                            resume(token).status_code == 401,

                            "Expired user session cannot be renewed"
                        )


                        # 9. Existing protected API rejects expiry.

                        check(
                            client.get(
                                "/api/profile/favorites",
                                headers=headers(token)
                            ).status_code == 401,

                            "Expired token rejected by protected API"
                        )


                        # 10. Manual logout revokes the session.

                        token = login(True)

                        logout = client.post(
                            LOGOUT,
                            headers=headers(token)
                        )

                        check(
                            logout.status_code == 200
                            and resume(token).status_code == 401,

                            "Manual logout prevents restoration"
                        )


                        # 11. Banned user cannot restore.

                        token = login(True)

                        db.execute(
                            text("""
                                UPDATE lutoreco.users
                                SET is_banned = TRUE
                                WHERE user_id = :uid
                            """),
                            {"uid": uid}
                        )

                        db.commit()

                        check(
                            resume(token).status_code == 401,

                            "Banned account cannot restore session"
                        )


                        # 12. Managed administrator session.

                        admin_token = issue_admin_token(
                            db,
                            admin_uid,
                            idle_managed=True
                        )

                        info = session_info(
                            admin_token,
                            "admin"
                        )

                        check(
                            info["idle_managed"]
                            and 3500 <= info["seconds"] <= 3600,

                            "Administrator session expires after one hour"
                        )


                        # 13. Restore administrator identity.

                        result = resume(
                            admin_token,
                            "admin"
                        )

                        check(
                            result.status_code == 200
                            and result.json()["user"]["user_id"] == admin_uid
                            and result.json()["user"]["role"] == "admin",

                            "Administrator session restored correctly"
                        )


                        # 14. Renew administrator session.

                        set_expiry(
                            admin_token,
                            120,
                            "admin"
                        )

                        check(
                            resume(
                                admin_token,
                                "admin"
                            ).status_code == 200
                            and session_info(
                                admin_token,
                                "admin"
                            )["seconds"] >= 3500,

                            "Administrator activity renews session"
                        )


                        # 15. Reject expired administrator.

                        set_expiry(
                            admin_token,
                            -1,
                            "admin"
                        )

                        check(
                            resume(
                                admin_token,
                                "admin"
                            ).status_code == 401
                            and client.get(
                                "/api/admin/overview",
                                headers=headers(admin_token)
                            ).status_code == 401,

                            "Expired administrator session rejected"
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

        print("\nTemporary test changes rolled back.")


print(f"\nRESULT: {passed}/15 TESTS PASSED")