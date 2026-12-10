import os
from datetime import datetime, timezone

from fastapi import APIRouter, Depends, HTTPException, status
from pydantic import BaseModel, Field, model_validator
from sqlalchemy import func, select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from app.auth import get_current_voter
from app.db import get_db
from app.models import AuditEvent, Candidate, Election, VoterAccount

router = APIRouter(tags=["elections and candidates"])


def record_admin_event(db: Session, actor_id: int, action: str, entity_type: str, entity_id: int | None, detail: str) -> None:
    db.add(AuditEvent(actor_id=actor_id, action=action, entity_type=entity_type, entity_id=entity_id, outcome="success", detail=detail[:240]))


def require_admin(voter: VoterAccount = Depends(get_current_voter)) -> VoterAccount:
    allowed = {email.strip().lower() for email in os.getenv("ADMIN_EMAILS", "").split(",") if email.strip()}
    if voter.email.lower() not in allowed:
        raise HTTPException(status_code=403, detail="Administrator access is not enabled for this account.")
    return voter


class ElectionCreate(BaseModel):
    title: str = Field(min_length=3, max_length=160)
    description: str | None = Field(default=None, max_length=4000)
    election_type: str = Field(default="local", min_length=2, max_length=40)
    region: str = Field(min_length=2, max_length=120)
    opens_at: datetime | None = None
    closes_at: datetime | None = None

    @model_validator(mode="after")
    def validate_window(self):
        if self.opens_at and self.closes_at and self.opens_at >= self.closes_at:
            raise ValueError("Election closing time must be later than opening time.")
        return self


class ElectionUpdate(BaseModel):
    title: str | None = Field(default=None, min_length=3, max_length=160)
    description: str | None = Field(default=None, max_length=4000)
    election_type: str | None = Field(default=None, min_length=2, max_length=40)
    region: str | None = Field(default=None, min_length=2, max_length=120)
    opens_at: datetime | None = None
    closes_at: datetime | None = None
    status: str | None = None


class CandidateCreate(BaseModel):
    full_name: str = Field(min_length=2, max_length=120)
    party_name: str = Field(min_length=2, max_length=120)
    symbol: str = Field(min_length=1, max_length=80)
    manifesto: str | None = Field(default=None, max_length=4000)


def election_out(e: Election, candidate_count: int = 0):
    now = datetime.now(timezone.utc)
    opens = e.opens_at
    closes = e.closes_at
    if opens and opens.tzinfo is None:
        opens = opens.replace(tzinfo=timezone.utc)
    if closes and closes.tzinfo is None:
        closes = closes.replace(tzinfo=timezone.utc)
    window_open = (opens is None or opens <= now) and (closes is None or now < closes)
    return {
        "id": e.id, "title": e.title, "description": e.description,
        "election_type": e.election_type, "region": e.region,
        "opens_at": e.opens_at.isoformat() if e.opens_at else None,
        "closes_at": e.closes_at.isoformat() if e.closes_at else None,
        "status": e.status, "candidate_count": candidate_count,
        "is_within_scheduled_window": window_open,
    }


def candidate_out(c: Candidate):
    return {
        "id": c.id, "election_id": c.election_id, "full_name": c.full_name,
        "party_name": c.party_name, "symbol": c.symbol, "manifesto": c.manifesto,
    }


@router.get("/api/admin/access")
def admin_access(voter: VoterAccount = Depends(get_current_voter)):
    allowed = {email.strip().lower() for email in os.getenv("ADMIN_EMAILS", "").split(",") if email.strip()}
    return {"is_admin": voter.email.lower() in allowed}


@router.get("/api/elections")
def list_published_elections(
    voter: VoterAccount = Depends(get_current_voter),
    db: Session = Depends(get_db),
):
    elections = db.scalars(select(Election).where(Election.status.in_(["published", "closed"])).order_by(Election.id.desc())).all()
    result = []
    for election in elections:
        count = db.scalar(select(func.count(Candidate.id)).where(Candidate.election_id == election.id)) or 0
        result.append(election_out(election, count))
    return {"elections": result}


@router.get("/api/elections/{election_id}/candidates")
def list_published_candidates(
    election_id: int,
    voter: VoterAccount = Depends(get_current_voter),
    db: Session = Depends(get_db),
):
    election = db.get(Election, election_id)
    if election is None or election.status not in {"published", "closed"}:
        raise HTTPException(status_code=404, detail="Published election not found.")
    candidates = db.scalars(select(Candidate).where(Candidate.election_id == election_id).order_by(Candidate.full_name)).all()
    return {"candidates": [candidate_out(c) for c in candidates]}


