"""Validate LutoReco website deployment prerequisites."""

import argparse
import subprocess
from html.parser import HTMLParser
from pathlib import Path
from urllib.parse import urlsplit


ROOT = Path(__file__).resolve().parents[1]

REQUIRED_FILES = (
    "pubspec.yaml",
    "lib/main.dart",
    "lib/api_client.dart",
    "lib/web_yolo_engine.dart",
    "lib/web_yolo_stub.dart",
    "web/index.html",
    "web/lutoreco_yolo.js",
    "web/models/lutoreco_yolo.onnx",
)


class ScriptParser(HTMLParser):
    """Collect script references from the website entry point."""

    def __init__(self):
        super().__init__()
        self.scripts = []

    def handle_starttag(self, tag, attrs):
        if tag == "script":
            attributes = dict(attrs)
            source = attributes.get("src")

            if source:
                self.scripts.append(source)


def check_tracking(root):
    """Identify required files not yet tracked by Git."""

    result = subprocess.run(
        ["git", "ls-files", "--", *REQUIRED_FILES],
        cwd=root,
        capture_output=True,
        text=True,
        check=False,
    )

    if result.returncode != 0:
        return None

    tracked = set(result.stdout.splitlines())

    return [
        name for name in REQUIRED_FILES
        if name not in tracked
    ]


def verify(root, require_tracked=False):
    failures = []
    warnings = []

    print("===== LUTORECO WEB READINESS =====")
    print(f"Project: {root}")

    print("\n===== REQUIRED SOURCE FILES =====")

    for name in REQUIRED_FILES:
        path = root / name

        if not path.is_file():
            failures.append(f"Missing file: {name}")
            print(f"FAIL: {name}")
            continue

        if path.stat().st_size == 0:
            failures.append(f"Empty file: {name}")
            print(f"FAIL: {name} is empty")
            continue

        print(
            f"PASS: {name} "
            f"({path.stat().st_size:,} bytes)"
        )

    if failures:
        print("\nRESULT: REQUIRED FILES MISSING OR EMPTY")
        return 1

    print("\n===== WEB INFERENCE INTEGRATION =====")

    parser = ScriptParser()

    parser.feed(
        (root / "web/index.html").read_text(
            encoding="utf-8"
        )
    )

    has_yolo_script = any(
        not urlsplit(source).netloc
        and not urlsplit(source).scheme
        and Path(urlsplit(source).path).name
        == "lutoreco_yolo.js"
        for source in parser.scripts
    )

    if has_yolo_script:
        print("PASS: YOLO script referenced in index.html")
    else:
        failures.append(
            "Missing local YOLO script reference."
        )

    javascript = (
        root / "web/lutoreco_yolo.js"
    ).read_text(encoding="utf-8")

    if "lutoreco_yolo.onnx" in javascript:
        print("PASS: ONNX model referenced by inference script")
    else:
        failures.append(
            "ONNX model reference not found."
        )

    print("\n===== MODEL ASSET =====")

    model = root / "web/models/lutoreco_yolo.onnx"
    size = model.stat().st_size
    size_mib = size / (1024 * 1024)

    print(f"ONNX model size: {size_mib:.2f} MiB")

    print("\n===== GIT SOURCE TRACKING =====")

    untracked = check_tracking(root)

    if untracked is None:
        message = "Unable to verify Git tracking."

        if require_tracked:
            failures.append(message)
        else:
            warnings.append(message)

    elif untracked:
        for name in untracked:
            message = f"Not yet tracked: {name}"

            if require_tracked:
                failures.append(message)
            else:
                warnings.append(message)

    else:
        print("PASS: All required files tracked by Git")

    print("\n===== VALIDATION SUMMARY =====")

    for warning in warnings:
        print(f"WARNING: {warning}")

    for failure in failures:
        print(f"FAIL: {failure}")

    print(f"Failures: {len(failures)}")
    print(f"Warnings: {len(warnings)}")

    if failures:
        print("RESULT: WEB READINESS VALIDATION FAILED")
        return 1

    if warnings:
        print("RESULT: LOCAL WEB PREREQUISITES PASSED WITH WARNINGS")
    else:
        print("RESULT: ALL WEB PREREQUISITES VERIFIED")

    return 0


def main():
    parser = argparse.ArgumentParser(
        description="Validate LutoReco web prerequisites."
    )

    parser.add_argument(
        "--root",
        type=Path,
        default=ROOT,
    )

    parser.add_argument(
        "--require-tracked",
        action="store_true",
        help="Require all deployment files to be tracked by Git.",
    )

    args = parser.parse_args()

    return verify(
        args.root.resolve(),
        args.require_tracked,
    )


if __name__ == "__main__":
    raise SystemExit(main())
