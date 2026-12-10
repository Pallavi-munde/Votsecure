from contextlib import asynccontextmanager

from fastapi import FastAPI, HTTPException
from sqlalchemy.exc import SQLAlchemyError

from app.auth import router as auth_router
from app.db import database_is_available, engine
from app.models import Base


@asynccontextmanager
async def lifespan(app: FastAPI):
    # For this learning prototype, create missing tables at startup.
    # Use Alembic migrations before any production deployment.
    Base.metadata.create_all(bind=engine)
    yield


app = FastAPI(
    title="VoteSecure API",
    description="Backend API for the VoteSecure academic prototype.",
    version="0.2.0",
    lifespan=lifespan,
)
app.include_router(auth_router)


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
