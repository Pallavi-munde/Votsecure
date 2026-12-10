import os

from sqlalchemy import create_engine, text
from sqlalchemy.engine import Engine


def get_database_url() -> str:
    return os.getenv(
        "DATABASE_URL",
        "postgresql+psycopg://votesecure:dev_password_change_me@localhost:5432/votesecure",
    )


engine: Engine = create_engine(get_database_url(), pool_pre_ping=True)


def database_is_available() -> bool:
    with engine.connect() as connection:
        connection.execute(text("SELECT 1"))
    return True
