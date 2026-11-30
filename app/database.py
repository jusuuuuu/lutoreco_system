import os
from sqlalchemy import create_engine
from sqlalchemy.ext.declarative import declarative_base
from sqlalchemy.orm import sessionmaker
from dotenv import load_dotenv

load_dotenv()

DATABASE_URL = os.getenv("DATABASE_URL")

if not DATABASE_URL:
    raise ValueError("DATABASE_URL environment variable is not set in .env!")

production = (
    os.getenv("APP_ENV", "development")
    .strip().lower() == "production"
)

pool_options = (
    {
        "pool_size": 3,
        "max_overflow": 2,
        "pool_timeout": 15,
    }
    if production else {}
)

engine = create_engine(
    DATABASE_URL,
    pool_pre_ping=True,
    **pool_options
)
SessionLocal = sessionmaker(autocommit=False, autoflush=False, bind=engine)
Base = declarative_base()

def get_db():
    db = SessionLocal()
    try:
        yield db
    finally:
        db.close()

