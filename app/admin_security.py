"""Admin authorization, account controls, OTP password changes, and dish images."""
import base64
import binascii
import hashlib
import hmac
import io
import re
import secrets
import smtplib
import ssl
import uuid
from datetime import datetime, timedelta, timezone
from email.message import EmailMessage

from fastapi import APIRouter, Depends, HTTPException, Response
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from PIL import Image, ImageOps, UnidentifiedImageError
from pydantic import BaseModel, Field
from sqlalchemy import text
from sqlalchemy.orm import Session

from . import models, registration_security as security
from .database import get_db

router = APIRouter()
bearer = HTTPBearer(auto_error=False)
PREFIX = '/api/dish-images/'
MAX_IMAGE = 5 * 1024 * 1024


def digest(token):
    return hashlib.sha256(token.encode()).hexdigest()


def issue_admin_token(db, user_id, idle_managed=False):
    token = secrets.token_urlsafe(32)
    db.execute(text('DELETE FROM lutoreco.admin_session WHERE expires_at <= clock_timestamp()'))
    db.execute(text('''INSERT INTO lutoreco.admin_session(token_digest,user_id,expires_at,idle_managed)
        VALUES (
                :token,
                :uid,
                clock_timestamp() + make_interval(secs => :seconds),
                :managed
            )'''),
        {
                'token': digest(token),
                'uid': user_id,
                'seconds': 3600 if idle_managed else 28800,
                'managed': idle_managed
            })
    db.commit()
    return token


def require_admin(credentials: HTTPAuthorizationCredentials | None = Depends(bearer),
                  db: Session = Depends(get_db)):
    if credentials is None or not re.fullmatch(r'[A-Za-z0-9_-]{43}', credentials.credentials):
        raise HTTPException(401, 'Please log in as an administrator.')
    row = db.execute(text('''SELECT u.user_id FROM lutoreco.admin_session s
        JOIN lutoreco.users u ON u.user_id=s.user_id
        WHERE s.token_digest=:token AND s.expires_at>clock_timestamp()
          AND u.role='admin' AND NOT u.is_banned'''),
        {'token': digest(credentials.credentials)}).scalar()
    if row is None:
        raise HTTPException(401, 'Admin session expired. Please log in again.')
    return row


def revoke_token(db, credentials):
    if credentials and len(credentials.credentials) <= 128:
        db.execute(text('DELETE FROM lutoreco.admin_session WHERE token_digest=:token'),
                   {'token': digest(credentials.credentials)})
        db.commit()


class BanRequest(BaseModel):
    banned: bool


def regular_target(db, user_id):
    row = db.execute(text('SELECT user_id,role FROM lutoreco.users WHERE user_id=:uid FOR UPDATE'),
                     {'uid': user_id}).mappings().first()
    if row is None:
        raise HTTPException(404, 'User not found.')
    if row['role'] != 'user':
        raise HTTPException(403, 'Administrator accounts are protected.')


@router.patch('/api/admin/users/{user_id}/ban', dependencies=[Depends(require_admin)])
def ban_user(user_id: int, body: BanRequest, db: Session = Depends(get_db)):
    regular_target(db, user_id)

    db.execute(
        text("""
            UPDATE lutoreco.users
            SET is_banned = :b
            WHERE user_id = :uid
        """),
        {
            "uid": user_id,
            "b": body.banned
        }
    )

    if body.banned:
        db.execute(
            text("""
                DELETE FROM lutoreco.profile_session
                WHERE user_id = :uid
            """),
            {"uid": user_id}
        )

    db.commit()

    return {"status": "success"}


