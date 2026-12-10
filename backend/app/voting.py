import hashlib
import secrets
from datetime import datetime, timezone

from fastapi import APIRouter, Depends, HTTPException, status
from pydantic import BaseModel, Field
from sqlalchemy import func, select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from app.auth import get_current_voter
from app.db import get_db
from app.models import Ballot, Candidate, Election, VoterAccount, VoterVerification, VoteAuthorization

router = APIRouter(prefix="/api/voting", tags=["demo voting"])


class BallotSubmission(BaseModel):
    candidate_id: int = Field(gt=0)


def utc_now() -> datetime:
    return datetime.now(timezone.utc)


def as_utc(value: datetime | None) -> datetime | None:
    if value is None:
        return None
    return value.replace(tzinfo=timezone.utc) if value.tzinfo is None else value


def eligibility_for(db: Session, voter_id: int, election: Election) -> dict:
    verification = db.scalar(select(VoterVerification).where(VoterVerification.voter_id == voter_id))
    already_voted = db.scalar(
        select(VoteAuthorization.id).where(
            VoteAuthorization.election_id == election.id,
            VoteAuthorization.voter_id == voter_id,
        )
    ) is not None
    reason = "Eligible to cast one demo ballot."
    eligible = True
    now = utc_now()
    opens, closes = as_utc(election.opens_at), as_utc(election.closes_at)
    if election.status != "published":
        eligible, reason = False, "This election is not open for voting."
    elif opens and now < opens:
        eligible, reason = False, "Voting has not opened yet."
    elif closes and now >= closes:
        eligible, reason = False, "The voting period has ended."
    elif verification is None or verification.kyc_status != "submitted" or not verification.otp_verified:
        eligible, reason = False, "Complete demo KYC and OTP verification first."
    elif not verification.region or verification.region.strip().casefold() != election.region.strip().casefold():
        eligible, reason = False, "Your declared demo region does not match this election."
    elif already_voted:
        eligible, reason = False, "A ballot has already been recorded for this election."
    return {
        "eligible": eligible,
        "already_voted": already_voted,
        "reason": reason,
        "election_id": election.id,
        "required_region": election.region,
        "declared_region": verification.region if verification else None,
    }


@router.get("/elections/{election_id}/eligibility")
def check_eligibility(
    election_id: int,
    voter: VoterAccount = Depends(get_current_voter),
    db: Session = Depends(get_db),
):
    election = db.get(Election, election_id)
    if election is None:
        raise HTTPException(status_code=404, detail="Election not found.")
    return eligibility_for(db, voter.id, election)


@router.post("/elections/{election_id}/ballot", status_code=status.HTTP_201_CREATED)
def cast_demo_ballot(
    election_id: int,
    payload: BallotSubmission,
    voter: VoterAccount = Depends(get_current_voter),
    db: Session = Depends(get_db),
):
    election = db.get(Election, election_id)
    if election is None:
        raise HTTPException(status_code=404, detail="Election not found.")
    eligibility = eligibility_for(db, voter.id, election)
    if not eligibility["eligible"]:
        raise HTTPException(status_code=409, detail=eligibility["reason"])

    candidate = db.get(Candidate, payload.candidate_id)
    if candidate is None or candidate.election_id != election_id:
        raise HTTPException(status_code=422, detail="Choose a candidate from this election.")

    # The receipt secret is shown once. Only its SHA-256 digest is stored.
    receipt_code = secrets.token_urlsafe(32)
    receipt_hash = hashlib.sha256(receipt_code.encode("utf-8")).hexdigest()
    verification = db.scalar(select(VoterVerification).where(VoterVerification.voter_id == voter.id))
    authorization = VoteAuthorization(
        election_id=election_id,
        voter_id=voter.id,
        region=verification.region,
    )
    ballot = Ballot(
        election_id=election_id,
        candidate_id=candidate.id,
        receipt_hash=receipt_hash,
    )
    try:
        # One transaction: the unique authorization guard and ballot either both commit or neither does.
        db.add(authorization)
        db.flush()
        db.add(ballot)
        db.commit()
    except IntegrityError:
        db.rollback()
        raise HTTPException(status_code=409, detail="A ballot has already been submitted for this election.")
    return {
        "message": "Demo ballot accepted.",
        "receipt_code": receipt_code,
        "election_id": election_id,
        "cast_at": ballot.cast_at.isoformat() if ballot.cast_at else utc_now().isoformat(),
        "notice": "Keep this receipt code. It is not possible to recover it later. It confirms acceptance only and does not reveal the candidate choice.",
    }


@router.get("/receipts/{receipt_code}")
def verify_receipt(receipt_code: str, db: Session = Depends(get_db)):
    if len(receipt_code) < 30 or len(receipt_code) > 100:
        raise HTTPException(status_code=404, detail="Receipt not found.")
    receipt_hash = hashlib.sha256(receipt_code.encode("utf-8")).hexdigest()
    ballot = db.scalar(select(Ballot).where(Ballot.receipt_hash == receipt_hash))
    if ballot is None:
        raise HTTPException(status_code=404, detail="Receipt not found.")
    election = db.get(Election, ballot.election_id)
    return {
        "accepted": True,
        "election_id": ballot.election_id,
        "election_title": election.title if election else "Election",
        "cast_at": ballot.cast_at.isoformat(),
        "candidate_choice_disclosed": False,
    }


@router.get("/elections/{election_id}/results")
def election_results(
    election_id: int,
    voter: VoterAccount = Depends(get_current_voter),
    db: Session = Depends(get_db),
):
    election = db.get(Election, election_id)
    if election is None:
        raise HTTPException(status_code=404, detail="Election not found.")
    if election.status != "closed":
        raise HTTPException(status_code=403, detail="Results are available after an administrator closes the election.")
    rows = db.execute(
        select(Candidate.id, Candidate.full_name, Candidate.party_name, Candidate.symbol, func.count(Ballot.id))
        .outerjoin(Ballot, (Ballot.candidate_id == Candidate.id) & (Ballot.election_id == election_id))
        .where(Candidate.election_id == election_id)
        .group_by(Candidate.id)
        .order_by(func.count(Ballot.id).desc(), Candidate.full_name)
    ).all()
    return {
        "election_id": election_id,
        "election_title": election.title,
        "total_ballots": sum(row[4] for row in rows),
        "results": [
            {"candidate_id": row[0], "full_name": row[1], "party_name": row[2], "symbol": row[3], "votes": row[4]}
            for row in rows
        ],
    }
