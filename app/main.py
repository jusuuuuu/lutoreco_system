import hashlib
import os
from threading import Lock
import hmac
import re
import secrets
import traceback
import uuid
from pathlib import Path
from typing import Annotated, List, Literal, Optional

from dotenv import load_dotenv
from fastapi import Depends, FastAPI, File, Form, HTTPException, UploadFile
from .production_security import configure_production
from fastapi.openapi.utils import get_openapi
from pydantic import BaseModel, Field, TypeAdapter, ValidationError
from PIL import Image, UnidentifiedImageError
from sqlalchemy import func, or_, text
from sqlalchemy.orm import Session
from fastapi.responses import Response as ScanPhotoResponse
from .scan_storage import ScanPhotoError, save_scan_photo

from . import models, recommender, registration_security as security
from .database import get_db
from . import admin_security, profile_security, saved_activity
from .mobile_captcha import router as mobile_captcha_router
from .password_reset import router as password_reset_router
from .session_activity import router as session_activity_router
from .schemas import DishResultOut, RecommendRequest

load_dotenv()

app = FastAPI(title="LutoReco API")
app.include_router(admin_security.router)
app.include_router(profile_security.router)
app.include_router(saved_activity.router)
app.include_router(mobile_captcha_router)
app.include_router(password_reset_router)
app.include_router(session_activity_router)

configure_production(app)

MODEL_PATH = Path(__file__).resolve().parent.parent / "models" / "best.pt"

_server_model = None
_server_model_lock = Lock()


def _server_yolo_enabled():
    return os.getenv(
        "SERVER_YOLO_ENABLED", "true"
    ).strip().lower() in {
        "1", "true", "yes", "on"
    }


def _predict_desktop_photo(path):
    global _server_model

    if not _server_yolo_enabled():
        raise HTTPException(
            503,
            "Server-side image detection is disabled."
        )

    with _server_model_lock:

        if _server_model is None:
            from ultralytics import YOLO

            _server_model = YOLO(str(MODEL_PATH))

        return [
            (
                str(result.names[int(box.cls[0])]),
                float(box.conf[0])
            )
            for result in _server_model(
                str(path),
                imgsz=416,
                conf=0.40,
                iou=0.70,
                rect=False,
                agnostic_nms=False,
                max_det=300
            )
            for box in result.boxes
        ]


@app.get("/health")
def health_check():
    return {"status": "ok"}


@app.get("/api/scan/photos/{history_id}")
def get_scan_photo(
    history_id: int,
    identity=Depends(profile_security.require_profile),
    db: Session = Depends(get_db),
):
    account, _ = identity
    uid = account["user_id"]

    if history_id <= 0:
        raise HTTPException(
            status_code=404,
            detail="Photograph not found."
        )

    photograph = db.execute(
        text("""
            SELECT p.image_bytes
            FROM lutoreco.scan_photo p
            JOIN lutoreco.history h
                ON h.history_id = p.history_id
            WHERE h.history_id = :history_id
              AND h.user_id = :user_id
        """),
        {
            "history_id": history_id,
            "user_id": uid
        }
    ).scalar_one_or_none()

    # Return the same response for unavailable photos
    # and photos owned by another account.
    if photograph is None:
        raise HTTPException(
            status_code=404,
            detail="Photograph not found."
        )

    return ScanPhotoResponse(
        content=bytes(photograph),
        media_type="image/jpeg",
        headers={
            "Cache-Control": "private, no-store",
            "X-Content-Type-Options": "nosniff",
        }
    )


@app.post("/api/recommendations", response_model=list[DishResultOut])
def recommend(body: RecommendRequest, db: Session = Depends(get_db)):
    if body.history_id is not None:
        raise HTTPException(
            400,
            "Use the authenticated scan recommendation endpoint."
        )

    return recommender.recommend(db, body.ingredients)


class ScanRecommendRequest(RecommendRequest):
    history_ids: list[int] = Field(
        min_length=1,
        max_length=10
    )


