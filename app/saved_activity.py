"""Account-scoped saved recipes and visible scan history."""

from datetime import datetime

from fastapi import APIRouter, Depends, HTTPException
from pydantic import BaseModel
from sqlalchemy import text
from sqlalchemy.orm import Session, selectinload

from . import models
from .database import get_db
from .profile_security import require_profile
from .schemas import DishOut, DishResultOut


router = APIRouter(
    prefix="/api/profile",
    tags=["Saved activity"]
)


# ==================================================
# FAVORITES
# ==================================================

def _favorites(db: Session, uid: int):

    ids = db.execute(
        text("""
            SELECT dish_id
            FROM lutoreco.favorite_dish
            WHERE user_id = :uid
            ORDER BY saved_at DESC, dish_id DESC
        """),
        {"uid": uid}
    ).scalars().all()

    if not ids:
        return []

    dishes = (
        db.query(models.Dish)
        .options(
            selectinload(models.Dish.procedure)
            .selectinload(models.Procedure.ingredients)
        )
        .filter(models.Dish.dish_id.in_(ids))
        .all()
    )

    by_id = {
        dish.dish_id: dish
        for dish in dishes
    }

    results = []

    for dish_id in ids:

        dish = by_id.get(dish_id)

        if dish is None:
            continue

        proc = dish.procedure

        tracked = (
            [
                item.ingredient_name
                for item in proc.ingredients
            ]
            if proc and proc.ingredients
            else (
                [dish.main_ingredient]
                if dish.main_ingredient
                else []
            )
        )

        steps = (
            [
                step.strip()
                for step in (
                    proc.instructions or ""
                ).splitlines()
                if step.strip()
            ]
            if proc
            else []
        )

        results.append(
            DishResultOut(
                dish=DishOut(
                    id=dish.dish_id,
                    name=dish.dish_name,
                    description=dish.description,
                    category=dish.category,
                    main_ingredient=dish.main_ingredient,
                    meal_times=dish.meal_times or [],
                    image_url=dish.image_url,
                    ingredients=tracked,
                    ingredients_raw=dish.ingredients_raw or [],
                    steps=steps,
                ),

                # Favorites do not represent a current
                # ingredient-matching calculation.
                score=0.0,
                missing=[],
            )
        )

    return results


@router.get(
    "/favorites",
    response_model=list[DishResultOut]
)
def get_favorites(
    identity=Depends(require_profile),
    db: Session=Depends(get_db),
):

    account, _ = identity

    return _favorites(
        db,
        account["user_id"]
    )


@router.put(
    "/favorites/{dish_id}",
    response_model=list[DishResultOut]
)
def save_favorite(
    dish_id: int,
    identity=Depends(require_profile),
    db: Session=Depends(get_db),
):

    account, _ = identity
    uid = account["user_id"]

    exists = db.execute(
        text("""
            SELECT dish_id
            FROM lutoreco.filipino_dish
            WHERE dish_id = :did
            FOR KEY SHARE
        """),
        {"did": dish_id}
    ).scalar_one_or_none()

    if exists is None:
        raise HTTPException(
            404,
            "Dish not found."
        )

    db.execute(
        text("""
            INSERT INTO lutoreco.favorite_dish (
                user_id,
                dish_id
            )
            VALUES (:uid, :did)
            ON CONFLICT (user_id, dish_id)
            DO NOTHING
        """),
        {
            "uid": uid,
            "did": dish_id
        }
    )

    result = _favorites(db, uid)

    db.commit()

    return result


@router.delete(
    "/favorites/{dish_id}",
    response_model=list[DishResultOut]
)
def remove_favorite(
    dish_id: int,
    identity=Depends(require_profile),
    db: Session=Depends(get_db),
):

    account, _ = identity
    uid = account["user_id"]

    db.execute(
        text("""
            DELETE FROM lutoreco.favorite_dish
            WHERE user_id = :uid
              AND dish_id = :did
        """),
        {
            "uid": uid,
            "did": dish_id
        }
    )

    result = _favorites(db, uid)

    db.commit()

    return result


# ==================================================
# SCAN HISTORY
# ==================================================

class HistoryOut(BaseModel):

    history_id: int
    created_at: datetime | None = None

    ingredients: list[str]

    best_dish_name: str | None = None
    best_score: float | None = None


def _history(db: Session, uid: int):

    rows = db.execute(
        text("""
            SELECT
                h.history_id,
                p.created_at,

                ARRAY(
                    SELECT DISTINCT i.ingredient_name

                    FROM lutoreco.detected_ingredient di

                    JOIN lutoreco.ingredient i
                        ON i.ingredient_id = di.ingredient_id

                    WHERE di.history_id = h.history_id

                    ORDER BY i.ingredient_name
                ) AS ingredients,

                best.dish_name AS best_dish_name,

                best.match_score / 100.0 AS best_score

            FROM lutoreco.history h

            LEFT JOIN lutoreco.scan_photo p
                ON p.history_id = h.history_id

            LEFT JOIN LATERAL (
                SELECT
                    d.dish_name,
                    r.match_score

                FROM lutoreco.recommendation r

                JOIN lutoreco.filipino_dish d
                    ON d.dish_id = r.dish_id

                WHERE r.history_id = h.history_id

                ORDER BY
                    r.match_score DESC,
                    r.dish_id ASC

                LIMIT 1

            ) best ON TRUE

            WHERE h.user_id = :uid
              AND NOT h.hidden_from_user

            ORDER BY h.history_id DESC
        """),
        {"uid": uid}
    ).mappings().all()

    return [
        HistoryOut(**dict(row))
        for row in rows
    ]


@router.get(
    "/history",
    response_model=list[HistoryOut]
)
def get_history(
    identity=Depends(require_profile),
    db: Session=Depends(get_db),
):

    account, _ = identity

    return _history(
        db,
        account["user_id"]
    )


@router.delete(
    "/history/{history_id}",
    response_model=list[HistoryOut]
)
def hide_history(
    history_id: int,
    identity=Depends(require_profile),
    db: Session=Depends(get_db),
):

    account, _ = identity
    uid = account["user_id"]

    found = db.execute(
        text("""
            UPDATE lutoreco.history

            SET hidden_from_user = TRUE

            WHERE user_id = :uid
              AND history_id = :hid

            RETURNING history_id
        """),
        {
            "uid": uid,
            "hid": history_id
        }
    ).scalar_one_or_none()

    if found is None:
        raise HTTPException(
            404,
            "Scan not found."
        )

    result = _history(db, uid)

    db.commit()

    return result