@router.delete('/api/admin/users/{user_id}', dependencies=[Depends(require_admin)])
def delete_user(user_id: int, db: Session = Depends(get_db)):
    regular_target(db, user_id)
    # Preserve recipes and ingredients shared by other accounts.
    for table in ('recommendation', 'detected_ingredient'):
        db.execute(text(f'''DELETE FROM lutoreco.{table} WHERE history_id IN
            (SELECT history_id FROM lutoreco.history WHERE user_id=:uid)'''), {'uid': user_id})
    db.execute(text('DELETE FROM lutoreco.history WHERE user_id=:uid'), {'uid': user_id})
    db.execute(text('DELETE FROM lutoreco.pending_registration WHERE lower(email)=(SELECT lower(email) FROM lutoreco.users WHERE user_id=:uid)'), {'uid': user_id})
    db.execute(text('DELETE FROM lutoreco.users WHERE user_id=:uid'), {'uid': user_id})
    db.commit()
    return {'status': 'success'}


class AdminPasswordRequest(BaseModel):
    current_password: str = Field(max_length=1024)
    new_password: str = Field(max_length=64)


def send_password_mail(email, code):
    from .email_delivery import send_email

    send_email(
        recipient=email,
        subject="LutoReco administrator password verification",
        content=(
            f"Your administrator password change verification code is: {code}\n\n"
            "This code expires in 5 minutes. Do not share it.\n"
            "If you did not request a password change, ignore this email."
        )
    )


def locked_admin(db, uid):
    user = db.query(models.User).filter(models.User.user_id == uid).with_for_update().first()
    if not user or user.role != 'admin' or user.is_banned:
        raise HTTPException(403, 'Administrator access required.')
    return user


@router.post('/api/admin/password/request')
def request_password(body: AdminPasswordRequest, uid: int = Depends(require_admin), db: Session = Depends(get_db)):
    # Import at execution time to reuse the exact policy and hash implementation.
    from .main import _validate_new_password, _verify_password, _hash_password
    _validate_new_password(body.new_password)
    user = locked_admin(db, uid)
    if not _verify_password(body.current_password, user.password):
        raise HTTPException(401, 'Current password is incorrect.')
    if body.current_password == body.new_password:
        raise HTTPException(400, 'New password must be different from your current password.')
    now = datetime.now(timezone.utc)
    row = db.execute(text('SELECT * FROM lutoreco.admin_password_otp WHERE user_id=:uid FOR UPDATE'), {'uid':uid}).mappings().first()
    start, count = now, 0
    if row:
        if now < row['sent_at'] + timedelta(seconds=60):
            raise HTTPException(429, 'Wait 60 seconds before requesting another code.')
        if now < row['window_started'] + timedelta(hours=1):
            start, count = row['window_started'], row['send_count']
        if count >= 5:
            raise HTTPException(429, 'Too many codes requested. Try again later.')
    challenge = secrets.token_urlsafe(32)
    code = f'{secrets.randbelow(1000000):06d}'
    otp = security.otp_digest('admin-password:'+challenge, code)
    new_hash = _hash_password(body.new_password)
    send_password_mail(user.email, code)
    now = datetime.now(timezone.utc)
    db.execute(text('''INSERT INTO lutoreco.admin_password_otp
        (user_id,challenge_id,otp_digest,old_hash_digest,new_hash,expires_at,sent_at,failed_attempts,window_started,send_count,consumed)
        VALUES (:uid,:challenge,:otp,:old,:new,:expires,:now,0,:start,:count,false)
        ON CONFLICT(user_id) DO UPDATE SET challenge_id=EXCLUDED.challenge_id,otp_digest=EXCLUDED.otp_digest,
          old_hash_digest=EXCLUDED.old_hash_digest,new_hash=EXCLUDED.new_hash,expires_at=EXCLUDED.expires_at,
          sent_at=EXCLUDED.sent_at,failed_attempts=0,window_started=EXCLUDED.window_started,send_count=EXCLUDED.send_count,consumed=false'''),
        {'uid':uid,'challenge':challenge,'otp':otp,'old':digest(user.password),'new':new_hash,
         'expires':now+timedelta(minutes=5),'now':now,'start':start,'count':count+1})
    db.commit()
    return {'challenge_id':challenge,'expires_in':300}