@app.post(
    "/api/scan/recommendations",
    response_model=list[DishResultOut]
)
def recommend_and_save(
    body: ScanRecommendRequest,
    identity=Depends(profile_security.require_profile),
    db: Session = Depends(get_db),
):
    account, _ = identity
    uid = account["user_id"]

    history_ids = sorted(set(body.history_ids))

    if any(hid <= 0 for hid in history_ids):
        raise HTTPException(400, "Invalid history ID.")

    histories = (
        db.query(models.History.history_id)
        .filter(
            models.History.history_id.in_(history_ids),
            models.History.user_id == uid
        )
        .order_by(models.History.history_id)
        .with_for_update()
        .all()
    )

    if len(histories) != len(history_ids):
        raise HTTPException(
            403,
            "Scan history is unavailable for this account."
        )

    results = recommender.recommend(
        db,
        body.ingredients
    )

    # Replace previous recommendations for these
    # scan records instead of creating duplicates.
    db.query(models.Recommendation).filter(
        models.Recommendation.history_id.in_(history_ids)
    ).delete(synchronize_session=False)

    for history_id in history_ids:
        for result in results:
            db.add(
                models.Recommendation(
                    history_id=history_id,
                    dish_id=result.dish.id,
                    match_score=round(
                        result.score * 100,
                        2
                    )
                )
            )

    db.commit()

    return results


MAX_PHOTOS = 10
ALLOWED_TYPES = {
    "image/jpeg",
    "image/png",
    "image/webp",
    "application/octet-stream",
}
ALLOWED_EXTS = {".jpg", ".jpeg", ".png", ".webp"}

YOLO_TO_DB_NAME = {
    "bangus": "milkfish",
    "jackfruit": "unripe jackfruit",
    "table salt": "salt",
    "oil": "cooking oil",
    "beans": "mung beans",
    "talong": "eggplant",
    "sitaw": "string beans",
    "kamatis": "tomato",
    "sibuyas": "onion",
    "bawang": "garlic",
    "patatas": "potato",
    "karot": "carrot",
    "kalabasa": "squash",
    "manok": "chicken",
    "baboy": "pork",
    "baka": "beef",
    "hipon": "shrimp",
    "itlog": "egg",
    "luya": "ginger",
    "repolyo": "cabbage",
    "sili": "chili",
    "kalamansi": "calamansi",
    "tokwa": "tofu",
    "mais": "corn",
    "monggo": "mung beans",
    "munggo": "mung beans",
    "pusit": "squid",
    "puso ng saging": "banana blossom",
    "chayote": "sayote",
}


class MobileDetection(BaseModel):
    ingredient: Literal[
        "chicken", "pork", "beef", "milkfish", "tilapia",
        "shrimp", "egg", "eggplant", "sayote", "mung beans"
    ]
    confidence: float = Field(strict=True, gt=0.40, le=1.0, allow_inf_nan=False)


