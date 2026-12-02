"""Local authorization integration tests.

Run only against a disposable local draft_system database.
Never run against production or a database containing important records.
These tests create temporary accounts and modify test database records.
"""

import hashlib
import secrets
import uuid
from io import BytesIO

import os


PREFIX = "authtest_" + uuid.uuid4().hex[:10]

OLD_PASSWORD = "TemporaryTest123!"
NEW_PASSWORD = "UpdatedTest456!"
WRONG_PASSWORD = "IncorrectTest789!"

created_users = []
passed = 0
total = 0


# ===================================================
# TEST HELPERS
# ===================================================

def create_user(role, suffix):

    username = PREFIX + suffix

    with SessionLocal() as db:

        uid = db.execute(
            text("""
                INSERT INTO lutoreco.users (
                    username,
                    email,
                    password,
                    role,
                    is_banned
                )
                VALUES (
                    :username,
                    :email,
                    :password,
                    :role,
                    false
                )
                RETURNING user_id
            """),
            {
                "username": username,
                "email": username + "@example.invalid",
                "password": hash_password(OLD_PASSWORD),
                "role": role
            }
        ).scalar_one()

        db.commit()

    created_users.append(uid)

    return uid


def create_session(uid, admin=False):

    token = secrets.token_urlsafe(32)

    digest = hashlib.sha256(
        token.encode("utf-8")
    ).hexdigest()

    table = (
        "admin_session"
        if admin
        else "profile_session"
    )

    with SessionLocal() as db:

        db.execute(
            text(f"""
                INSERT INTO lutoreco.{table} (
                    token_digest,
                    user_id,
                    expires_at
                )
                VALUES (
                    :token,
                    :uid,
                    now() + interval '8 hours'
                )
            """),
            {
                "token": digest,
                "uid": uid
            }
        )

        db.commit()

    return token


def create_history(uid):

    buffer = BytesIO()

    with Image.new(
        "RGB",
        (32, 32),
        color="white"
    ) as image:

        image.save(buffer, format="JPEG")

    with SessionLocal() as db:

        history_id = db.execute(
            text("""
                INSERT INTO lutoreco.history (
                    user_id,
                    scan_image
                )
                VALUES (
                    :uid,
                    :path
                )
                RETURNING history_id
            """),
            {
                "uid": uid,
                "path": PREFIX + ".jpg"
            }
        ).scalar_one()

        db.execute(
            text("""
                INSERT INTO lutoreco.scan_photo (
                    history_id,
                    image_bytes,
                    mime_type
                )
                VALUES (
                    :hid,
                    :data,
                    'image/jpeg'
                )
            """),
            {
                "hid": history_id,
                "data": buffer.getvalue()
            }
        )

        db.commit()

    return history_id


def headers(token):

    return {
        "Authorization": f"Bearer {token}"
    }


def password_body(uid, current=OLD_PASSWORD):

    return {
        "user_id": uid,
        "current_password": current,
        "new_password": NEW_PASSWORD
    }


def check(name, response, expected):

    global passed, total

    total += 1

    success = response.status_code == expected

    if success:
        passed += 1

    print(
        f"{total}. {name}: "
        f"{'PASS' if success else 'FAIL'}"
    )

    print(
        f"   Expected: {expected} | "
        f"Actual: {response.status_code}"
    )

    assert success, name

    return response


def verify_saved_password(uid):

    global passed, total

    with SessionLocal() as db:

        stored = db.execute(
            text("""
                SELECT password
                FROM lutoreco.users
                WHERE user_id = :uid
            """),
            {"uid": uid}
        ).scalar_one()

    total += 1

    success = (
        verify_password(NEW_PASSWORD, stored)
        and not verify_password(OLD_PASSWORD, stored)
        and stored != NEW_PASSWORD
    )

    assert success, "Password verification failed."

    passed += 1

    print(
        f"{total}. New password stored securely: PASS"
    )


# ===================================================
# CLEANUP TEMPORARY TEST DATA
# ===================================================

def cleanup():

    with SessionLocal() as db:

        for uid in created_users:

            for table in (
                "recommendation",
                "detected_ingredient",
                "scan_photo"
            ):

                db.execute(
                    text(f"""
                        DELETE FROM lutoreco.{table}
                        WHERE history_id IN (
                            SELECT history_id
                            FROM lutoreco.history
                            WHERE user_id = :uid
                        )
                    """),
                    {"uid": uid}
                )

            for table in (
                "history",
                "profile_session",
                "admin_session",
                "admin_password_otp"
            ):

                db.execute(
                    text(f"""
                        DELETE FROM lutoreco.{table}
                        WHERE user_id = :uid
                    """),
                    {"uid": uid}
                )

            db.execute(
                text("""
                    DELETE FROM lutoreco.users
                    WHERE user_id = :uid
                      AND left(username, :prefix_length)
                          = :prefix
                """),
                {
                    "uid": uid,
                    "prefix": PREFIX,
                    "prefix_length": len(PREFIX)
                }
            )

        db.commit()

    print("\nTEMPORARY TEST DATA CLEANED UP")


# ===================================================
# EXECUTE TESTS
# ===================================================

