
import re

from sklearn.feature_extraction.text import TfidfVectorizer
from sklearn.metrics.pairwise import cosine_similarity
from sqlalchemy.orm import Session, selectinload

from . import models
from .schemas import DishOut, DishResultOut
from .ingredient_matching import canonical, matched_ingredients

_ALIASES = {
    "bangus": "milkfish",
    "talong": "eggplant",
    "sitaw": "string beans",
    "kalabasa": "squash",
    "manok": "chicken",
    "baboy": "pork",
    "baka": "beef",
    "hipon": "shrimp",
    "itlog": "egg",
    "tokwa": "tofu",
    "monggo": "mung beans",
    "munggo": "mung beans",
    "puso ng saging": "banana blossom",
    "chayote": "sayote",
}

_STOP_UNITS = {
    "cup", "cups", "tbsp", "tsp", "kg", "g", "ml", "l",
    "clove", "cloves", "head", "thumb", "piece", "pieces",
    "slice", "slices", "can", "packet", "bundle", "bunch",
    "stalk", "stalks", "cob", "cobs", "block", "blocks",
    "slab", "long", "small", "medium", "large", "whole",
    "fresh", "ripe", "thin", "thick", "optional", "for",
    "to", "taste", "and", "or", "with", "in", "of",
}


def _steps(procedure) -> list[str]:
    if not procedure or not procedure.instructions:
        return []
    return [
        s.strip()
        for s in procedure.instructions.splitlines()
        if s.strip()
    ]


def _normalize_term(text: str) -> str:
    cleaned = re.sub(r"\(.*?\)", " ", text.lower())
    cleaned = re.sub(r"[^a-z\s]", " ", cleaned)
    tokens = [
        t for t in cleaned.split()
        if t not in _STOP_UNITS and len(t) > 1
    ]
    phrase = " ".join(tokens).strip()
    return canonical(_ALIASES.get(phrase, phrase))


def _build_dish_document(dish: models.Dish) -> str:
    parts: list[str] = []

    # Weight the primary ingredient 3x.
    if dish.main_ingredient:
        main_clean = _normalize_term(dish.main_ingredient)
        if main_clean:
            parts.extend([main_clean] * 3)

    # Include full recipe ingredients for similarity scoring.
    if dish.ingredients_raw:
        for raw_item in dish.ingredients_raw:
            norm = _normalize_term(str(raw_item))
            if norm:
                parts.append(norm)

    # Fallback to linked procedure ingredients.
    if not parts and dish.procedure and dish.procedure.ingredients:
        for ing in dish.procedure.ingredients:
            parts.append(
                _normalize_term(ing.ingredient_name)
            )

    return " ".join(parts)


def recommend(
    db: Session,
    ingredients: list[str],
    history_id: int | None = None,
):
    cleaned_inputs = sorted(
        set(filter(None, map(canonical, ingredients)))
    )

    if not cleaned_inputs:
        return []

    have = set(cleaned_inputs)

    dishes = (
        db.query(models.Dish)
        .options(
            selectinload(models.Dish.procedure)
            .selectinload(models.Procedure.ingredients)
        )
        .all()
    )

    candidates = []

    for dish in dishes:
        if not dish.procedure:
            continue

        # A dish is eligible only when its designated
        # main ingredient is present in the user's
        # confirmed ingredient list.
        main = canonical(dish.main_ingredient)

        if not main or main not in have:
            continue

        # The main ingredient is authoritative.
        # Secondary ingredients contribute to coverage
        # and ranking, but cannot independently qualify
        # a dish for recommendation.
        matched = (
            matched_ingredients(dish, have)
            | frozenset({main})
        )

        candidates.append((dish, matched))

    if not candidates:
        return []

    corpus = [
        _build_dish_document(dish)
        + " "
        + " ".join(sorted(matched))
        for dish, matched in candidates
    ]

    # Content-Based Filtering via TF-IDF + Cosine Similarity
    vectorizer = TfidfVectorizer(
        ngram_range=(1, 2),
        stop_words="english",
    )

    try:
        tfidf_matrix = vectorizer.fit_transform(corpus)

        query_vector = vectorizer.transform(
            [" ".join(cleaned_inputs)]
        )

        similarities = cosine_similarity(
            query_vector,
            tfidf_matrix,
        ).flatten()

    except ValueError as error:
        if "empty vocabulary" not in str(error):
            raise

        similarities = [0.0] * len(candidates)

    results: list[DishResultOut] = []

    for (dish, matched), raw_sim in zip(
        candidates,
        similarities,
    ):
        raw_score = max(
            0.0,
            min(1.0, float(raw_sim)),
        )

        tracked_names = (
            [
                i.ingredient_name
                for i in dish.procedure.ingredients
            ]
            if dish.procedure and dish.procedure.ingredients
            else (
                [dish.main_ingredient]
                if dish.main_ingredient
                else []
            )
        )

        missing = [
            name
            for name in tracked_names
            if canonical(name) not in matched
        ]

        # Coverage is the primary ranking factor.
        # Cosine similarity ranks within each coverage level.
        # Keep the score in the existing 0.0-1.0 range.
        calibrated_score = round(
            (
                len(matched)
                - 0.5
                + 0.49 * raw_score
            ) / len(have),
            6,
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
                    ingredients=tracked_names,
                    ingredients_raw=dish.ingredients_raw or [],
                    steps=_steps(dish.procedure),
                ),
                score=calibrated_score,
                missing=missing,
                matched_count=len(matched),
            )
        )

    results.sort(
        key=lambda result: (
            -result.matched_count,
            -result.score,
            result.dish.id,
        )
    )

    # Save recommendations to history
    # if history_id is provided.
    if history_id is not None:
        for r in results:
            db.add(
                models.Recommendation(
                    history_id=history_id,
                    dish_id=r.dish.id,
                    match_score=round(r.score * 100, 2),
                )
            )

        db.commit()

    return results
