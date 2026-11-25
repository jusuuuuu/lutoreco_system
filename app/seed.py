"""Loads every dish, ingredient and recipe from seed_data.json into your database.
Automatically matches exact image filenames and extensions in assets/images/dishes/,
and removes dishes and unused secondary ingredients from PostgreSQL.
"""
import json
from pathlib import Path

from sqlalchemy import func

from . import models
from .database import SessionLocal

DATA = json.loads((Path(__file__).parent / "seed_data.json").read_text(encoding="utf-8"))
DISH_ASSETS_DIR = Path(__file__).resolve().parent.parent / "assets" / "images" / "dishes"

DEFAULT_SERVINGS = 4
LEGACY_NAMES = {"chicken tinola": "tinolang manok"}

IMAGE_STEMS = {
    "Arroz Caldo": "arroz_caldo",
    "Beef Batchoy": "beef_batchoy",
    "Beef Kaldereta": "beef_caldereta",
    "Beef Mechado": "beef_mechado",
    "Beef Pares": "beef_pares",
    "Beef Tapa": "beef_tapa",
    "Bicol Express": "bicol_express",
    "Bistek Tagalog": "bistek_tagalog",
    "Bulalo": "bulalo",
    "Chicken Adobo": "chicken_adobo",
    "Chicken Afritada": "chicken_afritada",
    "Filipino Chicken Curry": "chicken_curry",
    "Chicken Inasal": "chicken_inasal",
    "Chicken Sopas": "chicken_sopas",
    "Chicken Tinola": "chicken_tinola",
    "Chicken Tocino": "chicken_tocino",
    "Daing na Bangus": "daing_na_bangus",
    "Express na Tokwa": "express_tokwa",
    "Ginataang Hipon": "ginataang_hipon",
    "Ginataang Kalabasa at Sitaw": "ginataang_kalabasa_at_sitaw",
    "Ginataang Tilapia": "ginataang_pritong_tilapia",
    "Ginataang Puso ng Saging": "ginataang_puso_ng_saging",
    "Ginisang Munggo": "ginisang_munggo",
    "Ginisang Sayote": "ginisang_sayote",
    "Lechon Kawali": "lechon_kawali",
    "Lomi": "lomi",
    "Lugaw at Tokwa": "lugaw_at_tokwa",
    "Lumpiang Shanghai": "lumpiang_shanghai",
    "Bangus Paksiw": "paksiw_na_bangus",
    "Pancit Bihon Guisado": "pancit_bihon_guisado",
    "Pancit Malabon": "pancit_malabon",
    "Pancit Palabok": "pancit_palabok",
    "Pinakbet Tagalog": "pinakbet_tagalog",
    "Pork Adobo": "pork_adobo",
    "Garlic Longganisa": "pork_longganisa",
    "Pork Menudo": "pork_menudo",
    "Pork Sinigang": "pork_sinigang",
    "Pork Sisig": "pork_sisig",
    "Pork Tapa": "pork_tapa",
    "Pork Tocino": "pork_tocino",
    "Relyenong Bangus": "relyenong_bangus",
    "Scrambled Eggs with Tomatoes & Onions": "scrambled_eggs_with_tomatoes",
    "Sinampalukang Manok": "sinampalukang_manok",
    "Sinigang na Hipon": "sinigang_na_hipon",
    "Tokwa’t Baboy": "tokwat_baboy",
    "Tortang Giniling": "tortang_giniling",
    "Tortang Talong": "tortang_talong",
}


def get_disk_images():
    if not DISH_ASSETS_DIR.exists():
        return {}
    return {
        f.stem.lower(): f.name
        for f in DISH_ASSETS_DIR.iterdir()
        if f.is_file()
    }


def find_ingredient(db, name):
    return (
        db.query(models.Ingredient)
        .filter(func.lower(models.Ingredient.ingredient_name) == name.lower())
        .first()
    )


def find_dish(db, name):
    for n in (name, LEGACY_NAMES.get(name.lower())):
        if not n:
            continue
        dish = (
            db.query(models.Dish)
            .filter(func.lower(models.Dish.dish_name) == n.lower())
            .first()
        )
        if dish:
            return dish
    return None


def main():
    db = SessionLocal()
    disk_images = get_disk_images()
    missing_photos = []

    try:
        # 1. Seed the 14 main ingredients
        ids = {}
        for row in DATA["ingredients"]:
            ing = find_ingredient(db, row["name"])
            if not ing:
                ing = models.Ingredient(ingredient_name=row["name"], category=row["category"])
                db.add(ing)
            else:
                ing.category = row["category"]
            db.flush()
            ids[row["name"]] = ing.ingredient_id

        # 2. Seed dishes, main_ingredient, ingredients_raw, and procedures
        valid_names = {d["name"].lower() for d in DATA["dishes"]}
        for d in DATA["dishes"]:
            dish = find_dish(db, d["name"])
            if not dish:
                dish = models.Dish()
                db.add(dish)
            dish.dish_name = d["name"]
            dish.description = d["description"]
            dish.category = d["category"]
            dish.meal_times = d["meal_times"]
            dish.main_ingredient = d["main_ingredient"]
            dish.ingredients_raw = d["ingredients_raw"]

            stem = IMAGE_STEMS.get(d["name"], "").lower()
            actual_filename = disk_images.get(stem)
            if actual_filename:
                dish.image_url = f"assets/images/dishes/{actual_filename}"
            else:
                dish.image_url = None
                missing_photos.append(d["name"])
            db.flush()

            proc = db.query(models.Procedure).filter_by(dish_id=dish.dish_id).first()
            if not proc:
                proc = models.Procedure(dish_id=dish.dish_id, servings=DEFAULT_SERVINGS)
                db.add(proc)
            proc.instructions = "\n".join(d["steps"])
            db.flush()

            db.query(models.ProcedureIngredient).filter_by(recipe_id=proc.recipe_id).delete()
            for name in d["ingredients"]:
                db.add(models.ProcedureIngredient(
                    recipe_id=proc.recipe_id, ingredient_id=ids[name], quantity=1
                ))
            db.flush()

        # 3. Delete dishes from PostgreSQL that were removed from seed_data.json
        for dish in db.query(models.Dish).all():
            if dish.dish_name.lower() not in valid_names:
                db.query(models.Recommendation).filter_by(dish_id=dish.dish_id).delete()
                proc = db.query(models.Procedure).filter_by(dish_id=dish.dish_id).first()
                if proc:
                    db.query(models.ProcedureIngredient).filter_by(recipe_id=proc.recipe_id).delete()
                    db.delete(proc)
                db.delete(dish)
        db.flush()

        # 4. Remove old secondary ingredients no longer in the 14 main ingredients list
        # 4. Remove old secondary ingredients no longer in the 14 main ingredients list
        valid_ing_names = {row["name"].lower() for row in DATA["ingredients"]}
        for ing in db.query(models.Ingredient).all():
            if ing.ingredient_name.lower() not in valid_ing_names:
                used = (
                    db.query(models.ProcedureIngredient).filter_by(ingredient_id=ing.ingredient_id).first()
                    or db.query(models.DetectedIngredient).filter_by(ingredient_id=ing.ingredient_id).first()
                )
                if not used:
                    db.delete(ing)

        db.commit()
        print(f"Seeded {len(DATA['dishes'])} dishes ({len(DATA['dishes']) - len(missing_photos)} with photos).")
        if missing_photos:
            print("Dishes without image files yet:", ", ".join(missing_photos))
    finally:
        db.close()


if __name__ == "__main__":
    main()