def main():
    global TestClient, Image, text
    global app, engine, SessionLocal
    global hash_password, verify_password

    if os.environ.get("LUTORECO_RUN_LOCAL_AUTH_TESTS") != "1":
        raise SystemExit(
            "STOP: Explicit local test permission is required."
        )

    from app.database import engine, SessionLocal

    if engine.url.host not in {
        "localhost", "127.0.0.1", "::1"
    }:
        raise SystemExit("STOP: Tests must use a local database.")

    if engine.url.database != "draft_system":
        raise SystemExit("STOP: Expected draft_system database.")

    from fastapi.testclient import TestClient
    from PIL import Image
    from sqlalchemy import text
    from app.main import app
    from app.password_security import hash_password, verify_password

    try:

        print("\n===== AUTHENTICATED API SECURITY TESTS =====")

        print("Creating temporary test accounts...")

        user_a = create_user("user", "a")
        user_b = create_user("user", "b")
        admin = create_user("admin", "c")

        token_a = create_session(user_a)
        token_a_other = create_session(user_a)

        token_b = create_session(user_b)
        admin_token = create_session(admin, admin=True)

        history_a = create_history(user_a)
        history_b = create_history(user_b)

        print("Temporary test environment ready.\n")

        with TestClient(app) as client:

            # 1. Own photograph access

            check(
                "User can access own photograph",
                client.get(
                    f"/api/scan/photos/{history_a}",
                    headers=headers(token_a)
                ),
                200
            )

            # 2. Cross-account photograph access

            check(
                "Another user's photograph is protected",
                client.get(
                    f"/api/scan/photos/{history_b}",
                    headers=headers(token_a)
                ),
                404
            )

            # 3. Regular user cannot access admin

            check(
                "Regular user cannot access admin dashboard",
                client.get(
                    "/api/admin/overview",
                    headers=headers(token_a)
                ),
                401
            )

            # 4. Valid administrator access

            check(
                "Administrator dashboard authorization",
                client.get(
                    "/api/admin/overview",
                    headers=headers(admin_token)
                ),
                200
            )

            # 5. Admin token is not a profile token

            check(
                "Admin token cannot access regular profile",
                client.get(
                    f"/api/scan/photos/{history_a}",
                    headers=headers(admin_token)
                ),
                401
            )

            # 6. Cross-account password modification

            check(
                "Cross-account password change rejected",
                client.post(
                    "/api/auth/change-password",
                    headers=headers(token_a),
                    json=password_body(user_b)
                ),
                403
            )

            # 7. Cross-account recommendations

            check(
                "Cross-account recommendation storage rejected",
                client.post(
                    "/api/scan/recommendations",
                    headers=headers(token_a),
                    json={
                        "ingredients": ["chicken"],
                        "history_ids": [history_b]
                    }
                ),
                403
            )

            # 8–12. Incorrect password attempts

            for attempt in range(1, 6):

                expected = 429 if attempt == 5 else 401

                check(
                    f"Incorrect current password attempt {attempt}",
                    client.post(
                        "/api/auth/change-password",
                        headers=headers(token_a_other),
                        json=password_body(
                            user_a,
                            WRONG_PASSWORD
                        )
                    ),
                    expected
                )

            # 13. Correct password during lockout

            check(
                "Locked session rejects correct password",
                client.post(
                    "/api/auth/change-password",
                    headers=headers(token_a_other),
                    json=password_body(user_a)
                ),
                429
            )

            # 14. Shared username verification lockout

            check(
                "Username change shares password lockout",
                client.post(
                    "/api/profile/username",
                    headers=headers(token_a_other),
                    json={
                        "username": PREFIX + "d",
                        "current_password": OLD_PASSWORD
                    }
                ),
                429
            )

            # 15. Valid password change

            check(
                "Authenticated own password change",
                client.post(
                    "/api/auth/change-password",
                    headers=headers(token_a),
                    json=password_body(user_a)
                ),
                200
            )

            # 16. Database password verification

            verify_saved_password(user_a)

            # 17. Current session remains active

            check(
                "Current session remains active",
                client.get(
                    f"/api/scan/photos/{history_a}",
                    headers=headers(token_a)
                ),
                200
            )

            # 18. Other session revoked

            check(
                "Other session revoked after password change",
                client.get(
                    f"/api/scan/photos/{history_a}",
                    headers=headers(token_a_other)
                ),
                401
            )

            # 19. Administrator bans user

            check(
                "Administrator can ban regular user",
                client.patch(
                    f"/api/admin/users/{user_a}/ban",
                    headers=headers(admin_token),
                    json={"banned": True}
                ),
                200
            )

            # 20. Banned user access

            check(
                "Banned user's session rejected",
                client.get(
                    f"/api/scan/photos/{history_a}",
                    headers=headers(token_a)
                ),
                401
            )

            # 21. Administrator unbans user

            check(
                "Administrator can unban regular user",
                client.patch(
                    f"/api/admin/users/{user_a}/ban",
                    headers=headers(admin_token),
                    json={"banned": False}
                ),
                200
            )

            # 22. Revoked token cannot become active again

            check(
                "Old token remains revoked after unbanning",
                client.get(
                    f"/api/scan/photos/{history_a}",
                    headers=headers(token_a)
                ),
                401
            )

            # 23. New session works

            fresh_token = create_session(user_a)

            check(
                "New session works after unbanning",
                client.get(
                    f"/api/scan/photos/{history_a}",
                    headers=headers(fresh_token)
                ),
                200
            )

            # 24. Unrelated user remains unaffected

            check(
                "Other user's session remains unaffected",
                client.get(
                    f"/api/scan/photos/{history_b}",
                    headers=headers(token_b)
                ),
                200
            )

            # 25. Logout revokes the new session

            check(
                "Authenticated logout succeeds",
                client.post(
                    "/api/auth/logout",
                    headers=headers(fresh_token)
                ),
                200
            )

            # 26. Logged-out token is rejected

            check(
                "Logged-out token cannot access protected data",
                client.get(
                    f"/api/scan/photos/{history_a}",
                    headers=headers(fresh_token)
                ),
                401
            )

    finally:

        cleanup()


    print("\n===== FINAL RESULTS =====")
    print(f"Passed: {passed}/{total}")

    assert passed == total == 26

    print("ALL AUTHENTICATED API SECURITY TESTS PASSED")

if __name__ == "__main__":
    main()