@app.post("/api/scan")
def scan_photos(
    files: Annotated[List[UploadFile], File(description="Upload ingredient photos")],
    mobile_detections: Annotated[Optional[str], Form(max_length=20000)] = None,
    user_id: Optional[int] = None,
    identity=Depends(profile_security.require_profile),
    db: Session = Depends(get_db),
):
    account, _ = identity
    uid = account["user_id"]
    if user_id is not None and user_id != uid:
        raise HTTPException(403, "You cannot scan for another account.")
    if not 1 <= len(files) <= MAX_PHOTOS:
        raise HTTPException(400, f"Upload 1 to {MAX_PHOTOS} photos.")

    mobile = None
    if mobile_detections is not None:
        try:
            mobile = TypeAdapter(list[list[MobileDetection]]).validate_json(mobile_detections)
        except ValidationError:
            raise HTTPException(400, "Invalid mobile detection data.")
        if len(mobile) != len(files) or any(len(row) > 10 for row in mobile):
            raise HTTPException(400, "Detections must match the uploaded photos.")

    if mobile is None and not _server_yolo_enabled():
        raise HTTPException(
            503,
            "Server-side detection is disabled. Use Android detection."
        )

    for f in files:
        ext = Path(f.filename or "").suffix.lower()
        if f.content_type not in ALLOWED_TYPES or ext not in ALLOWED_EXTS:
            raise HTTPException(400, "Choose a JPG, PNG or WEBP image.")

    Path("uploads").mkdir(exist_ok=True)
    created = []
    best = {}
    photos = []
    try:
        for index, f in enumerate(files):
            ext = Path(f.filename or "").suffix.lower()
            path = Path("uploads") / f"{uuid.uuid4().hex}{ext}"
            created.append(path)
            size = 0
            with path.open("wb") as buffer:
                while chunk := f.file.read(1024 * 1024):
                    size += len(chunk)
                    if size > 25 * 1024 * 1024:
                        raise HTTPException(413, "Each photo must be at most 25 MB.")
                    buffer.write(chunk)
            if not size:
                raise HTTPException(400, "An uploaded photo is empty.")

            try:
                with Image.open(path) as image:
                    if image.format not in {"JPEG", "PNG", "WEBP"}:
                        raise HTTPException(400, "Unsupported image format.")
                    if image.width * image.height > 50_000_000:
                        raise HTTPException(400, "Photo resolution is too large.")
                    image.verify()
            except (UnidentifiedImageError, OSError, ValueError, Image.DecompressionBombError):
                raise HTTPException(400, "Invalid image file.")

            found = {}
            if mobile is not None:
                for detection in mobile[index]:
                    name = detection.ingredient
                    found[name] = max(detection.confidence, found.get(name, 0.0))
            else:
                for label, confidence in _predict_desktop_photo(path):
                    raw_name = (
                        label.replace("_", " ").replace("-", " ")
                        .strip().lower()
                    )
                    name = YOLO_TO_DB_NAME.get(raw_name, raw_name)
                    found[name] = max(confidence, found.get(name, 0.0))

            history = models.History(user_id=uid, scan_image=path.as_posix())
            db.add(history)
            db.flush()

            # Archive the photograph using the same
            # transaction as the scan history.
            try:
                save_scan_photo(
                    db,
                    history.history_id,
                    path
                )
            except ScanPhotoError as error:
                raise HTTPException(
                    status_code=400,
                    detail=str(error)
                ) from error

            for name, conf in found.items():
                ing = db.query(models.Ingredient).filter(
                    func.lower(models.Ingredient.ingredient_name) == name
                ).first()
                if ing:
                    db.add(models.DetectedIngredient(
                        history_id=history.history_id,
                        ingredient_id=ing.ingredient_id,
                        confidence_score=round(conf * 100, 2),
                    ))
                best[name] = max(conf, best.get(name, 0.0))
            photos.append({
                "history_id": history.history_id,
                "filename": f.filename,
                "detections": [
                    {"ingredient": n, "confidence": round(c, 4)}
                    for n, c in found.items()
                ],
            })
        db.commit()
    except Exception as error:
        db.rollback()
        for path in created:
            try:
                path.unlink(missing_ok=True)
            except OSError:
                traceback.print_exc()
        if isinstance(error, HTTPException):
            raise
        traceback.print_exc()
        raise HTTPException(500, "Scan could not be saved.") from error

    else:
        # PostgreSQL now contains the archived photos.
        # Cloud mode no longer needs local originals.
        # Preserve original files in desktop mode.
        if not _server_yolo_enabled():
            for path in created:
                try:
                    path.unlink(missing_ok=True)
                except OSError:
                    traceback.print_exc()

    return {
        "status": "success",
        "ingredients": [
            {"ingredient": n, "confidence": round(c, 4)}
            for n, c in sorted(best.items(), key=lambda x: x[1], reverse=True)
        ],
        "photos": photos,
    }


# ===================================================
# AUTHENTICATION
# ===================================================


class RegisterRequest(BaseModel):
    username: str
    email: str
    password: str
    resume_pending: bool = False


class LoginRequest(BaseModel):
    identifier: str
    password: str
    captcha_token: str = ""
    idle_managed: bool = False


def _hash_password(password: str) -> str:
    from .password_security import hash_password

    return hash_password(password)


