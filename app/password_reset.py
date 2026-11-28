"""Email OTP password recovery for regular LutoReco users."""

import hashlib
import hmac
import logging
import re
import secrets

from datetime import datetime, timedelta, timezone

from fastapi import APIRouter, Depends, HTTPException
from pydantic import BaseModel, Field
from sqlalchemy import func, text
from sqlalchemy.orm import Session

from . import models
from . import registration_security as security
from .database import get_db
from .email_delivery import send_email


router = APIRouter(
    prefix="/api/auth/password-reset",
    tags=["Password recovery"]
)

log = logging.getLogger(__name__)

OTP_LIFETIME = 300
RESEND_SECONDS = 60
MAX_ATTEMPTS = 5
MAX_SENDS = 5

GENERIC_MESSAGE = (
    "If an eligible account uses this email, "
    "a verification code will be sent."
)


class ResetRequest(BaseModel):
    email: str = Field(
        min_length=3,
        max_length=254
    )


class ResetConfirm(BaseModel):
    challenge_id: str = Field(
        min_length=1,
        max_length=64
    )

    otp: str = Field(
        min_length=1,
        max_length=6
    )

    new_password: str = Field(
        min_length=1,
        max_length=64
    )


def password_digest(password_hash):
    return hashlib.sha256(
        password_hash.encode("utf-8")
    ).hexdigest()


def email_key(email):
    return security.otp_digest(
        "password-reset-email",
        email
    )


def reset_digest(challenge, code):
    return security.otp_digest(
        "password-reset:" + challenge,
        code
    )


def invalid_code():
    return HTTPException(
        status_code=400,
        detail="Invalid or expired code. Request a new code."
    )


# ==================================================
# REQUEST PASSWORD RESET OTP
# ==================================================

@router.post("/request")
def request_reset(
    body: ResetRequest,
    db: Session = Depends(get_db),
):

    email = body.email.strip().lower()

    if not re.fullmatch(
        r"[^\s@]+@[^\s@]+\.[^\s@]+",
        email
    ):
        raise HTTPException(
            400,
            "Please enter a valid email address."
        )

    key = email_key(email)

    security.lock(
        db,
        "luto-reset:" + key
    )

    user = (
        db.query(models.User)
        .filter(
            func.lower(models.User.email) == email,
            models.User.role == "user",
            models.User.is_banned.is_(False)
        )
        .with_for_update()
        .first()
    )

    row = db.execute(
        text("""
            SELECT *
            FROM lutoreco.password_reset_otp
            WHERE email_key = :key
            FOR UPDATE
        """),
        {"key": key}
    ).mappings().first()

    now = datetime.now(timezone.utc)

    start = now
    count = 0

    if row:

        if now < row["sent_at"] + timedelta(
            seconds=RESEND_SECONDS
        ):
            raise HTTPException(
                429,
                "Please wait 60 seconds before requesting another code."
            )

        if now < row["window_started"] + timedelta(
            hours=1
        ):
            start = row["window_started"]
            count = row["send_count"]

        if count >= MAX_SENDS:
            raise HTTPException(
                429,
                "Too many codes requested. Try again later."
            )

    challenge = secrets.token_urlsafe(32)

    code = (
        f"{secrets.randbelow(1000000):06d}"
    )

    digest = reset_digest(challenge, code)

    # Unknown, banned and administrator accounts
    # receive the same public response.
    if user is not None:

        try:
            send_email(
                recipient=user.email,
                subject="LutoReco password recovery",
                content=(
                    f"Your password recovery code is: {code}\n\n"
                    "This code expires in 5 minutes.\n"
                    "Do not share it with anyone.\n\n"
                    "If you did not request a password reset, "
                    "ignore this email. Your password has not changed."
                )
            )

        except HTTPException:
            log.warning(
                "Password recovery email delivery failed."
            )

    now = datetime.now(timezone.utc)

    db.execute(
        text("""
            INSERT INTO lutoreco.password_reset_otp (
                email_key,
                user_id,
                challenge_id,
                otp_digest,
                old_hash_digest,
                expires_at,
                sent_at,
                failed_attempts,
                window_started,
                send_count,
                consumed
            )
            VALUES (
                :key,
                :uid,
                :challenge,
                :digest,
                :old_hash,
                :expires,
                :now,
                0,
                :start,
                :count,
                FALSE
            )
            ON CONFLICT (email_key)
            DO UPDATE SET
                user_id = EXCLUDED.user_id,
                challenge_id = EXCLUDED.challenge_id,
                otp_digest = EXCLUDED.otp_digest,
                old_hash_digest = EXCLUDED.old_hash_digest,
                expires_at = EXCLUDED.expires_at,
                sent_at = EXCLUDED.sent_at,
                failed_attempts = 0,
                window_started = EXCLUDED.window_started,
                send_count = EXCLUDED.send_count,
                consumed = FALSE
        """),
        {
            "key": key,
            "uid": user.user_id if user else None,
            "challenge": challenge,
            "digest": digest,
            "old_hash": (
                password_digest(user.password)
                if user else None
            ),
            "expires": now + timedelta(
                seconds=OTP_LIFETIME
            ),
            "now": now,
            "start": start,
            "count": count + 1
        }
    )

    db.commit()

    return {
        "status": "otp_required",
        "message": GENERIC_MESSAGE,
        "challenge_id": challenge,
        "expires_in": OTP_LIFETIME,
        "resend_after": RESEND_SECONDS
    }


