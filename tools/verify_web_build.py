"""Validate compiled LutoReco website deployment artifacts."""

import argparse
from pathlib import Path

from verify_detection_models import (
    calculate_sha256,
    EXPECTED_MODELS,
)


ROOT = Path(__file__).resolve().parents[1]

DEFAULT_BUILD = ROOT / "build" / "web"

PRODUCTION_API = (
    "https://lutoreco-system.onrender.com"
)

REQUIRED_FILES = (
    "index.html",
    "flutter.js",
    "flutter_bootstrap.js",
    "main.dart.js",
    "manifest.json",
    "lutoreco_yolo.js",
    "models/lutoreco_yolo.onnx",
)

EXPECTED_MODEL_HASH = EXPECTED_MODELS["ONNX"]["sha256"]

MIB = 1024 * 1024

SENSITIVE_EXTENSIONS = {
    ".pem",
    ".key",
    ".sql",
    ".p12",
    ".pfx",
    ".jks",
    ".keystore",
    ".sqlite",
    ".sqlite3",
    ".db",
}

UNEXPECTED_FILES = {
    "yolo_smoke_test.html",
    "credentials.json",
    "secrets.json",
    "service_account.json",
}


def is_unexpected(path):
    """Check for sensitive or development-only filenames."""

    name = path.name.lower()

    return (
        name == ".env"
        or name.startswith(".env.")
        or name in UNEXPECTED_FILES
        or path.suffix.lower() in SENSITIVE_EXTENSIONS
        or ".git" in path.parts
    )


def verify(build, api_url, max_file_mib):
    """Validate website artifacts without modifying files."""

    failures = []

    print("===== LUTORECO WEB BUILD VALIDATION =====")
    print(f"Build directory: {build}")

    if not build.is_dir():
        print("FAIL: Website build directory not found.")
        return 1

    print("\n===== REQUIRED BUILD FILES =====")

    for name in REQUIRED_FILES:
        path = build / name

        if not path.is_file():
            failures.append(f"Missing file: {name}")
            print(f"FAIL: {name}")
            continue

        size = path.stat().st_size

        if size == 0:
            failures.append(f"Empty file: {name}")
            print(f"FAIL: {name} is empty")
            continue

        print(f"PASS: {name} ({size:,} bytes)")

    if failures:
        print("\nRESULT: REQUIRED BUILD FILES INVALID")
        return 1

    print("\n===== PRODUCTION API CONFIGURATION =====")

    compiled_app = (
        build / "main.dart.js"
    ).read_text(encoding="utf-8")

    if api_url in compiled_app:
        print(f"PASS: Expected API URL found: {api_url}")
    else:
        failures.append("Expected API URL not found.")
        print("FAIL: Expected API URL not found.")

    print("\n===== WEB INFERENCE INTEGRATION =====")

    index = (
        build / "index.html"
    ).read_text(encoding="utf-8")

    javascript = (
        build / "lutoreco_yolo.js"
    ).read_text(encoding="utf-8")

    if "lutoreco_yolo.js" in index:
        print("PASS: YOLO JavaScript reference found.")
    else:
        failures.append("YOLO script reference missing.")

    if "lutoreco_yolo.onnx" in javascript:
        print("PASS: ONNX model reference found.")
    else:
        failures.append("ONNX model reference missing.")

    print("\n===== ONNX MODEL INTEGRITY =====")

    model = build / "models/lutoreco_yolo.onnx"
    actual_hash = calculate_sha256(model)

    print(f"Expected SHA256: {EXPECTED_MODEL_HASH}")
    print(f"Actual SHA256:   {actual_hash}")

    if actual_hash == EXPECTED_MODEL_HASH:
        print("PASS: Correct detection model included.")
    else:
        failures.append("ONNX model checksum mismatch.")

    print("\n===== BUILD SIZE AND FILE INSPECTION =====")

    files = sorted(
        path for path in build.rglob("*")
        if path.is_file()
    )

    sizes = [
        (path, path.stat().st_size)
        for path in files
    ]

    total_bytes = sum(
        size for _, size in sizes
    )

    largest_path, largest_size = max(
        sizes,
        key=lambda item: item[1],
    )

    print(f"Total files: {len(files)}")
    print(f"Total size: {total_bytes / MIB:.2f} MiB")

    print(
        "Largest file: "
        f"{largest_path.relative_to(build).as_posix()}"
    )

    print(
        f"Largest file size: "
        f"{largest_size / MIB:.2f} MiB"
    )

    print(
        f"Local per-file size budget: "
        f"{max_file_mib:.2f} MiB"
    )

    oversized = [
        path.relative_to(build).as_posix()
        for path, size in sizes
        if size > max_file_mib * MIB
    ]

    if oversized:
        for name in oversized:
            failures.append(
                f"File exceeds size budget: {name}"
            )
    else:
        print("PASS: All files within size budget.")

    print("\n===== UNEXPECTED FILE INSPECTION =====")

    unexpected = [
        path.relative_to(build).as_posix()
        for path in files
        if is_unexpected(path.relative_to(build))
    ]

    if unexpected:
        for name in unexpected:
            failures.append(
                f"Unexpected deployment file: {name}"
            )
    else:
        print("PASS: No prohibited filenames detected.")

    print("\n===== VALIDATION SUMMARY =====")

    for failure in failures:
        print(f"FAIL: {failure}")

    print(f"Failures: {len(failures)}")

    if failures:
        print("RESULT: WEB BUILD VALIDATION FAILED")
        return 1

    print("RESULT: WEB BUILD ARTIFACTS VERIFIED")
    return 0


def main():
    parser = argparse.ArgumentParser(
        description=(
            "Validate LutoReco website build artifacts."
        )
    )

    parser.add_argument(
        "--build",
        type=Path,
        default=DEFAULT_BUILD,
    )

    parser.add_argument(
        "--api-url",
        default=PRODUCTION_API,
    )

    parser.add_argument(
        "--max-file-mib",
        type=float,
        default=25,
    )

    args = parser.parse_args()

    if args.max_file_mib <= 0:
        parser.error("File size budget must be positive.")

    try:
        return verify(
            args.build.resolve(),
            args.api_url,
            args.max_file_mib,
        )

    except (OSError, UnicodeError) as error:
        print(f"FAIL: Unable to inspect build: {error}")
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
