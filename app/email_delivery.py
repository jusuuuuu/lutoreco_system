import logging
import os
import smtplib
import ssl

from email.message import EmailMessage

import httpx
from fastapi import HTTPException


log = logging.getLogger(__name__)


def get_setting(name: str) -> str:
    value = os.getenv(name, "").strip()

    if not value:
        raise HTTPException(
            status_code=503,
            detail="Email service is not configured."
        )

    return value


def get_email_provider() -> str:
    provider = os.getenv(
        "EMAIL_PROVIDER", "gmail"
    ).strip().lower()

    if provider not in {"gmail", "brevo"}:
        raise HTTPException(
            status_code=503,
            detail="Email service is not configured."
        )

    return provider


def send_gmail(
    recipient: str,
    subject: str,
    content: str
) -> None:

    sender = get_setting("GMAIL_ADDRESS")

    password = get_setting(
        "GMAIL_APP_PASSWORD"
    ).replace(" ", "")

    try:
        message = EmailMessage()
        message["From"] = sender
        message["To"] = recipient
        message["Subject"] = subject
        message.set_content(content)

        with smtplib.SMTP_SSL(
            "smtp.gmail.com",
            465,
            timeout=15,
            context=ssl.create_default_context()
        ) as smtp:

            smtp.login(sender, password)
            smtp.send_message(message)

    except (
        OSError,
        smtplib.SMTPException,
        ValueError
    ):
        log.warning("Gmail email delivery failed")

        raise HTTPException(
            status_code=503,
            detail="Unable to send email. Please try again."
        ) from None


def send_brevo(
    recipient: str,
    subject: str,
    content: str
) -> None:

    api_key = get_setting("BREVO_API_KEY")
    sender = get_setting("BREVO_SENDER_EMAIL")

    payload = {
        "sender": {
            "name": "LutoReco",
            "email": sender
        },
        "to": [
            {"email": recipient}
        ],
        "subject": subject,
        "textContent": content
    }

    try:
        response = httpx.post(
            "https://api.brevo.com/v3/smtp/email",
            headers={
                "api-key": api_key,
                "accept": "application/json",
                "content-type": "application/json"
            },
            json=payload,
            timeout=15.0
        )

    except httpx.HTTPError:
        log.warning("Brevo email connection failed")

        raise HTTPException(
            status_code=503,
            detail="Unable to send email. Please try again."
        ) from None

    if response.status_code != 201:
        log.warning(
            "Brevo email delivery failed: HTTP %s",
            response.status_code
        )

        raise HTTPException(
            status_code=503,
            detail="Unable to send email. Please try again."
        )


def send_email(
    recipient: str,
    subject: str,
    content: str
) -> None:

    provider = get_email_provider()

    if provider == "brevo":
        send_brevo(recipient, subject, content)
    else:
        send_gmail(recipient, subject, content)