def _verify_password(password: str, stored: str) -> bool:
    from .password_security import verify_password

    return verify_password(password, stored)


class ChangePasswordRequest(BaseModel):
    user_id: int
    current_password: str = Field(min_length=1, max_length=1024)
    new_password: str = Field(min_length=1, max_length=64)


def _validate_new_password(password: str) -> None:
    if (
        len(password) < 8
        or len(password) > 64
        or not re.search(r"[A-Z]", password)
        or not re.search(r"[a-z]", password)
        or not re.search(r"[0-9]", password)
        or not re.search(r"[^A-Za-z0-9]", password)
    ):
        raise HTTPException(
            status_code=400,
            detail="Password must be 8–64 chars with uppercase, lowercase, number, and symbol.",
        )


@app.post("/api/auth/register")
def register_user(body: RegisterRequest, db: Session = Depends(get_db)):
    username = body.username.strip()
    email = body.email.strip().lower()
    password = body.password

    if len(username) < 6 or len(username) > 20:
        raise HTTPException(
            status_code=400, detail="Username must be 6–20 characters."
        )
    if not re.match(r"^[^\s@]+@[^\s@]+\.[^\s@]+$", email):
        raise HTTPException(
            status_code=400, detail="Please enter a valid email address."
        )
    _validate_new_password(password)

    if (
        db.query(models.User)
        .filter(func.lower(models.User.email) == email)
        .first()
    ):
        raise HTTPException(
            status_code=400, detail="An account with this email already exists."
        )

    if (
        db.query(models.User)
        .filter(func.lower(models.User.username) == username.lower())
        .first()
    ):
        raise HTTPException(
            status_code=400, detail="This username is already taken."
        )

    return security.send_registration_code(
        db, username, email, _hash_password(password),
        resume_pending=body.resume_pending, password=password,
    )


@app.post("/api/auth/register/resend")
def resend_registration(body: security.ResendRegistrationRequest,
                        db: Session = Depends(get_db)):
    return security.resend_registration_code(db, body)


@app.post("/api/auth/register/verify")
def verify_registration(body: security.VerifyRequest, db: Session = Depends(get_db)):
    return security.verify_registration_code(db, body)


@app.get("/api/auth/captcha-config")
def captcha_config():
    return security.captcha_config()


@app.post("/api/auth/login")
def login_user(body: LoginRequest, db: Session = Depends(get_db)):
    security.verify_captcha(body.captcha_token)
    ident = body.identifier.strip().lower()
    user = (
        db.query(models.User)
        .filter(
            or_(
                func.lower(models.User.email) == ident,
                func.lower(models.User.username) == ident,
            )
        )
        .with_for_update()
        .first()
    )

    if not user or not _verify_password(body.password, user.password):
        raise HTTPException(
            status_code=401,
            detail="Invalid username/email or password. Please create an account first.",
        )

    if user.is_banned:
        raise HTTPException(403, "Your account is banned. Contact the administrator.")

    role = getattr(user, "role", None)
    if not role:
        role = (
            db.execute(
                text("SELECT role FROM lutoreco.users WHERE user_id = :uid"),
                {"uid": user.user_id},
            ).scalar()
            or "user"
        )

    from .password_security import needs_upgrade

    password_upgraded = (
        role in ("admin", "user")
        and needs_upgrade(user.password)
    )

    if password_upgraded:
        user.password = _hash_password(body.password)
        db.flush()

    token = admin_security.issue_admin_token(db, user.user_id, body.idle_managed) if role == "admin" else None
    profile_token, preferred_meals = profile_security.issue_session(db, user.user_id, body.idle_managed) if role == "user" else (None, [])

    if password_upgraded:
        db.commit()

    return {
        "admin_token": token,
        "profile_token": profile_token,
        "preferred_meals": preferred_meals,
        "status": "success",
        "message": "Login successful.",
        "user": {
            "user_id": user.user_id,
            "username": user.username,
            "email": user.email,
            "role": role,
        },
    }


