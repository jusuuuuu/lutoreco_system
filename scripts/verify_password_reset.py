from unittest.mock import patch
from uuid import uuid4
import re

from fastapi.testclient import TestClient
from sqlalchemy import text
from sqlalchemy.orm import Session

from app.database import engine, get_db


if engine.url.host not in {
    "localhost",
    "127.0.0.1",
    "::1",
}:
    raise SystemExit(
        "STOP: Tests require local PostgreSQL."
    )

from app.main import app
from app import models
from app.password_reset import email_key
from app.password_security import (
    hash_password,
    verify_password
)
from app.profile_security import issue_session


passed = 0
emails = []

REQUEST = "/api/auth/password-reset/request"
CONFIRM = "/api/auth/password-reset/confirm"


def check(condition, label):

    global passed

    if not condition:
        raise AssertionError(label)

    passed += 1

    print(f"PASS {passed}: {label}")


def fake_email(recipient, subject, content):

    code = re.search(
        r"\b[0-9]{6}\b",
        content
    ).group()

    emails.append({
        "recipient": recipient,
        "code": code
    })


with engine.connect() as connection:

    transaction = connection.begin()

    try:

        with Session(
            bind=connection,
            join_transaction_mode="create_savepoint"
        ) as db:

            suffix = uuid4().hex[:10]

            email = f"reset_test_{suffix}@example.com"
            old_password = "OriginalPass!123"
            new_password = "UpdatedPass!456"

            user = models.User(
                username=f"reset_{suffix}",
                email=email,
                password=hash_password(old_password),
                role="user",
                is_banned=False
            )

            db.add(user)
            db.flush()

            uid = user.user_id

            db.commit()

            token, _ = issue_session(db, uid)

            headers = {
                "Authorization": f"Bearer {token}"
            }

            def test_database():
                yield db

            app.dependency_overrides[get_db] = test_database

            def request_code(client):

                response = client.post(
                    REQUEST,
                    json={"email": email}
                )

                assert response.status_code == 200, response.text

                return (
                    response.json()["challenge_id"],
                    emails[-1]["code"]
                )

            def confirm(client, challenge, otp, password=new_password):

                return client.post(
                    CONFIRM,
                    json={
                        "challenge_id": challenge,
                        "otp": otp,
                        "new_password": password
                    }
                )

            def make_resend_available():

                db.execute(
                    text("""
                        UPDATE lutoreco.password_reset_otp
                        SET sent_at = now() - interval '61 seconds'
                        WHERE email_key = :key
                    """),
                    {"key": email_key(email)}
                )

                db.commit()

            try:

                with patch(
                    "app.password_reset.send_email",
                    side_effect=fake_email
                ):

                    with TestClient(app) as client:

                        invalid = client.post(
                            REQUEST,
                            json={"email": "invalid"}
                        )

                        check(
                            invalid.status_code == 400,
                            "Invalid email rejected"
                        )

                        challenge, code = request_code(client)

                        check(
                            emails[-1]["recipient"] == email,
                            "OTP generated for registered account"
                        )

                        stored = db.execute(
                            text("""
                                SELECT otp_digest
                                FROM lutoreco.password_reset_otp
                                WHERE email_key = :key
                            """),
                            {"key": email_key(email)}
                        ).scalar_one()

                        check(
                            stored != code and len(stored) == 64,
                            "OTP stored as HMAC digest"
                        )

                        previous_count = len(emails)

                        unknown = client.post(
                            REQUEST,
                            json={
                                "email": f"unknown_{suffix}@example.com"
                            }
                        )

                        check(
                            unknown.status_code == 200
                            and unknown.json()["status"] == "otp_required"
                            and len(emails) == previous_count,
                            "Unknown email receives generic response"
                        )

                        check(
                            client.post(
                                REQUEST,
                                json={"email": email}
                            ).status_code == 429,
                            "60-second resend cooldown enforced"
                        )

                        wrong = (
                            "000000"
                            if code != "000000"
                            else "111111"
                        )

                        check(
                            confirm(
                                client, challenge, wrong
                            ).status_code == 400,
                            "Incorrect OTP rejected"
                        )

                        check(
                            confirm(
                                client, challenge, code, "weak"
                            ).status_code == 400,
                            "Weak password rejected"
                        )

                        for _ in range(4):

                            assert confirm(
                                client, challenge, wrong
                            ).status_code == 400

                        check(
                            confirm(
                                client, challenge, code
                            ).status_code == 429,
                            "Five incorrect attempts exhaust challenge"
                        )

                        make_resend_available()

                        new_challenge, new_code = request_code(client)

                        check(
                            new_challenge != challenge
                            and confirm(
                                client, challenge, code
                            ).status_code == 400,
                            "Resend invalidates previous challenge"
                        )

                        db.execute(
                            text("""
                                UPDATE lutoreco.password_reset_otp
                                SET expires_at =
                                    now() - interval '1 second'
                                WHERE email_key = :key
                            """),
                            {"key": email_key(email)}
                        )

                        db.commit()

                        check(
                            confirm(
                                client,
                                new_challenge,
                                new_code
                            ).status_code == 400,
                            "Expired OTP rejected"
                        )

                        make_resend_available()

                        final_challenge, final_code = request_code(client)

                        result = confirm(
                            client,
                            final_challenge,
                            final_code
                        )

                        check(
                            result.status_code == 200,
                            "Valid OTP resets password"
                        )

                        db.expire_all()

                        stored_password = db.get(
                            models.User,
                            uid
                        ).password

                        check(
                            verify_password(
                                new_password,
                                stored_password
                            )
                            and not verify_password(
                                old_password,
                                stored_password
                            ),
                            "New password replaces old password"
                        )

                        check(
                            client.get(
                                "/api/profile/favorites",
                                headers=headers
                            ).status_code == 401,
                            "Previous authenticated session revoked"
                        )

                        check(
                            confirm(
                                client,
                                final_challenge,
                                final_code
                            ).status_code == 400,
                            "Consumed OTP cannot be reused"
                        )

                        # Simulate the hourly request limit.
                        make_resend_available()

                        db.execute(
                            text("""
                                UPDATE lutoreco.password_reset_otp
                                SET send_count = 5
                                WHERE email_key = :key
                            """),
                            {"key": email_key(email)}
                        )

                        db.commit()

                        check(
                            client.post(
                                REQUEST,
                                json={"email": email}
                            ).status_code == 429,
                            "Hourly request limit enforced"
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
                "Unexpected transaction state."
            )

        print("Temporary test records rolled back.")

print(f"\nRESULT: {passed}/15 TESTS PASSED")