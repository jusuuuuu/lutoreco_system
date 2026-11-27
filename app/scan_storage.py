from pathlib import Path
from io import BytesIO
import argparse

from PIL import Image, ImageOps, UnidentifiedImageError
from sqlalchemy import text


ROOT = Path(__file__).resolve().parent.parent
UPLOAD_DIR = (ROOT / "uploads").resolve()

MAX_SOURCE_BYTES = 25 * 1024 * 1024
MAX_SOURCE_PIXELS = 16_000_000
MAX_ARCHIVE_BYTES = 512 * 1024

ALLOWED_FORMATS = {"JPEG", "PNG", "WEBP"}


class ScanPhotoError(ValueError):
    pass


# ===================================================
# IMAGE VALIDATION AND COMPRESSION
# ===================================================


def prepare_scan_photo(path):

    path = Path(path)

    if not path.is_file():
        raise ScanPhotoError("Photograph not found.")

    if path.stat().st_size > MAX_SOURCE_BYTES:
        raise ScanPhotoError(
            "Photograph exceeds 25 MB."
        )

    try:

        with Image.open(path) as source:

            if source.format not in ALLOWED_FORMATS:
                raise ScanPhotoError(
                    "Unsupported image format."
                )

            if source.width * source.height > MAX_SOURCE_PIXELS:
                raise ScanPhotoError(
                    "Photograph exceeds 16 megapixels."
                )

            source.thumbnail(
                (1280, 1280),
                Image.Resampling.LANCZOS
            )

            with ImageOps.exif_transpose(source) as oriented:
                image = oriented.convert("RGB")

                try:

                    for dimension in (1280, 960, 640, 480):

                        image.thumbnail(
                            (dimension, dimension),
                            Image.Resampling.LANCZOS
                        )

                        for quality in (85, 70, 55):

                            buffer = BytesIO()

                            image.save(
                                buffer,
                                format="JPEG",
                                quality=quality,
                                optimize=True
                            )

                            data = buffer.getvalue()

                            if 0 < len(data) <= MAX_ARCHIVE_BYTES:
                                return data

                finally:
                    image.close()

    except ScanPhotoError:
        raise

    except (
        UnidentifiedImageError,
        Image.DecompressionBombError,
        OSError,
        ValueError,
        SyntaxError
    ) as error:

        raise ScanPhotoError(
            "Invalid photograph."
        ) from error

    raise ScanPhotoError(
        "Unable to compress photograph within the limit."
    )


# ===================================================
# DATABASE STORAGE
# ===================================================


def save_scan_photo(db, history_id, path):

    data = prepare_scan_photo(path)

    db.execute(
        text("""
            INSERT INTO lutoreco.scan_photo (
                history_id,
                image_bytes,
                mime_type
            )
            VALUES (
                :history_id,
                :image_bytes,
                'image/jpeg'
            )
            ON CONFLICT (history_id) DO NOTHING
        """),
        {
            "history_id": history_id,
            "image_bytes": data
        }
    )

    return len(data)


# ===================================================
# SAFE LEGACY PATH RESOLUTION
# ===================================================


def resolve_legacy_path(value):

    if not value:
        raise ScanPhotoError(
            "Missing photograph path."
        )

    path = Path(
        str(value).replace("\\", "/")
    )

    if not path.is_absolute():
        path = ROOT / path

    path = path.resolve()

    if not path.is_relative_to(UPLOAD_DIR):
        raise ScanPhotoError(
            "Photograph path is outside uploads."
        )

    return path


# ===================================================
# EXISTING PHOTOGRAPH MIGRATION
# ===================================================


def migrate_existing_photos(apply=False):

    from .database import SessionLocal, engine

    # Prevent accidental migration against
    # a remote or production database.

    if engine.url.host not in {
        "localhost",
        "127.0.0.1",
        "::1"
    }:
        raise SystemExit(
            "STOP: Migration requires the local database."
        )

    if engine.url.database != "draft_system":
        raise SystemExit(
            "STOP: Expected the draft_system database."
        )

    referenced = set()

    eligible = 0
    already_saved = 0
    missing = 0
    invalid = 0
    total_bytes = 0

    with SessionLocal() as db:

        try:

            rows = db.execute(
                text("""
                    SELECT
                        h.history_id,
                        h.scan_image,
                        p.history_id IS NOT NULL AS saved
                    FROM lutoreco.history h
                    LEFT JOIN lutoreco.scan_photo p
                        ON p.history_id = h.history_id
                    ORDER BY h.history_id
                """)
            ).mappings().all()

            print("\n===== SCAN PHOTO AUDIT =====")

            print(
                "Mode:",
                "APPLY" if apply else "READ-ONLY AUDIT"
            )

            print("History records:", len(rows))

            for row in rows:

                history_id = row["history_id"]

                try:

                    path = resolve_legacy_path(
                        row["scan_image"]
                    )

                    referenced.add(path)

                except ScanPhotoError as error:

                    if row["saved"]:
                        already_saved += 1
                        continue

                    invalid += 1

                    print(
                        f"INVALID: History {history_id}: "
                        f"{error}"
                    )

                    continue

                if row["saved"]:
                    already_saved += 1
                    continue

                if not path.is_file():

                    missing += 1

                    print(
                        f"MISSING: History {history_id}"
                    )

                    continue

                try:

                    if apply:
                        size = save_scan_photo(
                            db,
                            history_id,
                            path
                        )

                    else:
                        size = len(
                            prepare_scan_photo(path)
                        )

                    eligible += 1
                    total_bytes += size

                except (ScanPhotoError, OSError) as error:

                    invalid += 1

                    print(
                        f"INVALID: History {history_id}: "
                        f"{error}"
                    )

            existing_files = {
                path.resolve()
                for path in UPLOAD_DIR.rglob("*")
                if path.is_file()
            }

            unreferenced = (
                existing_files - referenced
            )

            print("\n===== AUDIT SUMMARY =====")

            print("History records:", len(rows))
            print("Already stored:", already_saved)
            print("Eligible for migration:", eligible)
            print("Missing photographs:", missing)
            print("Invalid photographs:", invalid)
            print("Files in uploads:", len(existing_files))

            print(
                "Files not referenced by history:",
                len(unreferenced)
            )

            print(
                "Estimated additional storage:",
                round(total_bytes / 1024**2, 2),
                "MiB"
            )

            if apply:

                if missing or invalid:

                    db.rollback()

                    print(
                        "\nMIGRATION CANCELLED: "
                        "Resolve missing or invalid photographs first."
                    )

                    raise SystemExit(1)

                db.commit()

                print(
                    "\nSCAN PHOTO MIGRATION PASSED"
                )

            else:

                db.rollback()

                print(
                    "\nAUDIT COMPLETED"
                )

                print(
                    "No photographs were inserted."
                )

            print(
                "Original files deleted: NONE"
            )

        except BaseException:

            db.rollback()
            raise


# ===================================================
# COMMAND LINE ENTRY POINT
# ===================================================


if __name__ == "__main__":

    parser = argparse.ArgumentParser(
        description="LutoReco scan photograph migration"
    )

    parser.add_argument(
        "--apply",
        action="store_true",
        help="Store existing photographs in PostgreSQL"
    )

    arguments = parser.parse_args()

    migrate_existing_photos(
        apply=arguments.apply
    )