@app.post("/api/auth/change-password")
def change_password(
    body: ChangePasswordRequest,
    identity=Depends(profile_security.require_profile),
    db: Session = Depends(get_db),
):
    account, token = identity
    uid = account["user_id"]

    # Never authorize password changes using
    # the client-supplied user ID alone.
    if body.user_id != uid:
        raise HTTPException(
            403,
            "You cannot change another account's password."
        )

    if account["locked"]:
        raise HTTPException(
            429,
            "Too many incorrect passwords. Try again in 15 minutes."
        )

    _validate_new_password(body.new_password)

    if not _verify_password(
        body.current_password,
        account["password"]
    ):
        count = (
            1 if account["lock_expired"]
            else account["failed_attempts"] + 1
        )

        db.execute(
            text("""
                UPDATE lutoreco.profile_session
                SET failed_attempts = :count,
                    locked_until = CASE
                        WHEN :count >= 5
                        THEN now() + interval '15 minutes'
                        ELSE NULL
                    END
                WHERE token_digest = :token
            """),
            {
                "count": count,
                "token": token
            }
        )

        db.commit()

        if count >= 5:
            raise HTTPException(
                429,
                "Too many incorrect passwords. Try again in 15 minutes."
            )

        raise HTTPException(
            401,
            "Current password is incorrect."
        )

    # Reset the shared password verification counter.
    db.execute(
        text("""
            UPDATE lutoreco.profile_session
            SET failed_attempts = 0,
                locked_until = NULL
            WHERE token_digest = :token
        """),
        {"token": token}
    )

    if body.current_password == body.new_password:
        db.commit()

        raise HTTPException(
            400,
            "New password must be different from your current password."
        )

    new_hash = _hash_password(body.new_password)

    db.execute(
        text("""
            UPDATE lutoreco.users
            SET password = :password
            WHERE user_id = :uid
        """),
        {
            "password": new_hash,
            "uid": uid
        }
    )

    # Keep the current authenticated session active.
    # Revoke all other sessions for this account.
    db.execute(
        text("""
            DELETE FROM lutoreco.profile_session
            WHERE user_id = :uid
              AND token_digest <> :token
        """),
        {
            "uid": uid,
            "token": token
        }
    )

    db.commit()

    return {
        "status": "success",
        "message": "Password changed successfully."
    }


@app.post("/api/auth/logout")
def logout_user(credentials = Depends(admin_security.bearer), db: Session = Depends(get_db)):
    profile_security.revoke_session(db, credentials)
    admin_security.revoke_token(db, credentials)
    return {"status": "success", "message": "User logged out successfully."}


# ===================================================
# ADMIN ENDPOINTS (POSTGRESQL)
# ===================================================


class AdminRecipeIn(BaseModel):
    dish_name: str
    category: str = "Main dish"
    main_ingredient: Optional[str] = None
    description: str = ""
    instructions: Optional[str] = None
    servings: Optional[int] = 4
    ingredients_raw: Optional[list[str]] = None
    image_base64: Optional[str] = None


class AdminIngredientIn(BaseModel):
    ingredient_name: str
    category: Optional[str] = "General"


@app.get("/api/admin/overview", dependencies=[Depends(admin_security.require_admin)])
def admin_overview(db: Session = Depends(get_db)):
    recipe_count = (
        db.execute(text("SELECT COUNT(*) FROM lutoreco.filipino_dish")).scalar() or 0
    )
    ingredient_count = (
        db.execute(text("SELECT COUNT(*) FROM lutoreco.ingredient")).scalar() or 0
    )
    user_count = (
        db.execute(text("SELECT COUNT(*) FROM lutoreco.users")).scalar() or 0
    )

    recent_dishes = db.execute(
        text(
            """
            SELECT dish_id, dish_name, COALESCE(category, 'Uncategorized') AS category,
                   COALESCE(description, '') AS description
            FROM lutoreco.filipino_dish
            ORDER BY dish_id DESC
            LIMIT 5
            """
        )
    ).mappings().all()

    recent_scans = db.execute(
        text(
            """
            SELECT h.history_id, u.username,
                   COALESCE(
                       STRING_AGG(i.ingredient_name, ', ' ORDER BY i.ingredient_name),
                       'No matched ingredients'
                   ) AS items
            FROM lutoreco.history h
            JOIN lutoreco.users u ON u.user_id = h.user_id
            LEFT JOIN lutoreco.detected_ingredient di ON di.history_id = h.history_id
            LEFT JOIN lutoreco.ingredient i ON i.ingredient_id = di.ingredient_id
            GROUP BY h.history_id, u.username
            ORDER BY h.history_id DESC
            LIMIT 5
            """
        )
    ).mappings().all()

    return {
        "counts": {
            "recipes": recipe_count,
            "ingredients": ingredient_count,
            "substitutions": 0,
            "users": user_count,
        },
        "recent_recipes": [dict(r) for r in recent_dishes],
        "recent_activity": [dict(s) for s in recent_scans],
    }