# ==================================================
# VERIFY OTP AND RESET PASSWORD
# ==================================================

@router.post("/confirm")
def confirm_reset(
    body: ResetConfirm,
    db: Session = Depends(get_db),
):

    from .main import (
        _validate_new_password,
        _hash_password,
        _verify_password
    )

    if not re.fullmatch(
        r"[A-Za-z0-9_-]{43}",
        body.challenge_id
    ):
        raise invalid_code()

    if not re.fullmatch(
        r"[0-9]{6}",
        body.otp
    ):
        raise HTTPException(
            400,
            "Enter a six-digit verification code."
        )

    _validate_new_password(body.new_password)

    key = db.execute(
        text("""
            SELECT email_key
            FROM lutoreco.password_reset_otp
            WHERE challenge_id = :challenge
        """),
        {"challenge": body.challenge_id}
    ).scalar_one_or_none()

    if key is None:
        raise invalid_code()

    security.lock(
        db,
        "luto-reset:" + key
    )

    row = db.execute(
        text("""
            SELECT *
            FROM lutoreco.password_reset_otp
            WHERE email_key = :key
              AND challenge_id = :challenge
        """),
        {
            "key": key,
            "challenge": body.challenge_id
        }
    ).mappings().first()

    if row is None:
        raise invalid_code()

    user = None

    if row["user_id"] is not None:

        user = (
            db.query(models.User)
            .filter(
                models.User.user_id == row["user_id"]
            )
            .with_for_update()
            .first()
        )

    row = db.execute(
        text("""
            SELECT *
            FROM lutoreco.password_reset_otp
            WHERE email_key = :key
              AND challenge_id = :challenge
            FOR UPDATE
        """),
        {
            "key": key,
            "challenge": body.challenge_id
        }
    ).mappings().first()

    if (
        row is None
        or row["consumed"]
        or row["expires_at"] <= datetime.now(timezone.utc)
    ):
        raise invalid_code()

    if row["failed_attempts"] >= MAX_ATTEMPTS:

        raise HTTPException(
            429,
            "Too many incorrect attempts. Request a new code."
        )

    correct_code = hmac.compare_digest(
        row["otp_digest"],
        reset_digest(
            body.challenge_id,
            body.otp
        )
    )

    if not correct_code:

        db.execute(
            text("""
                UPDATE lutoreco.password_reset_otp
                SET failed_attempts = failed_attempts + 1
                WHERE email_key = :key
            """),
            {"key": key}
        )

        db.commit()

        raise invalid_code()

    if (
        user is None
        or user.role != "user"
        or user.is_banned
        or email_key(user.email.strip().lower()) != key
        or row["old_hash_digest"]
            != password_digest(user.password)
    ):
        raise invalid_code()

    if _verify_password(
        body.new_password,
        user.password
    ):
        raise HTTPException(
            400,
            "Choose a password different from your current password."
        )

    user.password = _hash_password(
        body.new_password
    )

    # Invalidate this OTP and any other pending
    # recovery requests belonging to the account.
    db.execute(
        text("""
            UPDATE lutoreco.password_reset_otp
            SET consumed = TRUE,
                otp_digest = '',
                old_hash_digest = NULL
            WHERE user_id = :uid
        """),
        {"uid": user.user_id}
    )

    # Invalidate all existing regular-user sessions.
    db.execute(
        text("""
            DELETE FROM lutoreco.profile_session
            WHERE user_id = :uid
        """),
        {"uid": user.user_id}
    )

    db.commit()

    return {
        "status": "success",
        "message": (
            "Password reset successfully. "
            "Please log in using your new password."
        )
    }