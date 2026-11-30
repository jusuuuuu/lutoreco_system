"""Compare LutoReco ingredient predictions across model formats."""

import argparse
import math
import os
from pathlib import Path

os.environ["YOLO_AUTOINSTALL"] = "false"

from ultralytics import YOLO


ROOT = Path(__file__).resolve().parents[1]

CLASSES = (
    "chicken",
    "pork",
    "beef",
    "milkfish",
    "tilapia",
    "shrimp",
    "egg",
    "eggplant",
    "sayote",
    "mung beans",
)

MODEL_FILES = {
    "PyTorch": "models/best.pt",
    "TFLite": (
        "android/app/src/main/assets/"
        "lutoreco_yolo.tflite"
    ),
    "ONNX": "web/models/lutoreco_yolo.onnx",
}

IMAGE_EXTENSIONS = {
    ".jpg", ".jpeg", ".png", ".bmp", ".webp"
}

IMAGE_SIZE = 416
CONFIDENCE = 0.40
IOU = 0.70
MAX_DETECTIONS = 300
TOLERANCE = 0.02


def read_label_classes(label_path):
    """Read ingredient class IDs from a YOLO label file."""

    if not label_path.is_file():
        raise FileNotFoundError(label_path)

    classes = set()

    for line in label_path.read_text(
        encoding="utf-8"
    ).splitlines():

        if not line.strip():
            continue

        values = line.split()
        class_id = int(values[0])

        if not 0 <= class_id < len(CLASSES):
            raise ValueError(
                f"Invalid class ID in {label_path}"
            )

        classes.add(class_id)

    return classes


def select_images(dataset, per_class, negatives):
    """Select a reproducible sample using dataset labels."""

    images_dir = dataset / "test" / "images"
    labels_dir = dataset / "test" / "labels"

    if not images_dir.is_dir():
        raise FileNotFoundError(images_dir)

    if not labels_dir.is_dir():
        raise FileNotFoundError(labels_dir)

    images = sorted(
        path for path in images_dir.iterdir()
        if path.is_file()
        and path.suffix.lower() in IMAGE_EXTENSIONS
    )

    records = []

    for image in images:
        label = labels_dir / f"{image.stem}.txt"
        records.append(
            (image, read_label_classes(label))
        )

    selected = {}

    for class_id, name in enumerate(CLASSES):
        candidates = [
            (image, labels)
            for image, labels in records
            if class_id in labels
        ]

        if len(candidates) < per_class:
            raise ValueError(
                f"Insufficient test images for {name}"
            )

        for image, labels in candidates[:per_class]:
            selected[image] = labels

    negative_candidates = [
        (image, labels)
        for image, labels in records
        if not labels
    ]

    if len(negative_candidates) < negatives:
        raise ValueError(
            "Insufficient negative test images."
        )

    for image, labels in negative_candidates[:negatives]:
        selected[image] = labels

    return selected


def load_models():
    """Load the three existing trained model formats."""

    models = {}

    for name, relative_path in MODEL_FILES.items():
        path = ROOT / relative_path

        if not path.is_file():
            raise FileNotFoundError(path)

        print(f"Loading {name}: {path.name}")

        models[name] = YOLO(
            str(path),
            task="detect",
        )

    names = models["PyTorch"].names

    actual_names = tuple(
        str(names[index])
        .replace("_", " ")
        .strip()
        .lower()
        for index in range(len(names))
    )

    if actual_names != CLASSES:
        raise ValueError(
            f"Unexpected model classes: {actual_names}"
        )

    return models


def detect(model, image):
    """Return the highest confidence per ingredient."""

    results = model.predict(
        source=str(image),
        imgsz=IMAGE_SIZE,
        conf=CONFIDENCE,
        iou=IOU,
        max_det=MAX_DETECTIONS,
        rect=False,
        device="cpu",
        verbose=False,
        save=False,
    )

    ingredients = {}

    for result in results:
        if result.boxes is None:
            continue

        class_ids = result.boxes.cls.cpu().tolist()
        confidences = result.boxes.conf.cpu().tolist()

        for class_id, confidence in zip(
            class_ids, confidences
        ):
            class_id = int(class_id)
            confidence = float(confidence)

            if not 0 <= class_id < len(CLASSES):
                raise ValueError(
                    f"Unexpected class ID: {class_id}"
                )

            if not math.isfinite(confidence):
                raise ValueError(
                    "Invalid confidence score."
                )

            if confidence <= CONFIDENCE:
                continue

            name = CLASSES[class_id]

            ingredients[name] = max(
                ingredients.get(name, 0.0),
                confidence,
            )

    return ingredients