@app.get("/api/admin/recipes", dependencies=[Depends(admin_security.require_admin)])
def admin_list_recipes(db: Session = Depends(get_db)):
    rows = db.execute(text('''SELECT d.dish_id,d.dish_name,
        COALESCE(d.category,'Main dish') AS category,
        COALESCE(d.main_ingredient,'') AS main_ingredient,
        COALESCE(d.description,'') AS description,d.image_url,d.ingredients_raw,
        p.servings,COALESCE(p.instructions,'') AS instructions
        FROM lutoreco.filipino_dish d LEFT JOIN lutoreco.procedure p ON p.dish_id=d.dish_id
        ORDER BY d.dish_name ASC''')).mappings().all()
    return [dict(r) for r in rows]


def _admin_recipe_values(body: AdminRecipeIn, db: Session):
    name = body.dish_name.strip()
    category = body.category.strip()
    main = (body.main_ingredient or '').strip().lower()
    ingredients = [i.strip() for i in (body.ingredients_raw or []) if i.strip()]
    instructions = (body.instructions or '').strip()
    if not name or len(name)>150 or not category or len(category)>50 or not main or len(main)>100:
        raise HTTPException(400, 'Provide a valid dish name, category and main ingredient.')
    if not ingredients or len(ingredients)>100 or any(len(i)>300 for i in ingredients) or not instructions or len(instructions)>30000:
        raise HTTPException(400,'Provide ingredients and cooking instructions.')
    ing = db.query(models.Ingredient).filter(func.lower(models.Ingredient.ingredient_name)==main).first()
    if not ing:
        raise HTTPException(400,'Main ingredient must be in the existing ingredient library.')
    return name,category,main,ingredients,instructions,ing.ingredient_id


@app.post("/api/admin/recipes", dependencies=[Depends(admin_security.require_admin)])
def admin_create_recipe(body: AdminRecipeIn, db: Session = Depends(get_db)):
    name,category,main,ingredients,instructions,ing_id = _admin_recipe_values(body,db)
    if db.query(models.Dish).filter(func.lower(models.Dish.dish_name)==name.lower()).first():
        raise HTTPException(400,'A dish with this name already exists.')
    path = admin_security.save_image(db,body.image_base64)
    dish = models.Dish(dish_name=name,category=category,main_ingredient=main,
                       description=body.description.strip(),ingredients_raw=ingredients,image_url=path)
    db.add(dish); db.flush()
    proc = models.Procedure(dish_id=dish.dish_id,servings=body.servings or 4,instructions=instructions)
    db.add(proc); db.flush()
    db.add(models.ProcedureIngredient(recipe_id=proc.recipe_id,ingredient_id=ing_id,quantity=1))
    dish_id=dish.dish_id
    db.commit()
    return {'status':'success','dish_id':dish_id}


