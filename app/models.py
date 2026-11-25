from sqlalchemy import (
    Column, Integer, SmallInteger, String, Text, Numeric, ForeignKey, JSON, Boolean
)
from sqlalchemy.dialects.postgresql import ARRAY
from sqlalchemy.orm import relationship
from .database import Base

SCHEMA = {"schema": "lutoreco"}


class User(Base):
    __tablename__ = "users"
    __table_args__ = {"schema": "lutoreco"}

    user_id = Column(Integer, primary_key=True, index=True)
    username = Column(String(100), nullable=False)
    email = Column(String(255), nullable=False, unique=True)
    password = Column(String(255), nullable=False)
    role = Column(String(20), nullable=False, default="user")
    is_banned = Column(Boolean, nullable=False, default=False)


class Ingredient(Base):
    __tablename__ = "ingredient"
    __table_args__ = SCHEMA

    ingredient_id = Column(Integer, primary_key=True, index=True)
    ingredient_name = Column(String(100), nullable=False)
    category = Column(String(50))


class Dish(Base):
    __tablename__ = "filipino_dish"
    __table_args__ = SCHEMA

    dish_id = Column(Integer, primary_key=True, index=True)
    dish_name = Column(String(150), nullable=False)
    description = Column(Text)
    category = Column(String(50))
    image_url = Column(String(255))
    main_ingredient = Column(String(100), nullable=True)
    ingredients_raw = Column(JSON, nullable=True)
    meal_times = Column(ARRAY(String))  # e.g. {Breakfast,Lunch}

    procedure = relationship("Procedure", back_populates="dish", uselist=False)


class Procedure(Base):
    __tablename__ = "procedure"
    __table_args__ = SCHEMA

    recipe_id = Column(Integer, primary_key=True, index=True)
    dish_id = Column(Integer, ForeignKey("lutoreco.filipino_dish.dish_id"), nullable=False)
    servings = Column(SmallInteger)
    instructions = Column(Text)  # one step per line

    dish = relationship("Dish", back_populates="procedure")
    ingredients = relationship(
        "Ingredient",
        secondary="lutoreco.procedure_ingredient",
        viewonly=True,
    )


class ProcedureIngredient(Base):
    __tablename__ = "procedure_ingredient"
    __table_args__ = SCHEMA

    recipe_ingredient_id = Column(Integer, primary_key=True)
    recipe_id = Column(Integer, ForeignKey("lutoreco.procedure.recipe_id"), nullable=False)
    ingredient_id = Column(Integer, ForeignKey("lutoreco.ingredient.ingredient_id"), nullable=False)
    quantity = Column(Integer)


class History(Base):
    __tablename__ = "history"
    __table_args__ = SCHEMA

    history_id = Column(Integer, primary_key=True, index=True)
    user_id = Column(Integer, nullable=False)
    scan_image = Column(String(255), nullable=False)


class DetectedIngredient(Base):
    __tablename__ = "detected_ingredient"
    __table_args__ = SCHEMA

    detected_ingredient_id = Column(Integer, primary_key=True, index=True)
    history_id = Column(Integer, ForeignKey("lutoreco.history.history_id"), nullable=False)
    ingredient_id = Column(Integer, ForeignKey("lutoreco.ingredient.ingredient_id"), nullable=False)
    confidence_score = Column(Numeric(5, 2), nullable=False)


class Recommendation(Base):
    __tablename__ = "recommendation"
    __table_args__ = SCHEMA

    recommendation_id = Column(Integer, primary_key=True, index=True)
    history_id = Column(Integer, ForeignKey("lutoreco.history.history_id"), nullable=False)
    dish_id = Column(Integer, ForeignKey("lutoreco.filipino_dish.dish_id"), nullable=False)
    match_score = Column(Numeric(5, 2), nullable=False)