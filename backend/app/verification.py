import hashlib
import hmac
import os
import secrets
from datetime import datetime, timedelta, timezone

from fastapi import APIRouter, Depends, HTTPException
from pydantic import BaseModel, Field
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.auth import get_current_voter
from app.db import get_db
from app.models import VoterAccount, VoterVerification

router = APIRouter(prefix="/api/verification", tags=["demo verification"])
OTP_LIFETIME_MINUTES = 5
OTP_RESEND_SECONDS = 60
MAX_OTP_ATTEMPTS = 5


class KycSubmission(BaseModel):
    # Synthetic reference and declared demo region only; never submit real identity details.
    demo_reference: str = Field(min_length=6, max_length=40, pattern=r"^[A-Za-z0-9-]+$")
    region: str = Field(min_length=2, max_length=120)


class OtpSubmission(BaseModel):
    code: str = Field(min_length=6, max_length=6, pattern=r"^[0-9]{6}$")


def _otp_digest(code: str) -> str:
    secret = os.getenv("SECRET_KEY", "")
    if len(secret) < 32:
        raise HTTPException(status_code=500, detail="Server authentication is not configured.")
    return hmac.new(secret.encode(), code.encode(), hashlib.sha256).hexdigest()


def _record_for(db: Session, voter_id: int) -> VoterVerification | None:
    return db.scalar(select(VoterVerification).where(VoterVerification.voter_id == voter_id))


@router.get("/status")
def verification_status(
    voter: VoterAccount = Depends(get_current_voter),
    db: Session = Depends(get_db),
):
    record = _record_for(db, voter.id)
    if record is None:
        return {"kyc_status": "not_submitted", "otp_verified": False, "can_request_otp": False}
    return {
        "kyc_status": record.kyc_status,
        "otp_verified": record.otp_verified,
        "region": record.region,
        "can_request_otp": record.kyc_status == "submitted" and not record.otp_verified,
    }


@router.post("/kyc")
def submit_demo_kyc(
    payload: KycSubmission,
    voter: VoterAccount = Depends(get_current_voter),
    db: Session = Depends(get_db),
):
    record = _record_for(db, voter.id)
    if record is None:
        record = VoterVerification(voter_id=voter.id, demo_reference=payload.demo_reference, region=payload.region.strip(), kyc_status="submitted")
        db.add(record)
    else:
        record.demo_reference = payload.demo_reference
        record.region = payload.region.strip()
        record.kyc_status = "submitted"
        record.otp_hash = None
        record.otp_expires_at = None
        record.otp_sent_at = None
        record.otp_attempts = 0
        record.otp_verified = False
    db.commit()
    return {
        "message": "Demo KYC reference submitted. This is a simulated check, not government identity verification.",
        "kyc_status": "submitted",
    }


@router.post("/otp/request")
def request_demo_otp(
    voter: VoterAccount = Depends(get_current_voter),
    db: Session = Depends(get_db),
):
    record = _record_for(db, voter.id)
    if record is None or record.kyc_status != "submitted":
        raise HTTPException(status_code=400, detail="Submit your demo KYC reference first.")
    if record.otp_sent_at is not None:
        sent_at = record.otp_sent_at
        if sent_at.tzinfo is None:
            sent_at = sent_at.replace(tzinfo=timezone.utc)
        remaining = OTP_RESEND_SECONDS - int((datetime.now(timezone.utc) - sent_at).total_seconds())
        if remaining > 0:
            raise HTTPException(status_code=429, detail=f"Please wait {remaining} seconds before requesting another OTP.")
    code = f"{secrets.randbelow(1_000_000):06d}"
    record.otp_hash = _otp_digest(code)
    record.otp_expires_at = datetime.now(timezone.utc) + timedelta(minutes=OTP_LIFETIME_MINUTES)
    record.otp_sent_at = datetime.now(timezone.utc)
    record.otp_attempts = 0
    db.commit()

    # Explicitly restricted to an academic demo; production must integrate an OTP delivery provider.
    if os.getenv("OTP_DEMO_MODE", "false").lower() == "true":
        return {"message": "Demo OTP generated. No SMS was sent.", "delivery": "demo", "demo_otp": code, "expires_in_seconds": OTP_LIFETIME_MINUTES * 60}
    return {"message": "OTP request recorded, but no delivery provider is configured.", "delivery": "not_configured"}


@router.post("/otp/verify")
def verify_demo_otp(
    payload: OtpSubmission,
    voter: VoterAccount = Depends(get_current_voter),
    db: Session = Depends(get_db),
):
    record = _record_for(db, voter.id)
    if record is None or record.otp_hash is None or record.otp_expires_at is None:
        raise HTTPException(status_code=400, detail="Request an OTP first.")
    expiry = record.otp_expires_at
    if expiry.tzinfo is None:
        expiry = expiry.replace(tzinfo=timezone.utc)
    if datetime.now(timezone.utc) > expiry:
        record.otp_hash = None
        db.commit()
        raise HTTPException(status_code=400, detail="OTP expired. Request a new one.")
    if record.otp_attempts >= MAX_OTP_ATTEMPTS:
        raise HTTPException(status_code=429, detail="Too many incorrect attempts. Request a new OTP later.")
    record.otp_attempts += 1
    if not hmac.compare_digest(record.otp_hash, _otp_digest(payload.code)):
        db.commit()
        raise HTTPException(status_code=400, detail="Incorrect OTP.")
    record.otp_verified = True
    record.otp_hash = None
    record.otp_expires_at = None
    db.commit()
    return {"message": "Demo OTP verified successfully.", "otp_verified": True}
