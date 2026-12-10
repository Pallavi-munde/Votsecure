import os
from datetime import datetime, timedelta, timezone

import jwt
from fastapi import APIRouter, Depends, HTTPException, status
from pwdlib import PasswordHash
from sqlalchemy import select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from app.auth_schemas import LoginRequest, RegisterRequest, TokenResponse, VoterResponse
from app.db import get_db
from app.models import VoterAccount

router = APIRouter(prefix="/api/auth", tags=["authentication"])
password_hasher = PasswordHash.recommended()
ALGORITHM = "HS256"
TOKEN_EXPIRE_MINUTES = 30


def create_access_token(voter_id: int) -> str:
    secret = os.getenv("SECRET_KEY", "")
    if len(secret) < 32:
        raise RuntimeError("Set SECRET_KEY to a random value of at least 32 characters.")
    now = datetime.now(timezone.utc)
    payload = {
        "sub": str(voter_id),
        "iat": now,
        "exp": now + timedelta(minutes=TOKEN_EXPIRE_MINUTES),
    }
    return jwt.encode(payload, secret, algorithm=ALGORITHM)


@router.post("/register", response_model=TokenResponse, status_code=status.HTTP_201_CREATED)
def register(payload: RegisterRequest, db: Session = Depends(get_db)):
    email = str(payload.email).strip().lower()
    existing = db.scalar(select(VoterAccount).where(VoterAccount.email == email))
    if existing:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="An account with this email already exists.",
        )

    voter = VoterAccount(
        full_name=payload.full_name.strip(),
        email=email,
        password_hash=password_hasher.hash(payload.password),
    )
    db.add(voter)
    try:
        db.commit()
    except IntegrityError:
        db.rollback()
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="An account with this email already exists.",
        )
    db.refresh(voter)
    return TokenResponse(
        access_token=create_access_token(voter.id),
        voter=VoterResponse.model_validate(voter),
    )


@router.post("/login", response_model=TokenResponse)
def login(payload: LoginRequest, db: Session = Depends(get_db)):
    email = str(payload.email).strip().lower()
    voter = db.scalar(select(VoterAccount).where(VoterAccount.email == email))
    if voter is None or not password_hasher.verify(payload.password, voter.password_hash):
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid email or password.",
            headers={"WWW-Authenticate": "Bearer"},
        )

    return TokenResponse(
        access_token=create_access_token(voter.id),
        voter=VoterResponse.model_validate(voter),
    )
