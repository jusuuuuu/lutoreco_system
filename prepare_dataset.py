"""Historical LutoReco dataset preparation utility.

This utility prepares annotated ingredient datasets from local ZIP files.
It is not the complete pipeline used for the final corrected model.
It does not reproduce the final negative-image dataset.
Existing dataset output directories must not be overwritten.
"""

import random
import shutil
import zipfile
from collections import defaultdict
from pathlib import Path
import yaml

RAW_ZIPS_DIR = Path("raw_zips")
TEMP_EXTRACT_DIR = Path("_temp_extracted")
OUTPUT_DIR = Path("lutoreco_dataset")

MAX_IMAGES_PER_CLASS = 450
SPLIT_RATIOS = (0.80, 0.15, 0.05)  # train, val, test
RANDOM_SEED = 42

TARGET_CLASSES = [
    "chicken",      # 0
    "pork",         # 1
    "beef",         # 2
    "milkfish",     # 3
    "tilapia",      # 4
    "shrimp",       # 5
    "egg",          # 6
    "eggplant",     # 7
    "sayote",       # 8
    "mung beans",   # 9
]

IMAGE_EXTS = {".jpg", ".jpeg", ".png", ".webp"}


def map_label_to_target_id(raw_name: str) -> int | None:
    name = raw_name.replace("_", " ").replace("-", " ").strip().lower()
    if not name:
        return None
    # Check eggplant before egg so "eggplant" never matches "egg"
    if "eggplant" in name or "talong" in name:
        return 7
    if "egg" in name or "itlog" in name:
        return 6
    if "chicken" in name or "manok" in name:
        return 0
    if "pork" in name or "baboy" in name:
        return 1
    if "beef" in name or "baka" in name:
        return 2
    if "bangus" in name or "milkfish" in name:
        return 3
    if "tilapia" in name:
        return 4
    if "shrimp" in name or "hipon" in name or "prawn" in name:
        return 5
    if "sayote" in name or "chayote" in name:
        return 8
    if any(label in name for label in ("mung bean", "mungbean", "monggo", "munggo")):
        return 9
    return None


def main():
    random.seed(RANDOM_SEED)

    if not RAW_ZIPS_DIR.exists():
        raise FileNotFoundError(f"Create '{RAW_ZIPS_DIR}' and place your 18 .zip files inside it.")

    if TEMP_EXTRACT_DIR.exists():
        raise FileExistsError(
            f"Temporary directory already exists: {TEMP_EXTRACT_DIR}"
        )
    if OUTPUT_DIR.exists():
        raise FileExistsError(
            f"Dataset output already exists: {OUTPUT_DIR}"
        )

    TEMP_EXTRACT_DIR.mkdir(parents=True)

    zip_files = sorted(RAW_ZIPS_DIR.glob("*.zip"))
    print(f"Found {len(zip_files)} zip archives. Extracting & remapping...")

    samples_by_class = defaultdict(list)
    seen_stems = set()
    unmapped_labels = set()

    for idx, zpath in enumerate(zip_files):
        extract_target = TEMP_EXTRACT_DIR / f"ds_{idx:02d}"
        with zipfile.ZipFile(zpath, "r") as zf:
            zf.extractall(extract_target)

        yaml_files = list(extract_target.rglob("data.yaml"))
        if not yaml_files:
            print(f"[WARNING] No data.yaml in {zpath.name}, skipping.")
            continue

        meta = yaml.safe_load(yaml_files[0].read_text(encoding="utf-8"))
        raw_names = meta.get("names", [])
        if isinstance(raw_names, dict):
            orig_id_to_name = {int(k): str(v).strip() for k, v in raw_names.items()}
        else:
            orig_id_to_name = {i: str(v).strip() for i, v in enumerate(raw_names)}

        print(f"  - {zpath.name}: {list(orig_id_to_name.values())}")

        for img_path in extract_target.rglob("*"):
            if img_path.suffix.lower() not in IMAGE_EXTS:
                continue

            # Deduplicate identical Roboflow image hashes across overlapping zips
            if img_path.stem in seen_stems:
                continue

            label_path = img_path.with_suffix(".txt")
            if not label_path.exists() and img_path.parent.name == "images":
                label_path = img_path.parent.parent / "labels" / f"{img_path.stem}.txt"

            if not label_path.exists():
                continue

            new_lines = []
            present_classes = []
            for line in label_path.read_text(encoding="utf-8").splitlines():
                parts = line.strip().split()
                if len(parts) < 5:
                    continue
                orig_id = int(float(parts[0]))
                orig_name = orig_id_to_name.get(orig_id, "")
                target_id = map_label_to_target_id(orig_name)
                if target_id is None:
                    unmapped_labels.add(orig_name)
                    continue
                new_lines.append(f"{target_id} " + " ".join(parts[1:]))
                present_classes.append(target_id)

            if new_lines:
                seen_stems.add(img_path.stem)
                samples_by_class[present_classes[0]].append((img_path, new_lines))

    for split in ("train", "val", "test"):
        (OUTPUT_DIR / split / "images").mkdir(parents=True, exist_ok=True)
        (OUTPUT_DIR / split / "labels").mkdir(parents=True, exist_ok=True)

    print("\nFinal Balanced Dataset:")
    counter = 0
    for cid, cname in enumerate(TARGET_CLASSES):
        items = samples_by_class[cid]
        random.shuffle(items)
        if len(items) > MAX_IMAGES_PER_CLASS:
            items = items[:MAX_IMAGES_PER_CLASS]

        n = len(items)
        n_train = int(n * SPLIT_RATIOS[0])
        n_val = int(n * SPLIT_RATIOS[1])

        splits = {
            "train": items[:n_train],
            "val": items[n_train:n_train + n_val],
            "test": items[n_train + n_val:],
        }

        for split_name, split_items in splits.items():
            for img_path, lines in split_items:
                counter += 1
                stem = f"{cname.replace(' ', '_')}_{counter:05d}"
                dst_img = OUTPUT_DIR / split_name / "images" / f"{stem}{img_path.suffix.lower()}"
                dst_lbl = OUTPUT_DIR / split_name / "labels" / f"{stem}.txt"
                shutil.copy2(img_path, dst_img)
                dst_lbl.write_text("\n".join(lines) + "\n", encoding="utf-8")

        print(f"  [{cid}] {cname:<12} -> {n:<4} images (train: {len(splits['train'])}, val: {len(splits['val'])}, test: {len(splits['test'])})")

    final_yaml = {
        "path": str(OUTPUT_DIR.resolve()),
        "train": "train/images",
        "val": "val/images",
        "test": "test/images",
        "nc": len(TARGET_CLASSES),
        "names": {i: name for i, name in enumerate(TARGET_CLASSES)},
    }
    (OUTPUT_DIR / "data.yaml").write_text(yaml.safe_dump(final_yaml, sort_keys=False), encoding="utf-8")

    shutil.rmtree(TEMP_EXTRACT_DIR)

    if unmapped_labels:
        print(f"\n[NOTE] Skipped unmapped labels: {sorted(unmapped_labels)}")
    print(f"\nReady for training! YAML path: {(OUTPUT_DIR / 'data.yaml').resolve()}")


if __name__ == "__main__":
    main()