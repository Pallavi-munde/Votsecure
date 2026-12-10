import csv
import io
from datetime import timezone

from fastapi import APIRouter, Depends, HTTPException
from fastapi.responses import StreamingResponse
from sqlalchemy import func, select
from sqlalchemy.orm import Session

from app.auth import get_current_voter
from app.db import get_db
from app.elections import require_admin
from app.models import AuditEvent, Ballot, Candidate, Election, VoterAccount, VoteAuthorization

router = APIRouter(prefix="/api/admin/reports", tags=["admin reports and audit"])


@router.get("/overview")
def report_overview(
    admin: VoterAccount = Depends(require_admin),
    db: Session = Depends(get_db),
):
    elections = db.scalars(select(Election).order_by(Election.id.desc())).all()
    rows = []
    for election in elections:
        candidates = db.scalar(select(func.count(Candidate.id)).where(Candidate.election_id == election.id)) or 0
        ballots = db.scalar(select(func.count(Ballot.id)).where(Ballot.election_id == election.id)) or 0
        authorizations = db.scalar(select(func.count(VoteAuthorization.id)).where(VoteAuthorization.election_id == election.id)) or 0
        rows.append({
            "id": election.id,
            "title": election.title,
            "region": election.region,
            "status": election.status,
            "candidate_count": candidates,
            "ballot_count": ballots,
            "authorization_count": authorizations,
            "counts_match": ballots == authorizations,
        })
    return {
        "election_count": len(rows),
        "published_count": sum(row["status"] == "published" for row in rows),
        "closed_count": sum(row["status"] == "closed" for row in rows),
        "total_ballots": sum(row["ballot_count"] for row in rows),
        "elections": rows,
    }


@router.get("/audit")
def audit_events(
    limit: int = 50,
    admin: VoterAccount = Depends(require_admin),
    db: Session = Depends(get_db),
):
    if limit < 1 or limit > 200:
        raise HTTPException(status_code=422, detail="Limit must be between 1 and 200.")
    events = db.scalars(select(AuditEvent).order_by(AuditEvent.created_at.desc(), AuditEvent.id.desc()).limit(limit)).all()
    return {
        "events": [{
            "id": event.id,
            "action": event.action,
            "entity_type": event.entity_type,
            "entity_id": event.entity_id,
            "outcome": event.outcome,
            "detail": event.detail,
            "actor_id": event.actor_id,
            "created_at": event.created_at.isoformat(),
        } for event in events]
    }


@router.get("/elections/{election_id}.csv")
def export_election_report(
    election_id: int,
    admin: VoterAccount = Depends(require_admin),
    db: Session = Depends(get_db),
):
    election = db.get(Election, election_id)
    if election is None:
        raise HTTPException(status_code=404, detail="Election not found.")
    rows = db.execute(
        select(Candidate.full_name, Candidate.party_name, Candidate.symbol, func.count(Ballot.id))
        .outerjoin(Ballot, (Ballot.candidate_id == Candidate.id) & (Ballot.election_id == election_id))
        .where(Candidate.election_id == election_id)
        .group_by(Candidate.id)
        .order_by(func.count(Ballot.id).desc(), Candidate.full_name)
    ).all()
    output = io.StringIO()
    writer = csv.writer(output)
    writer.writerow(["Election", election.title])
    writer.writerow(["Region", election.region])
    writer.writerow(["Status", election.status])
    writer.writerow([])
    writer.writerow(["Candidate", "Party / Group", "Symbol", "Votes"])
    for row in rows:
        writer.writerow(row)
    writer.writerow([])
    writer.writerow(["Total ballots", sum(row[3] for row in rows)])
    output.seek(0)
    filename = f"votesecure-election-{election_id}-report.csv"
    return StreamingResponse(
        iter([output.getvalue()]),
        media_type="text/csv",
        headers={"Content-Disposition": f'attachment; filename="{filename}"'},
    )
