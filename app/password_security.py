import hashlib
import hmac
import re
import secrets


ALGORITHM = "pbkdf2_sha256"

LEGACY_ITERATIONS = 100_000
CURRENT_ITERATIONS = 600_000


LEGACY_PATTERN = re.compile(
    r"([0-9a-f]{32})\$([0-9a-f]{64})"
)

CURRENT_PATTERN = re.compile(
    r"pbkdf2_sha256\$600000\$"
    r"([0-9a-f]{32})\$([0-9a-f]{64})"
)


def derive_digest(
    password: str,
    salt: str,
    iterations: int
) -> str:

    return hashlib.pbkdf2_hmac(
        "sha256",
        password.encode("utf-8"),
        salt.encode("utf-8"),
        iterations
    ).hex()


def hash_password(password: str) -> str:

    salt = secrets.token_hex(16)

    digest = derive_digest(
        password,
        salt,
        CURRENT_ITERATIONS
    )

    return (
        f"{ALGORITHM}$"
        f"{CURRENT_ITERATIONS}$"
        f"{salt}$"
        f"{digest}"
    )


def verify_password(
    password: str,
    stored: str
) -> bool:

    if not isinstance(password, str):
        return False

    if not isinstance(stored, str):
        return False

    current = CURRENT_PATTERN.fullmatch(stored)

    if current:

        salt, expected = current.groups()

        actual = derive_digest(
            password,
            salt,
            CURRENT_ITERATIONS
        )

        return hmac.compare_digest(
            actual,
            expected
        )

    legacy = LEGACY_PATTERN.fullmatch(stored)

    if legacy:

        salt, expected = legacy.groups()

        actual = derive_digest(
            password,
            salt,
            LEGACY_ITERATIONS
        )

        return hmac.compare_digest(
            actual,
            expected
        )

    # Plaintext and malformed passwords are rejected.
    return False


def needs_upgrade(stored: str) -> bool:

    if not isinstance(stored, str):
        return False

    return LEGACY_PATTERN.fullmatch(stored) is not None