@router.post('/api/admin/password/verify')
def verify_password(body: security.VerifyRequest, uid: int = Depends(require_admin), db: Session = Depends(get_db)):
    if not re.fullmatch(r'[A-Za-z0-9_-]{43}', body.challenge_id) or not re.fullmatch(r'[0-9]{6}',body.otp):
        raise HTTPException(400, 'Enter a valid six-digit code.')
    user = locked_admin(db, uid)
    row = db.execute(text('SELECT * FROM lutoreco.admin_password_otp WHERE user_id=:uid AND challenge_id=:challenge FOR UPDATE'),
                     {'uid':uid,'challenge':body.challenge_id}).mappings().first()
    if not row or row['consumed'] or row['expires_at'] <= datetime.now(timezone.utc) or row['old_hash_digest'] != digest(user.password):
        raise HTTPException(400, 'Code expired or invalid. Request another code.')
    if row['failed_attempts'] >= 5:
        raise HTTPException(429, 'Too many incorrect attempts. Request another code.')
    if not hmac.compare_digest(row['otp_digest'],security.otp_digest('admin-password:'+body.challenge_id,body.otp)):
        db.execute(text('UPDATE lutoreco.admin_password_otp SET failed_attempts=failed_attempts+1 WHERE user_id=:uid'),{'uid':uid})
        db.commit()
        raise HTTPException(400,'Incorrect verification code.')
    user.password = row['new_hash']
    db.execute(text("UPDATE lutoreco.admin_password_otp SET consumed=true,new_hash='',otp_digest='' WHERE user_id=:uid"),{'uid':uid})
    db.execute(text('DELETE FROM lutoreco.admin_session WHERE user_id=:uid'),{'uid':uid})
    db.commit()
    return {'status':'success'}


def save_image(db, encoded):
    if not encoded or len(encoded) > ((MAX_IMAGE + 2)//3)*4:
        raise HTTPException(400,'Choose a JPG, PNG or WEBP image up to 5 MB.')
    try:
        raw = base64.b64decode(encoded, validate=True)
        if len(raw)>MAX_IMAGE:
            raise ValueError('size')
        with Image.open(io.BytesIO(raw)) as src:
            if src.format not in ('JPEG','PNG','WEBP') or src.width*src.height > 16_000_000:
                raise ValueError('format or dimensions')
            image = ImageOps.exif_transpose(src).convert('RGB')
            image.thumbnail((1600,1600))
            buf = io.BytesIO()
            image.save(buf,format='JPEG',quality=86)
    except (ValueError, OSError, binascii.Error, UnidentifiedImageError, Image.DecompressionBombError):
        raise HTTPException(400,'Invalid image. Use JPG, PNG or WEBP, up to 5 MB and 16 megapixels.')
    ident = uuid.uuid4().hex
    db.execute(text('INSERT INTO lutoreco.dish_image(image_id,image_bytes) VALUES (:id,:bytes)'),{'id':ident,'bytes':buf.getvalue()})
    return PREFIX+ident


def remove_image(db, path):
    if path and path.startswith(PREFIX) and re.fullmatch(r'[a-f0-9]{32}', path[len(PREFIX):]):
        db.execute(text('DELETE FROM lutoreco.dish_image WHERE image_id=:id AND NOT EXISTS (SELECT 1 FROM lutoreco.filipino_dish WHERE image_url=:path)'),{'id':path[len(PREFIX):],'path':path})


@router.get('/api/dish-images/{image_id}')
def dish_image(image_id: str, db: Session=Depends(get_db)):
    if not re.fullmatch(r'[a-f0-9]{32}', image_id):
        raise HTTPException(404,'Image not found.')
    data = db.execute(text('SELECT image_bytes FROM lutoreco.dish_image WHERE image_id=:id'),{'id':image_id}).scalar()
    if data is None:
        raise HTTPException(404,'Image not found.')
    return Response(content=bytes(data),media_type='image/jpeg',headers={'Cache-Control':'public, max-age=86400','X-Content-Type-Options':'nosniff'})
