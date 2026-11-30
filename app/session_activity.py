"""Persistent sessions with server-enforced inactivity expiration."""

import re
from typing import Literal

from fastapi import (
    APIRouter,
    Depends,
    HTTPException,
    Response,
)
from fastapi.security import (
    HTTPAuthorizationCredentials,
    HTTPBearer,
)
from pydantic import BaseModel
from sqlalchemy import text
from sqlalchemy.orm import Session

from .database import get_db
from .profile_security import digest, account_data


router = APIRouter(
    prefix="/api/auth/session",
    tags=["Persistent sessions"]
)

bearer = HTTPBearer(auto_error=False)

IDLE_TIMEOUT_SECONDS = 3600


class SessionRequest(BaseModel):

    role: Literal["user", "admin"]


@router.post("/resume")
def resume_session(
    body: SessionRequest,
    response: Response,
    credentials: HTTPAuthorizationCredentials | None = Depends(
        bearer
    ),
    db: Session = Depends(get_db),
):

    response.headers["Cache-Control"] = "no-store"

    if (
        credentials is None
        or not re.fullmatch(
            r"[A-Za-z0-9_-]{43}",
            credentials.credentials
        )
    ):
        raise HTTPException(
            status_code=401,
            detail="Please log in again."
        )

    token = digest(credentials.credentials)

    # Select only from fixed, trusted table names.
    table = (
        "admin_session"
        if body.role == "admin"
        else "profile_session"
    )

    # An expired or revoked session cannot be renewed.
    # The account must still exist, have the correct
    # role, and not be banned.

    uid = db.execute(
        text(f"""
            UPDATE lutoreco.{table} s

            SET expires_at =
                clock_timestamp() + interval '1 hour'

            FROM lutoreco.users u

            WHERE s.token_digest = :token
              AND s.user_id = u.user_id
              AND s.idle_managed = TRUE
              AND s.expires_at > clock_timestamp()
              AND u.role = :role
              AND NOT u.is_banned

            RETURNING s.user_id
        """),
        {
            "token": token,
            "role": body.role
        }
    ).scalar_one_or_none()

    if uid is None:
        db.rollback()

        raise HTTPException(
            status_code=401,
            detail=(
                "Your session has expired or "
                "is no longer available. "
                "Please log in again."
            )
        )

    data = account_data(db, uid)

    if body.role == "admin":
        data["preferred_meals"] = []

    db.commit()

    return {
        "status": "success",
        "expires_in": IDLE_TIMEOUT_SECONDS,
        **data
    }