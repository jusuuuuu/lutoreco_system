"""Run read-only smoke tests against LutoReco's public deployment."""

import hashlib
import json
import time

from urllib.error import HTTPError, URLError
from urllib.request import Request, urlopen

from verify_detection_models import EXPECTED_MODELS


WEBSITE = "https://lutoreco-system.pages.dev"
BACKEND = "https://lutoreco-system.onrender.com"

EXPECTED_MODEL_HASH = EXPECTED_MODELS["ONNX"]["sha256"]

TIMEOUT = 90
MAX_RESPONSE_BYTES = 25 * 1024 * 1024


def request(url, method="GET", headers=None):
    """Retrieve a public resource with bounded response size."""

    request_headers = {
        "User-Agent": "LutoReco-Deployment-Validator/1.0",
        "Accept-Encoding": "identity",
    }

    if headers:
        request_headers.update(headers)

    req = Request(
        url,
        headers=request_headers,
        method=method,
    )

    started = time.monotonic()

    with urlopen(req, timeout=TIMEOUT) as response:
        if response.geturl() != url:
            raise ValueError("Unexpected URL redirect.")

        if response.status not in (200, 204):
            raise ValueError(
                f"Unexpected HTTP status: {response.status}"
            )

        body = response.read(MAX_RESPONSE_BYTES + 1)

        if len(body) > MAX_RESPONSE_BYTES:
            raise ValueError(
                "Response exceeds allowed size."
            )

        elapsed = time.monotonic() - started

        return body, response.headers, elapsed


def require(condition, message):
    if not condition:
        raise ValueError(message)


def contains(body, text):
    return text.encode("utf-8") in body


def check_website():
    body, headers, elapsed = request(WEBSITE + "/")

    require(
        "text/html" in headers.get("Content-Type", "").lower(),
        "Website did not return HTML.",
    )

    require(
        contains(body, "flutter_bootstrap.js"),
        "Flutter bootstrap reference missing.",
    )

    require(
        contains(body, "lutoreco_yolo.js"),
        "YOLO JavaScript reference missing.",
    )

    return f"Website accessible in {elapsed:.2f}s"


def check_bootstrap():
    body, _, _ = request(
        WEBSITE + "/flutter_bootstrap.js"
    )

    require(
        len(body) > 0 and not body.lstrip().startswith(b"<"),
        "Invalid Flutter bootstrap response.",
    )

    return f"Flutter bootstrap: {len(body):,} bytes"


def check_compiled_app():
    body, _, _ = request(
        WEBSITE + "/main.dart.js"
    )

    require(
        contains(body, BACKEND),
        "Production API URL not found.",
    )

    return "Compiled application contains production API URL"


def check_yolo_script():
    body, _, _ = request(
        WEBSITE + "/lutoreco_yolo.js"
    )

    require(
        contains(body, "lutoreco_yolo.onnx"),
        "ONNX model reference missing.",
    )

    return f"YOLO inference script: {len(body):,} bytes"


def check_model():
    body, _, elapsed = request(
        WEBSITE + "/models/lutoreco_yolo.onnx"
    )

    actual_hash = hashlib.sha256(body).hexdigest()

    require(
        actual_hash == EXPECTED_MODEL_HASH,
        f"Public model checksum mismatch: {actual_hash}",
    )

    return (
        f"Model verified: {len(body):,} bytes; "
        f"downloaded in {elapsed:.2f}s"
    )


def check_backend():
    body, _, elapsed = request(
        BACKEND + "/health",
        headers={"Accept": "application/json"},
    )

    payload = json.loads(body.decode("utf-8"))

    require(
        isinstance(payload, dict)
        and payload.get("status") == "ok",
        "Backend health response is invalid.",
    )

    return f"Backend healthy in {elapsed:.2f}s"


def check_cors():
    _, headers, _ = request(
        BACKEND + "/health",
        headers={"Origin": WEBSITE},
    )

    allowed_origin = headers.get(
        "Access-Control-Allow-Origin", ""
    )

    require(
        allowed_origin in (WEBSITE, "*"),
        f"Website origin is not allowed: {allowed_origin}",
    )

    return f"Allowed origin: {allowed_origin}"


def check_scan_preflight():
    _, headers, _ = request(
        BACKEND + "/api/scan",
        method="OPTIONS",
        headers={
            "Origin": WEBSITE,
            "Access-Control-Request-Method": "POST",
            "Access-Control-Request-Headers": (
                "authorization,content-type"
            ),
        },
    )

    allowed_origin = headers.get(
        "Access-Control-Allow-Origin", ""
    )

    methods = {
        value.strip().upper()
        for value in headers.get(
            "Access-Control-Allow-Methods", ""
        ).split(",")
    }

    allowed_headers = {
        value.strip().lower()
        for value in headers.get(
            "Access-Control-Allow-Headers", ""
        ).split(",")
    }

    require(
        allowed_origin in (WEBSITE, "*"),
        "Scan preflight rejected the website origin.",
    )

    require(
        "POST" in methods,
        "POST is not permitted by CORS.",
    )

    require(
        {"authorization", "content-type"}
        .issubset(allowed_headers),
        "Required request headers are not permitted.",
    )

    return "Scan API preflight permits required method and headers"


def main():
    checks = (
        ("Public website", check_website),
        ("Flutter bootstrap", check_bootstrap),
        ("Production API configuration", check_compiled_app),
        ("YOLO inference script", check_yolo_script),
        ("Public ONNX model integrity", check_model),
        ("Production backend health", check_backend),
        ("Website origin CORS", check_cors),
        ("Scan API CORS preflight", check_scan_preflight),
    )

    passed = 0

    print("===== LUTORECO PUBLIC DEPLOYMENT =====")
    print(f"Website: {WEBSITE}")
    print(f"Backend: {BACKEND}")

    for name, check in checks:
        print(f"\nChecking: {name}")

        try:
            message = check()

        except (
            HTTPError,
            URLError,
            TimeoutError,
            OSError,
            ValueError,
        ) as error:
            print(f"FAIL: {error}")

        else:
            print(f"PASS: {message}")
            passed += 1

    print("\n===== DEPLOYMENT SUMMARY =====")
    print(f"Passed: {passed}/{len(checks)}")
    print(f"Failed: {len(checks) - passed}")

    if passed == len(checks):
        print("RESULT: PUBLIC SMOKE TESTS PASSED")
        return 0

    print("RESULT: PUBLIC DEPLOYMENT REQUIRES REVIEW")
    return 1


if __name__ == "__main__":
    raise SystemExit(main())
