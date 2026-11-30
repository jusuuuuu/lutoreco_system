from html import escape

from fastapi import APIRouter
from fastapi.responses import HTMLResponse

from . import registration_security as security


router = APIRouter()


@router.get(
    "/api/auth/mobile-captcha",
    response_class=HTMLResponse,
    include_in_schema=False,
)
def mobile_captcha():

    site_key = escape(
        security.setting("RECAPTCHA_SITE_KEY"),
        quote=True,
    )

    page = """
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport"
          content="width=device-width, initial-scale=1">

    <title>LutoReco Security Verification</title>

    <style>
        * {
            box-sizing: border-box;
        }

        body {
            margin: 0;
            padding: 24px 8px;
            font-family: Arial, sans-serif;
            background: #f5f8f2;
            color: #263c2a;
        }

        .container {
            max-width: 420px;
            margin: 24px auto;
            text-align: center;
        }

        .brand {
            color: #347343;
            font-size: 28px;
            font-weight: bold;
        }

        h2 {
            font-size: 21px;
            margin-top: 24px;
        }

        p {
            font-size: 14px;
            color: #657268;
            line-height: 1.6;
        }

        .captcha-wrapper {
            display: flex;
            justify-content: center;
            margin: 24px auto;
        }

        #status {
            margin-top: 20px;
            font-size: 13px;
            color: #347343;
        }
    </style>

    <script>
        function captchaCompleted(token) {
            if (!token) {
                return;
            }

            document.getElementById("status").textContent =
                "Verification completed.";

            if (window.LutoCaptcha) {
                window.LutoCaptcha.postMessage(token);
            }
        }

        function captchaExpired() {
            document.getElementById("status").textContent =
                "Verification expired. Please try again.";
        }

        function captchaError() {
            document.getElementById("status").textContent =
                "Unable to verify. Check your internet connection.";
        }
    </script>

    <script
        src="https://www.google.com/recaptcha/api.js"
        async
        defer>
    </script>
</head>

<body>
    <main class="container">

        <div class="brand">LutoReco</div>

        <h2>Security Verification</h2>

        <p>
            Complete the CAPTCHA below to verify
            that you are not a robot.
        </p>

        <div class="captcha-wrapper">
            <div
                class="g-recaptcha"
                data-sitekey="__SITE_KEY__"
                data-callback="captchaCompleted"
                data-expired-callback="captchaExpired"
                data-error-callback="captchaError">
            </div>
        </div>

        <div id="status">
            Please complete the verification.
        </div>

        <p>
            This security check helps protect
            your LutoReco account.
        </p>

    </main>
</body>
</html>
"""

    return HTMLResponse(
        content=page.replace("__SITE_KEY__", site_key),
        headers={
            "Cache-Control": "no-store",
            "X-Content-Type-Options": "nosniff",
            "X-Frame-Options": "DENY",
        },
    )