@app.put("/api/admin/recipes/{dish_id}", dependencies=[Depends(admin_security.require_admin)])
def admin_update_recipe(dish_id: int, body: AdminRecipeIn, db: Session = Depends(get_db)):
    dish = db.query(models.Dish).filter_by(dish_id=dish_id).with_for_update().first()
    if not dish:
        raise HTTPException(404,'Dish not found.')
    name,category,main,ingredients,instructions,ing_id = _admin_recipe_values(body,db)
    if db.query(models.Dish).filter(func.lower(models.Dish.dish_name)==name.lower(),models.Dish.dish_id!=dish_id).first():
        raise HTTPException(400,'A dish with this name already exists.')
    old_path=dish.image_url
    changed_main=(dish.main_ingredient or '').lower()!=main
    dish.dish_name=name; dish.category=category; dish.main_ingredient=main
    dish.description=body.description.strip(); dish.ingredients_raw=ingredients
    if body.image_base64 is not None:
        dish.image_url=admin_security.save_image(db,body.image_base64)
    proc=db.query(models.Procedure).filter_by(dish_id=dish_id).first()
    if not proc:
        proc=models.Procedure(dish_id=dish_id,servings=body.servings or 4)
        db.add(proc); db.flush(); changed_main=True
    proc.instructions=instructions
    if changed_main:
        db.query(models.ProcedureIngredient).filter_by(recipe_id=proc.recipe_id).delete(synchronize_session=False)
        db.add(models.ProcedureIngredient(recipe_id=proc.recipe_id,ingredient_id=ing_id,quantity=1))
    elif not db.query(models.ProcedureIngredient).filter_by(recipe_id=proc.recipe_id,ingredient_id=ing_id).first():
        db.add(models.ProcedureIngredient(recipe_id=proc.recipe_id,ingredient_id=ing_id,quantity=1))
    db.flush()
    if body.image_base64 is not None:
        admin_security.remove_image(db,old_path)
    db.commit()
    return {'status':'success'}


@app.delete("/api/admin/recipes/{dish_id}", dependencies=[Depends(admin_security.require_admin)])
def admin_delete_recipe(dish_id: int, db: Session = Depends(get_db)):
    dish=db.query(models.Dish).filter_by(dish_id=dish_id).with_for_update().first()
    if not dish:
        raise HTTPException(404,'Dish not found.')
    old_path=dish.image_url
    db.execute(text('DELETE FROM lutoreco.recommendation WHERE dish_id=:did'),{'did':dish_id})
    db.execute(text('DELETE FROM lutoreco.procedure_ingredient WHERE recipe_id IN (SELECT recipe_id FROM lutoreco.procedure WHERE dish_id=:did)'),{'did':dish_id})
    db.execute(text('DELETE FROM lutoreco.procedure WHERE dish_id=:did'),{'did':dish_id})
    db.execute(text('DELETE FROM lutoreco.filipino_dish WHERE dish_id=:did'),{'did':dish_id})
    admin_security.remove_image(db,old_path)
    db.commit()
    return {'status':'success'}


@app.get("/api/admin/ingredients", dependencies=[Depends(admin_security.require_admin)])
def admin_list_ingredients(db: Session = Depends(get_db)):
    rows = db.execute(
        text(
            """
            SELECT ingredient_id, ingredient_name,
                   COALESCE(category, 'General') AS category
            FROM lutoreco.ingredient
            ORDER BY ingredient_name ASC
            """
        )
    ).mappings().all()
    return [dict(r) for r in rows]


@app.post("/api/admin/ingredients", dependencies=[Depends(admin_security.require_admin)])
def admin_create_ingredient(body: AdminIngredientIn, db: Session = Depends(get_db)):
    name = body.ingredient_name.strip().lower()
    if not name:
        raise HTTPException(status_code=400, detail="Ingredient name is required.")

    exists = db.execute(
        text(
            "SELECT 1 FROM lutoreco.ingredient WHERE LOWER(ingredient_name) = :name"
        ),
        {"name": name},
    ).first()
    if exists:
        raise HTTPException(status_code=400, detail="Ingredient already exists.")

    ing_id = db.execute(
        text(
            """
            INSERT INTO lutoreco.ingredient (ingredient_name, category)
            VALUES (:name, :cat)
            RETURNING ingredient_id
            """
        ),
        {"name": name, "cat": (body.category or "General").strip()},
    ).scalar()
    db.commit()
    return {"status": "success", "ingredient_id": ing_id}


