import os
import time

from collections import defaultdict, deque

from fastapi import HTTPException
from fastapi.middleware.cors import CORSMiddleware
from starlette.responses import JSONResponse


MIB = 1024 * 1024


def is_production():
    return os.getenv(
        "APP_ENV", "development"
    ).strip().lower() == "production"


class ProductionGuard:

    def __init__(self, app):
        self.app = app
        self.requests = defaultdict(deque)

    def allow_request(self, path, method):

        now = time.monotonic()

        rules = [
            ("general", 300, 60)
        ]

        if path == "/api/auth/login":
            rules.append(("login", 60, 60))

        if path in {
            "/api/auth/register",
            "/api/admin/password/request",
            "/api/auth/password-reset/request"
        }:
            rules.extend([
                ("email_minute", 30, 60),
                ("email_daily", 200, 86400)
            ])

        if path in {
            "/api/auth/register/verify",
            "/api/auth/password-reset/confirm"
        }:
            rules.append(("otp_verify", 120, 60))

        if path == "/api/scan" and method == "POST":
            rules.append(("scan", 30, 60))

        if path in {
            "/api/recommendations",
            "/api/scan/recommendations"
        }:
            rules.append(("recommendations", 120, 60))

        for name, limit, window in rules:

            bucket = self.requests[name]

            while bucket and now - bucket[0] >= window:
                bucket.popleft()

            if len(bucket) >= limit:
                retry = max(
                    1,
                    int(window - (now - bucket[0])) + 1
                )

                return False, retry

        for name, _, _ in rules:
            self.requests[name].append(now)

        return True, 0

    def body_limit(self, path):

        if path == "/api/scan":
            return 64 * MIB

        if path.startswith("/api/admin/recipes"):
            return 8 * MIB

        return 64 * 1024

    async def __call__(self, scope, receive, send):

        if scope["type"] != "http":
            await self.app(scope, receive, send)
            return

        path = scope.get("path", "").rstrip("/")
        method = scope.get("method", "")

        if path == "/health" or method == "OPTIONS":
            await self.app(scope, receive, send)
            return

        headers = dict(scope.get("headers", []))

        limit = self.body_limit(path)

        raw_length = headers.get(b"content-length")

        if raw_length is not None:

            try:
                size = int(raw_length)

                if size < 0:
                    raise ValueError()

            except ValueError:

                response = JSONResponse(
                    status_code=400,
                    content={
                        "detail": "Invalid request size."
                    }
                )

                await response(scope, receive, send)
                return

            if size > limit:

                response = JSONResponse(
                    status_code=413,
                    content={
                        "detail": "Request is too large."
                    }
                )

                await response(scope, receive, send)
                return

        allowed, retry = self.allow_request(
            path,
            method
        )

        if not allowed:

            response = JSONResponse(
                status_code=429,
                content={
                    "detail": (
                        "Too many requests. "
                        "Please try again later."
                    )
                },
                headers={
                    "Retry-After": str(retry)
                }
            )

            await response(scope, receive, send)
            return

        received = 0

        async def limited_receive():

            nonlocal received

            message = await receive()

            if message["type"] == "http.request":

                received += len(
                    message.get("body", b"")
                )

                if received > limit:
                    raise HTTPException(
                        status_code=413,
                        detail="Request is too large."
                    )

            return message

        await self.app(
            scope,
            limited_receive,
            send
        )


def configure_production(app):

    production = is_production()

    origins = [
        origin.strip()
        for origin in os.getenv(
            "CORS_ORIGINS", ""
        ).split(",")
        if origin.strip()
    ]

    if production:

        if "*" in origins:
            raise RuntimeError(
                "Wildcard CORS is not allowed in production."
            )

        app.add_middleware(ProductionGuard)

        local_origin_regex = None

    else:

        local_origin_regex = (
            r"http://(localhost|127\.0\.0\.1)(:\d+)?"
        )

    app.add_middleware(
        CORSMiddleware,
        allow_origins=origins,
        allow_origin_regex=local_origin_regex,
        allow_credentials=False,
        allow_methods=[
            "GET",
            "POST",
            "PUT",
            "PATCH",
            "DELETE",
            "OPTIONS"
        ],
        allow_headers=[
            "Authorization",
            "Content-Type",
            "Accept"
        ]
    )