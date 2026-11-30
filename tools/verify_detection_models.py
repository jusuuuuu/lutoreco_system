"""Verify the integrity of LutoReco's trained detection models."""

import argparse
import hashlib
from pathlib import Path


PROJECT_ROOT = Path(__file__).resolve().parents[1]

EXPECTED_MODELS = {
    "PyTorch": {
        "path": "models/best.pt",
        "sha256": (
            "6419ac8a703db307caac6bfb64057ae965"
            "26818788aade29b5032968c38b3081"
        ),
    },
    "TensorFlow Lite": {
        "path": (
            "android/app/src/main/assets/"
            "lutoreco_yolo.tflite"
        ),
        "sha256": (
            "35a15cf113ced7758a57a85b91f2ed3e8"
            "44aad9b57156270f4a160fb70395bcd"
        ),
    },
    "ONNX": {
        "path": "web/models/lutoreco_yolo.onnx",
        "sha256": (
            "f1b5d6f9528bf1651607a3da81fae4bc7"
            "ce665505e06351ed3e9054515f2bcaf"
        ),
    },
}


def calculate_sha256(file_path):
    """Calculate a file checksum using bounded memory."""
    digest = hashlib.sha256()

    with file_path.open("rb") as file:
        for chunk in iter(
            lambda: file.read(1024 * 1024), b""
        ):
            digest.update(chunk)

    return digest.hexdigest()


def verify_models(root):
    """Verify all expected models and return an exit code."""
    passed = 0
    total = len(EXPECTED_MODELS)

    print("===== LUTORECO MODEL INTEGRITY =====")

    for model_name, config in EXPECTED_MODELS.items():
        path = root / config["path"]

        print(f"\nModel: {model_name}")
        print(f"File: {config['path']}")

        if not path.is_file():
            print("FAIL: Model file missing.")
            continue

        try:
            actual_hash = calculate_sha256(path)
            size = path.stat().st_size

        except OSError as error:
            print(f"FAIL: Cannot read model: {error}")
            continue

        print(f"Size: {size:,} bytes")
        print(f"Expected SHA256: {config['sha256']}")
        print(f"Actual SHA256:   {actual_hash}")

        if actual_hash != config["sha256"]:
            print("FAIL: Checksum mismatch.")
            continue

        print("PASS: Model integrity verified.")
        passed += 1

    print("\n===== VALIDATION SUMMARY =====")
    print(f"Passed: {passed}/{total}")
    print(f"Failed: {total - passed}/{total}")

    if passed == total:
        print("RESULT: ALL MODELS VERIFIED")
        return 0

    print("RESULT: MODEL VALIDATION FAILED")
    return 1


def main():
    parser = argparse.ArgumentParser(
        description="Verify LutoReco detection model integrity."
    )

    parser.add_argument(
        "--root",
        type=Path,
        default=PROJECT_ROOT,
        help="Optional project directory to validate.",
    )

    args = parser.parse_args()
    return verify_models(args.root.resolve())


if __name__ == "__main__":
    raise SystemExit(main())