@app.delete("/api/admin/ingredients/{ingredient_id}", dependencies=[Depends(admin_security.require_admin)])
def admin_delete_ingredient(ingredient_id: int, db: Session = Depends(get_db)):
    in_recipe = db.execute(
        text(
            "SELECT 1 FROM lutoreco.procedure_ingredient WHERE ingredient_id = :iid LIMIT 1"
        ),
        {"iid": ingredient_id},
    ).first()
    if in_recipe:
        raise HTTPException(
            status_code=400,
            detail="Cannot delete: this ingredient is used in existing recipes.",
        )

    db.execute(
        text("DELETE FROM lutoreco.detected_ingredient WHERE ingredient_id = :iid"),
        {"iid": ingredient_id},
    )
    deleted = db.execute(
        text("DELETE FROM lutoreco.ingredient WHERE ingredient_id = :iid"),
        {"iid": ingredient_id},
    ).rowcount
    db.commit()
    if not deleted:
        raise HTTPException(status_code=404, detail="Ingredient not found.")
    return {"status": "success"}


@app.get("/api/admin/users", dependencies=[Depends(admin_security.require_admin)])
def admin_list_users(db: Session = Depends(get_db)):
    rows = db.execute(
        text(
            """
            SELECT u.user_id,
                   u.username,
                   u.email,
                   COALESCE(u.role, 'user') AS role,
                   u.is_banned,
                   COUNT(h.history_id) AS scan_count
            FROM lutoreco.users u
            LEFT JOIN lutoreco.history h ON h.user_id = u.user_id
            GROUP BY u.user_id, u.username, u.email, u.role, u.is_banned
            ORDER BY u.user_id ASC
            """
        )
    ).mappings().all()
    return [dict(r) for r in rows]


@app.get("/api/admin/reports", dependencies=[Depends(admin_security.require_admin)])
def admin_reports(db: Session = Depends(get_db)):
    total_scans = (
        db.execute(text("SELECT COUNT(*) FROM lutoreco.history")).scalar() or 0
    )
    dishes_by_category = db.execute(
        text(
            """
            SELECT COALESCE(category, 'Uncategorized') AS category,
                   COUNT(*) AS total
            FROM lutoreco.filipino_dish
            GROUP BY category
            ORDER BY total DESC
            """
        )
    ).mappings().all()

    top_ingredients = db.execute(
        text(
            """
            SELECT i.ingredient_name, COUNT(*) AS detections
            FROM lutoreco.detected_ingredient di
            JOIN lutoreco.ingredient i ON i.ingredient_id = di.ingredient_id
            GROUP BY i.ingredient_name
            ORDER BY detections DESC
            LIMIT 8
            """
        )
    ).mappings().all()

    return {
        "total_scans": total_scans,
        "dishes_by_category": [dict(r) for r in dishes_by_category],
        "top_ingredients": [dict(r) for r in top_ingredients],
    }


def custom_openapi():
    if app.openapi_schema:
        return app.openapi_schema
    openapi_schema = get_openapi(
        title=app.title,
        version=app.version,
        description=app.description,
        routes=app.routes,
    )
    for path_item in openapi_schema.get("paths", {}).values():
        for operation in path_item.values():
            if not isinstance(operation, dict):
                continue
            content = (
                operation.get("requestBody", {})
                .get("content", {})
                .get("multipart/form-data", {})
            )
            schema_ref = content.get("schema", {}).get("$ref")
            if schema_ref:
                schema_name = schema_ref.split("/")[-1]
                props = (
                    openapi_schema.get("components", {})
                    .get("schemas", {})
                    .get(schema_name, {})
                    .get("properties", {})
                )
                for prop in props.values():
                    if (
                        prop.get("type") == "array"
                        and prop.get("items", {}).get("contentMediaType")
                        == "application/octet-stream"
                    ):
                        prop["items"]["format"] = "binary"
    app.openapi_schema = openapi_schema
    return app.openapi_schema


app.openapi = custom_openapi