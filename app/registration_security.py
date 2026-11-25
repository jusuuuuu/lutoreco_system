import hashlib
import hmac
import logging
import os
import re
import secrets
import smtplib
import ssl
from datetime import datetime, timedelta, timezone
from email.message import EmailMessage

import httpx
from fastapi import HTTPException
from pydantic import BaseModel
from sqlalchemy import func, or_, text
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from . import models

log = logging.getLogger(__name__)


class VerifyRequest(BaseModel):
    challenge_id: str
    otp: str


def setting(name):
    value = os.getenv(name, '').strip()
    if not value:
        raise HTTPException(503, 'Security service is not configured.')
    return value


def captcha_config():
    return {'site_key': setting('RECAPTCHA_SITE_KEY')}


def verify_captcha(token):
    if not token or len(token) > 4096:
        raise HTTPException(400, 'Please complete the CAPTCHA.')
    secret = setting('RECAPTCHA_SECRET_KEY')
    hosts = {h.strip().lower() for h in setting('RECAPTCHA_HOSTNAMES').split(',') if h.strip()}
    try:
        response = httpx.post(
            'https://www.google.com/recaptcha/api/siteverify',
            data={'secret': secret, 'response': token}, timeout=8.0,
        )
        response.raise_for_status()
        result = response.json()
    except (httpx.HTTPError, ValueError):
        raise HTTPException(503, 'CAPTCHA service unavailable. Try again.')
    if (not isinstance(result, dict) or result.get('success') is not True or result.get('error-codes')
            or str(result.get('hostname', '')).lower() not in hosts):
        raise HTTPException(400, 'CAPTCHA failed or expired. Please try again.')


def otp_digest(challenge, code):
    key = setting('OTP_SECRET').encode()
    if len(key) < 32:
        raise HTTPException(503, 'OTP service is not configured.')
    return hmac.new(key, f'{challenge}:{code}'.encode(), hashlib.sha256).hexdigest()


def send_mail(email, code):
    sender = setting('GMAIL_ADDRESS')
    password = setting('GMAIL_APP_PASSWORD').replace(' ', '')
    message = EmailMessage()
    message['From'] = sender
    message['To'] = email
    message['Subject'] = 'LutoReco email verification'
    message.set_content(
        f'Your LutoReco verification code is: {code}\n\n'
        'It expires in 5 minutes. Do not share this code.\n'
        'If you did not request an account, ignore this email.'
    )
    try:
        with smtplib.SMTP_SSL('smtp.gmail.com', 465, timeout=15,
                              context=ssl.create_default_context()) as smtp:
            smtp.login(sender, password)
            smtp.send_message(message)
    except (OSError, smtplib.SMTPException):
        log.warning('Registration OTP email delivery failed')
        raise HTTPException(503, 'Unable to send email. Please try again later.')


def lock(db, key):
    db.execute(text('SELECT pg_advisory_xact_lock(hashtextextended(:key, 0))'), {'key': key})


def account_exists(db, email, username):
    return db.query(models.User).filter(or_(
        func.lower(models.User.email) == email,
        func.lower(models.User.username) == username.lower(),
    )).first() is not None


def send_registration_code(db: Session, username, email, password_hash):
    if len(email) > 254 or '\r' in email or '\n' in email:
        raise HTTPException(400, 'Please enter a valid email address.')
    lock(db, 'luto-otp-email:' + email)
    if account_exists(db, email, username):
        raise HTTPException(409, 'An account already uses this email or username.')
    row = db.execute(text('''SELECT * FROM lutoreco.pending_registration
        WHERE email = :email FOR UPDATE'''), {'email': email}).mappings().first()
    now = datetime.now(timezone.utc)
    start, count = now, 0
    if row:
        if now < row['sent_at'] + timedelta(seconds=60):
            raise HTTPException(429, 'Please wait 60 seconds before requesting another code.')
        if now < row['window_started'] + timedelta(hours=1):
            start, count = row['window_started'], row['send_count']
        if count >= 5:
            raise HTTPException(429, 'Too many codes requested. Try again later.')
    challenge = secrets.token_urlsafe(32)
    code = f'{secrets.randbelow(1000000):06d}'
    digest = otp_digest(challenge, code)
    send_mail(email, code)
    now = datetime.now(timezone.utc)
    db.execute(text('''INSERT INTO lutoreco.pending_registration
        (email, username, password_hash, challenge_id, otp_digest,
         expires_at, sent_at, failed_attempts, window_started, send_count)
        VALUES (:email, :username, :password_hash, :challenge, :digest,
         :expires, :now, 0, :start, :count)
        ON CONFLICT (email) DO UPDATE SET
         username=EXCLUDED.username, password_hash=EXCLUDED.password_hash,
         challenge_id=EXCLUDED.challenge_id, otp_digest=EXCLUDED.otp_digest,
         expires_at=EXCLUDED.expires_at, sent_at=EXCLUDED.sent_at,
         failed_attempts=0, window_started=EXCLUDED.window_started,
         send_count=EXCLUDED.send_count'''), {
        'email': email, 'username': username, 'password_hash': password_hash,
        'challenge': challenge, 'digest': digest, 'expires': now + timedelta(minutes=5),
        'now': now, 'start': start, 'count': count+1,
    })
    db.commit()
    return {'status': 'otp_required', 'challenge_id': challenge, 'expires_in': 300}


def verify_registration_code(db: Session, body: VerifyRequest):
    if not re.fullmatch(r'[A-Za-z0-9_-]{43}', body.challenge_id):
        raise HTTPException(400, 'Invalid registration request.')
    if not re.fullmatch(r'[0-9]{6}', body.otp):
        raise HTTPException(400, 'Enter a six-digit code.')
    row = db.execute(text('''SELECT * FROM lutoreco.pending_registration
        WHERE challenge_id=:challenge FOR UPDATE'''),
        {'challenge': body.challenge_id}).mappings().first()
    if not row or row['expires_at'] <= datetime.now(timezone.utc):
        raise HTTPException(400, 'Code expired or invalid. Request a new code.')
    if row['failed_attempts'] >= 5:
        raise HTTPException(429, 'Too many incorrect attempts. Request a new code.')
    if not hmac.compare_digest(row['otp_digest'], otp_digest(body.challenge_id, body.otp)):
        db.execute(text('''UPDATE lutoreco.pending_registration
            SET failed_attempts=failed_attempts+1 WHERE challenge_id=:challenge'''),
            {'challenge': body.challenge_id})
        db.commit()
        raise HTTPException(400, 'Incorrect verification code.')
    lock(db, 'luto-otp-username:' + row['username'].lower())
    if account_exists(db, row['email'], row['username']):
        raise HTTPException(409, 'An account already uses this email or username.')
    db.add(models.User(username=row['username'], email=row['email'],
                       password=row['password_hash'], role='user'))
    db.execute(text('DELETE FROM lutoreco.pending_registration WHERE challenge_id=:challenge'),
               {'challenge': body.challenge_id})
    try:
        db.commit()
    except IntegrityError:
        db.rollback()
        raise HTTPException(409, 'An account already uses this email or username.')
    return {'status': 'success', 'message': 'Account created successfully.'}
