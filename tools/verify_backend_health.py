"""Verify the availability and health of LutoReco's backend."""

import argparse
import json
import time
import unittest

from unittest.mock import MagicMock, patch
from urllib.error import HTTPError, URLError
from urllib.parse import urlsplit
from urllib.request import Request, urlopen


DEFAULT_URL = (
    "https://lutoreco-system.onrender.com/health"
)

MAX_RESPONSE_SIZE = 65536


def check_health(url, timeout=90):
    """Return health status, message and elapsed seconds."""

    started = time.monotonic()

    def result(passed, message):
        return (
            passed,
            message,
            time.monotonic() - started,
        )

    parsed = urlsplit(url)

    if (
        parsed.scheme != "https"
        or not parsed.hostname
        or parsed.username
        or parsed.password
    ):
        return result(
            False,
            "A valid HTTPS endpoint is required.",
        )

    request = Request(
        url,
        headers={
            "Accept": "application/json",
            "User-Agent": "LutoReco-Health-Validator/1.0",
        },
        method="GET",
    )

    try:
        with urlopen(
            request,
            timeout=timeout,
        ) as response:

            if response.geturl() != url:
                return result(
                    False,
                    "Unexpected endpoint redirect.",
                )

            if response.status != 200:
                return result(
                    False,
                    f"Unexpected HTTP status: "
                    f"{response.status}",
                )

            body = response.read(
                MAX_RESPONSE_SIZE + 1
            )

            if len(body) > MAX_RESPONSE_SIZE:
                return result(
                    False,
                    "Response exceeds the size limit.",
                )

            payload = json.loads(
                body.decode("utf-8")
            )

            if not isinstance(payload, dict):
                return result(
                    False,
                    "Unexpected JSON response structure.",
                )

            if payload.get("status") != "ok":
                return result(
                    False,
                    "Backend did not report healthy status.",
                )

            return result(
                True,
                "HTTP 200; JSON status is ok.",
            )

    except HTTPError as error:
        return result(
            False,
            f"HTTP error: {error.code}",
        )

    except URLError as error:
        return result(
            False,
            f"Connection error: {error.reason}",
        )

    except TimeoutError:
        return result(
            False,
            "Backend connection timed out.",
        )

    except (json.JSONDecodeError, UnicodeDecodeError):
        return result(
            False,
            "Backend returned invalid JSON.",
        )

    except OSError as error:
        return result(
            False,
            f"Network error: {error}",
        )


class HealthValidatorTests(unittest.TestCase):
    """Test health validation without external requests."""

    def mock_response(
        self,
        body,
        status=200,
        final_url=DEFAULT_URL,
    ):
        response = MagicMock()

        response.status = status
        response.geturl.return_value = final_url
        response.read.return_value = body

        context = MagicMock()
        context.__enter__.return_value = response

        return context

    def test_healthy_backend(self):
        with patch(
            "__main__.urlopen",
            return_value=self.mock_response(
                b'{"status":"ok"}'
            ),
        ):
            passed, _, _ = check_health(DEFAULT_URL)
            self.assertTrue(passed)

    def test_unhealthy_backend(self):
        with patch(
            "__main__.urlopen",
            return_value=self.mock_response(
                b'{"status":"error"}'
            ),
        ):
            passed, _, _ = check_health(DEFAULT_URL)
            self.assertFalse(passed)

    def test_invalid_json(self):
        with patch(
            "__main__.urlopen",
            return_value=self.mock_response(
                b"<html>Server error</html>"
            ),
        ):
            passed, _, _ = check_health(DEFAULT_URL)
            self.assertFalse(passed)

    def test_invalid_http_status(self):
        with patch(
            "__main__.urlopen",
            return_value=self.mock_response(
                b'{"status":"ok"}',
                status=503,
            ),
        ):
            passed, _, _ = check_health(DEFAULT_URL)
            self.assertFalse(passed)

    def test_connection_failure(self):
        with patch(
            "__main__.urlopen",
            side_effect=URLError("Test failure"),
        ):
            passed, _, _ = check_health(DEFAULT_URL)
            self.assertFalse(passed)

    def test_timeout(self):
        with patch(
            "__main__.urlopen",
            side_effect=TimeoutError(),
        ):
            passed, _, _ = check_health(DEFAULT_URL)
            self.assertFalse(passed)

    def test_unexpected_redirect(self):
        with patch(
            "__main__.urlopen",
            return_value=self.mock_response(
                b'{"status":"ok"}',
                final_url="https://example.com/health",
            ),
        ):
            passed, _, _ = check_health(DEFAULT_URL)
            self.assertFalse(passed)

    def test_invalid_protocol(self):
        passed, _, _ = check_health(
            "http://example.com/health"
        )

        self.assertFalse(passed)


def main():
    parser = argparse.ArgumentParser(
        description="Verify LutoReco backend health."
    )

    parser.add_argument(
        "--url",
        default=DEFAULT_URL,
    )

    parser.add_argument(
        "--timeout",
        type=float,
        default=90,
    )

    parser.add_argument(
        "--self-test",
        action="store_true",
    )

    args = parser.parse_args()

    if args.timeout <= 0:
        parser.error("Timeout must be positive.")

    if args.self_test:
        suite = (
            unittest.defaultTestLoader
            .loadTestsFromTestCase(
                HealthValidatorTests
            )
        )

        result = unittest.TextTestRunner(
            verbosity=2
        ).run(suite)

        return 0 if result.wasSuccessful() else 1

    print("===== LUTORECO BACKEND HEALTH =====")
    print(f"Endpoint: {args.url}")
    print(f"Socket timeout: {args.timeout} seconds")

    passed, message, elapsed = check_health(
        args.url,
        args.timeout,
    )

    print(f"Response: {message}")
    print(f"Elapsed time: {elapsed:.2f} seconds")

    if passed:
        print("RESULT: PRODUCTION BACKEND HEALTHY")
        return 0

    print("RESULT: BACKEND HEALTH CHECK FAILED")
    return 1


if __name__ == "__main__":
    raise SystemExit(main())