@router.get("/api/admin/elections")
def admin_list_elections(
    admin: VoterAccount = Depends(require_admin),
    db: Session = Depends(get_db),
):
    elections = db.scalars(select(Election).order_by(Election.id.desc())).all()
    result = []
    for election in elections:
        count = db.scalar(select(__import__("sqlalchemy").func.count(Candidate.id)).where(Candidate.election_id == election.id)) or 0
        result.append(election_out(election, count))
    return {"elections": result}


@router.post("/api/admin/elections", status_code=status.HTTP_201_CREATED)
def create_election(
    payload: ElectionCreate,
    admin: VoterAccount = Depends(require_admin),
    db: Session = Depends(get_db),
):
    election = Election(**payload.model_dump(), created_by=admin.id, status="draft")
    db.add(election)
    db.flush()
    record_admin_event(db, admin.id, "election.created", "election", election.id, f"Created draft election: {election.title}")
    db.commit()
    db.refresh(election)
    return election_out(election)


@router.patch("/api/admin/elections/{election_id}")
def update_election(
    election_id: int,
    payload: ElectionUpdate,
    admin: VoterAccount = Depends(require_admin),
    db: Session = Depends(get_db),
):
    election = db.get(Election, election_id)
    if election is None:
        raise HTTPException(status_code=404, detail="Election not found.")
    updates = payload.model_dump(exclude_unset=True)
    next_status = updates.get("status", election.status)
    if next_status not in {"draft", "published", "closed"}:
        raise HTTPException(status_code=422, detail="Status must be draft, published, or closed.")
    if election.status == "closed" and updates:
        raise HTTPException(status_code=409, detail="Closed elections are final and cannot be changed.")
    if election.status == "published" and next_status == "draft":
        raise HTTPException(status_code=409, detail="A published election cannot return to draft.")
    if election.status == "draft" and next_status == "closed":
        raise HTTPException(status_code=409, detail="Publish the election before closing it.")
    if next_status == "published":
        candidate_count = db.scalar(select(__import__("sqlalchemy").func.count(Candidate.id)).where(Candidate.election_id == election_id)) or 0
        if candidate_count < 2:
            raise HTTPException(status_code=400, detail="Add at least two candidates before publishing an election.")
    next_open = updates.get("opens_at", election.opens_at)
    next_close = updates.get("closes_at", election.closes_at)
    if next_open and next_close and next_open >= next_close:
        raise HTTPException(status_code=422, detail="Election closing time must be later than opening time.")
    for key, value in updates.items():
        setattr(election, key, value)
    if updates:
        changed = ", ".join(sorted(updates.keys()))
        record_admin_event(db, admin.id, "election.updated", "election", election.id, f"Updated election fields: {changed}; status={election.status}")
    db.commit()
    db.refresh(election)
    return election_out(election)


@router.post("/api/admin/elections/{election_id}/candidates", status_code=status.HTTP_201_CREATED)
def add_candidate(
    election_id: int,
    payload: CandidateCreate,
    admin: VoterAccount = Depends(require_admin),
    db: Session = Depends(get_db),
):
    election = db.get(Election, election_id)
    if election is None:
        raise HTTPException(status_code=404, detail="Election not found.")
    if election.status != "draft":
        raise HTTPException(status_code=409, detail="Candidates can only be changed while the election is a draft.")
    candidate = Candidate(election_id=election_id, **payload.model_dump())
    db.add(candidate)
    try:
        db.flush()
        record_admin_event(db, admin.id, "candidate.created", "candidate", candidate.id, f"Added candidate {candidate.full_name} to election {election_id}")
        db.commit()
    except IntegrityError:
        db.rollback()
        raise HTTPException(status_code=409, detail="That candidate symbol is already used in this election.")
    db.refresh(candidate)
    return candidate_out(candidate)


@router.delete("/api/admin/elections/{election_id}/candidates/{candidate_id}")
def remove_candidate(
    election_id: int,
    candidate_id: int,
    admin: VoterAccount = Depends(require_admin),
    db: Session = Depends(get_db),
):
    election = db.get(Election, election_id)
    candidate = db.get(Candidate, candidate_id)
    if election is None or candidate is None or candidate.election_id != election_id:
        raise HTTPException(status_code=404, detail="Election or candidate not found.")
    if election.status != "draft":
        raise HTTPException(status_code=409, detail="Candidates can only be changed while the election is a draft.")
    record_admin_event(db, admin.id, "candidate.deleted", "candidate", candidate.id, f"Removed candidate {candidate.full_name} from election {election_id}")
    db.delete(candidate)
    db.commit()
    return {"message": "Candidate removed."}