def compare(reference, candidate):
    """Check ingredient sets and confidence differences."""

    if set(reference) != set(candidate):
        return False, "Ingredient sets differ"

    max_difference = max(
        (
            abs(reference[name] - candidate[name])
            for name in reference
        ),
        default=0.0,
    )

    passed = max_difference <= TOLERANCE

    return passed, (
        f"Maximum confidence difference: "
        f"{max_difference:.6f}"
    )


def describe(predictions):
    """Format ingredient predictions for terminal output."""

    if not predictions:
        return "None"

    return ", ".join(
        f"{name}={confidence:.4f}"
        for name, confidence
        in sorted(predictions.items())
    )


def run(dataset, per_class, negatives):
    samples = select_images(
        dataset, per_class, negatives
    )

    models = load_models()

    passed_images = 0
    passed_comparisons = 0
    total_comparisons = len(samples) * 2

    negative_count = 0

    negative_rejections = {
        name: 0 for name in models
    }

    print("\n===== DETECTION CONSISTENCY TEST =====")
    print(f"Selected images: {len(samples)}")
    print(f"Confidence threshold: {CONFIDENCE}")
    print(f"Confidence tolerance: {TOLERANCE}")

    for index, (image, labels) in enumerate(
        samples.items(), start=1
    ):
        print(
            f"\n[{index}/{len(samples)}] "
            f"{image.name}"
        )

        expected = ", ".join(
            CLASSES[class_id]
            for class_id in sorted(labels)
        ) or "Negative image"

        print(f"Dataset labels: {expected}")

        predictions = {
            name: detect(model, image)
            for name, model in models.items()
        }

        for name, detected in predictions.items():
            print(f"{name}: {describe(detected)}")

        if not labels:
            negative_count += 1

            for name, detected in predictions.items():
                if not detected:
                    negative_rejections[name] += 1

        image_passed = True

        for name in ("TFLite", "ONNX"):
            passed, message = compare(
                predictions["PyTorch"],
                predictions[name],
            )

            status = "PASS" if passed else "FAIL"

            print(
                f"PyTorch vs {name}: "
                f"{status} - {message}"
            )

            if passed:
                passed_comparisons += 1
            else:
                image_passed = False

        if image_passed:
            passed_images += 1

    print("\n===== CONSISTENCY SUMMARY =====")

    print(
        f"Matching images: "
        f"{passed_images}/{len(samples)}"
    )

    print(
        f"Matching comparisons: "
        f"{passed_comparisons}/{total_comparisons}"
    )

    print("\n===== NEGATIVE IMAGE RESULTS =====")

    for name, count in negative_rejections.items():
        print(
            f"{name}: "
            f"{count}/{negative_count} rejected"
        )

    print(
        "\nNote: Model agreement is not "
        "a measurement of detection accuracy."
    )

    if passed_images == len(samples):
        print("RESULT: MODEL CONSISTENCY VERIFIED")
        return 0

    print("RESULT: MODEL DIFFERENCES DETECTED")
    return 1


def main():
    parser = argparse.ArgumentParser(
        description=(
            "Compare LutoReco detection model formats."
        )
    )

    parser.add_argument(
        "--dataset",
        type=Path,
        required=True,
    )

    parser.add_argument(
        "--per-class",
        type=int,
        default=2,
    )

    parser.add_argument(
        "--negatives",
        type=int,
        default=3,
    )

    args = parser.parse_args()

    if args.per_class < 1 or args.negatives < 1:
        parser.error(
            "Sample counts must be positive."
        )

    return run(
        args.dataset.resolve(),
        args.per_class,
        args.negatives,
    )


if __name__ == "__main__":
    raise SystemExit(main())
