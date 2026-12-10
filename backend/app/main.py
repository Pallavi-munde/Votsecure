from contextlib import asynccontextmanager

from fastapi import FastAPI, HTTPException
from fastapi.middleware.cors import CORSMiddleware
from sqlalchemy import inspect, text
from sqlalchemy.exc import SQLAlchemyError

from app.auth import router as auth_router
from app.verification import router as verification_router
from app.elections import router as elections_router
from app.voting import router as voting_router
from app.audit import router as audit_router
from app.db import database_is_available, engine
from app.models import Base


@asynccontextmanager
async def lifespan(app: FastAPI):
    # For this learning prototype, create missing tables at startup.
    # Use Alembic migrations before any production deployment.
    Base.metadata.create_all(bind=engine)
    # Lightweight additive migration for databases created before voter-region eligibility.
    columns = {column["name"] for column in inspect(engine).get_columns("voter_verifications")}
    if "region" not in columns:
        with engine.begin() as connection:
            connection.execute(text("ALTER TABLE voter_verifications ADD COLUMN region VARCHAR(120) NOT NULL DEFAULT ''"))
    yield


app = FastAPI(
    title="VoteSecure API",
    description="Backend API for the VoteSecure academic prototype.",
    version="0.2.1",
    lifespan=lifespan,
)

# GitHub Pages site origin plus local development origins.
app.add_middleware(
    CORSMiddleware,
    allow_origins=[
        "https://pallavi-munde.github.io",
        "https://votesecure-frontend-z3gu.onrender.com",
        "http://localhost:3000",
        "http://localhost:5000",
        "http://localhost:8080",
    ],
    allow_credentials=True,
    allow_methods=["GET", "POST", "PUT", "PATCH", "DELETE", "OPTIONS"],
    allow_headers=["Authorization", "Content-Type"],
)

app.include_router(auth_router)
app.include_router(verification_router)
app.include_router(elections_router)
app.include_router(voting_router)
app.include_router(audit_router)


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
