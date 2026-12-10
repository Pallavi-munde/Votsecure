from fastapi import FastAPI, HTTPException
from sqlalchemy.exc import SQLAlchemyError

from app.db import database_is_available

app = FastAPI(
    title="VoteSecure API",
    description="Backend API for the VoteSecure academic prototype.",
    version="0.1.0",
)


@app.get("/", tags=["system"])
def root() -> dict[str, str]:
    return {"name": "VoteSecure API", "status": "running"}


@app.get("/health", tags=["system"])
def health() -> dict[str, str]:
    return {"status": "ok"}


@app.get("/health/database", tags=["system"])
def database_health() -> dict[str, str]:
    try:
        database_is_available()
        return {"status": "ok", "database": "connected"}
    except SQLAlchemyError as exc:
        raise HTTPException(
            status_code=503,
            detail="Database is unavailable. Check DATABASE_URL and PostgreSQL.",
        ) from exc
