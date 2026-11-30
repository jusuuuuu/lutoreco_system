"""Authenticated regular-user profile and meal preferences."""
import hashlib
import json
import re
import secrets

from fastapi import APIRouter, Depends, HTTPException
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from pydantic import BaseModel, Field
from sqlalchemy import text
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from .database import get_db

router = APIRouter(prefix='/api/profile')
bearer = HTTPBearer(auto_error=False)
MEALS = ('Breakfast', 'Lunch', 'Dinner')


def digest(token):
    return hashlib.sha256(token.encode('utf-8')).hexdigest()


def account_data(db, uid):
    row = db.execute(text('''SELECT user_id, username, email, role, preferred_meals
        FROM lutoreco.users WHERE user_id=:uid'''), {'uid': uid}).mappings().one()
    return {'user': {k: row[k] for k in ('user_id','username','email','role')},
            'preferred_meals': row['preferred_meals'] or []}


def issue_session(db, uid, idle_managed=False):
    token = secrets.token_urlsafe(32)
    data = account_data(db, uid)
    db.execute(text('DELETE FROM lutoreco.profile_session WHERE expires_at <= clock_timestamp()'))
    db.execute(text('''INSERT INTO lutoreco.profile_session(token_digest,user_id,expires_at,idle_managed)
        VALUES (
                :token,
                :uid,
                clock_timestamp() + make_interval(secs => :seconds),
                :managed
            )'''),
        {
                'token': digest(token),
                'uid': uid,
                'seconds': 3600 if idle_managed else 28800,
                'managed': idle_managed
            })
    db.commit()
    return token, data['preferred_meals']


def revoke_session(db, credentials):
    if credentials and re.fullmatch(r'[A-Za-z0-9_-]{43}', credentials.credentials):
        db.execute(text('DELETE FROM lutoreco.profile_session WHERE token_digest=:token'),
                   {'token': digest(credentials.credentials)})
        db.commit()


def require_profile(credentials: HTTPAuthorizationCredentials | None = Depends(bearer),
                    db: Session = Depends(get_db)):
    if not credentials or not re.fullmatch(r'[A-Za-z0-9_-]{43}', credentials.credentials):
        raise HTTPException(401, 'Please log in again.')
    token = digest(credentials.credentials)
    row = db.execute(text('''SELECT u.user_id, u.password, s.failed_attempts,
          COALESCE(s.locked_until > now(),false) AS locked,
          COALESCE(s.locked_until <= now(),false) AS lock_expired
        FROM lutoreco.profile_session s JOIN lutoreco.users u ON u.user_id=s.user_id
        WHERE s.token_digest=:token AND s.expires_at>clock_timestamp()
          AND u.role='user' AND NOT u.is_banned
        FOR UPDATE OF u,s'''), {'token': token}).mappings().first()
    if not row:
        raise HTTPException(401, 'Profile session expired or account unavailable. Please log in again.')
    return dict(row), token


class UsernameRequest(BaseModel):
    username: str = Field(max_length=100)
    current_password: str = Field(min_length=1, max_length=1024)


class PreferencesRequest(BaseModel):
    meal_times: list[str] = Field(max_length=3)


@router.post('/username')
def update_username(body: UsernameRequest, identity=Depends(require_profile), db: Session=Depends(get_db)):
    from .main import _verify_password
    row, token = identity
    uid = row['user_id']
    username = body.username.strip()
    if not 6 <= len(username) <= 20 or '@' in username or any(ord(c) < 32 for c in username):
        raise HTTPException(400, 'Username must be 6–20 characters, without @ or control characters.')
    if row['locked']:
        raise HTTPException(429, 'Too many incorrect passwords. Try again in 15 minutes.')
    if not _verify_password(body.current_password, row['password']):
        count = 1 if row['lock_expired'] else row['failed_attempts'] + 1
        db.execute(text('''UPDATE lutoreco.profile_session SET failed_attempts=:count,
            locked_until=CASE WHEN :count >= 5 THEN now()+interval '15 minutes' ELSE NULL END
            WHERE token_digest=:token'''), {'count': count, 'token': token})
        db.commit()
        raise HTTPException(429 if count >= 5 else 400,
            'Too many incorrect passwords. Try again in 15 minutes.' if count >= 5 else 'Current password is incorrect.')
    db.execute(text('''UPDATE lutoreco.profile_session SET failed_attempts=0,locked_until=NULL
        WHERE token_digest=:token'''), {'token': token})
    duplicate = db.execute(text('''SELECT 1 FROM lutoreco.users WHERE user_id<>:uid
        AND (lower(username)=lower(:name) OR lower(email)=lower(:name)) LIMIT 1'''),
        {'uid': uid, 'name': username}).scalar()
    if duplicate:
        db.commit()
        raise HTTPException(409, 'This username is already taken.')
    try:
        db.execute(text('UPDATE lutoreco.users SET username=:name WHERE user_id=:uid'),
                   {'uid': uid, 'name': username})
        data = account_data(db, uid)
        db.commit()
    except IntegrityError:
        db.rollback()
        raise HTTPException(409, 'This username is already taken.')
    return data


@router.post('/preferences')
def update_preferences(body: PreferencesRequest, identity=Depends(require_profile), db: Session=Depends(get_db)):
    row, _ = identity
    if any(item not in MEALS for item in body.meal_times):
        raise HTTPException(400, 'Choose Breakfast, Lunch or Dinner.')
    selected = [item for item in MEALS if item in body.meal_times]
    db.execute(text('UPDATE lutoreco.users SET preferred_meals=CAST(:meals AS jsonb) WHERE user_id=:uid'),
               {'meals': json.dumps(selected), 'uid': row['user_id']})
    data = account_data(db, row['user_id'])
    db.commit()
    return data
