from pydantic import BaseModel


class RecommendRequest(BaseModel):
    ingredients: list[str]
    history_id: int | None = None  # pass it to save the results to `recommendation`


class DishOut(BaseModel):
    id: int
    name: str
    description: str | None = None
    category: str | None = None
    main_ingredient: str | None = None
    meal_times: list[str] = []
    image_url: str | None = None
    ingredients: list[str]
    ingredients_raw: list[str] = []
    steps: list[str]


class DishResultOut(BaseModel):
    matched_count: int = 0
    dish: DishOut
    score: float          # 0.0 to 1.0, same as the Flutter UI uses
    missing: list[str]