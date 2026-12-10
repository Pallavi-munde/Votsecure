import os

import pytest
from fastapi import FastAPI
from fastapi.testclient import TestClient
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker
from sqlalchemy.pool import StaticPool

from app.auth import router as auth_router
from app.db import get_db
from app.elections import router as elections_router
from app.models import Base
from app.verification import router as verification_router
from app.voting import router as voting_router
from app.audit import router as audit_router


@pytest.fixture()
def client(monkeypatch):
    monkeypatch.setenv("SECRET_KEY", "test-only-secret-key-with-more-than-32-characters")
    monkeypatch.setenv("OTP_DEMO_MODE", "true")
    monkeypatch.setenv("ADMIN_EMAILS", "admin@example.com")

    engine = create_engine(
        "sqlite://",
        connect_args={"check_same_thread": False},
        poolclass=StaticPool,
    )
    TestingSession = sessionmaker(bind=engine, autoflush=False, autocommit=False)
    Base.metadata.create_all(bind=engine)

    def override_get_db():
        db = TestingSession()
        try:
            yield db
        finally:
            db.close()

    app = FastAPI()
    app.include_router(auth_router)
    app.include_router(verification_router)
    app.include_router(elections_router)
    app.include_router(voting_router)
    app.include_router(audit_router)
    app.dependency_overrides[get_db] = override_get_db

    with TestClient(app) as test_client:
        yield test_client

    Base.metadata.drop_all(bind=engine)
    engine.dispose()


def register(client, name, email):
    response = client.post(
        "/api/auth/register",
        json={"full_name": name, "email": email, "password": "StrongTestPass123!"},
    )
    assert response.status_code == 201, response.text
    return response.json()["access_token"]


def headers(token):
    return {"Authorization": f"Bearer {token}"}


def create_published_election(client, admin_headers, region="Pune"):
    response = client.post(
        "/api/admin/elections",
        headers=admin_headers,
        json={"title": "Demo Local Election", "region": region, "election_type": "local"},
    )
    assert response.status_code == 201, response.text
    election_id = response.json()["id"]
    candidate_ids = []
    for name, symbol in [("Candidate One", "TREE"), ("Candidate Two", "BOOK")]:
        candidate = client.post(
            f"/api/admin/elections/{election_id}/candidates",
            headers=admin_headers,
            json={"full_name": name, "party_name": "Demo Group", "symbol": symbol},
        )
        assert candidate.status_code == 201, candidate.text
        candidate_ids.append(candidate.json()["id"])
    published = client.patch(
        f"/api/admin/elections/{election_id}",
        headers=admin_headers,
        json={"status": "published"},
    )
    assert published.status_code == 200, published.text
    return election_id, candidate_ids


def verify_demo_voter(client, voter_headers, region="Pune"):
    kyc = client.post(
        "/api/verification/kyc",
        headers=voter_headers,
        json={"demo_reference": "DEMO-REF-12345", "region": region},
    )
    assert kyc.status_code == 200, kyc.text
    otp = client.post("/api/verification/otp/request", headers=voter_headers)
    assert otp.status_code == 200, otp.text
    code = otp.json()["demo_otp"]
    verified = client.post(
        "/api/verification/otp/verify",
        headers=voter_headers,
        json={"code": code},
    )
    assert verified.status_code == 200, verified.text


def test_complete_voting_workflow_and_duplicate_prevention(client):
    admin = headers(register(client, "Demo Admin", "admin@example.com"))
    voter = headers(register(client, "Demo Voter", "voter@example.com"))
    election_id, candidates = create_published_election(client, admin)

    # Eligibility is denied until demo KYC and OTP are complete.
    denied = client.get(f"/api/voting/elections/{election_id}/eligibility", headers=voter)
    assert denied.status_code == 200
    assert denied.json()["eligible"] is False

    verify_demo_voter(client, voter)
    eligible = client.get(f"/api/voting/elections/{election_id}/eligibility", headers=voter)
    assert eligible.status_code == 200
    assert eligible.json()["eligible"] is True

    cast = client.post(
        f"/api/voting/elections/{election_id}/ballot",
        headers=voter,
        json={"candidate_id": candidates[0]},
    )
    assert cast.status_code == 201, cast.text
    receipt = cast.json()["receipt_code"]
    assert "candidate_id" not in cast.json()

    duplicate = client.post(
        f"/api/voting/elections/{election_id}/ballot",
        headers=voter,
        json={"candidate_id": candidates[1]},
    )
    assert duplicate.status_code == 409

    receipt_check = client.get(f"/api/voting/receipts/{receipt}")
    assert receipt_check.status_code == 200
    assert receipt_check.json()["accepted"] is True
    assert receipt_check.json()["candidate_choice_disclosed"] is False
    assert "candidate_id" not in receipt_check.json()

    early_results = client.get(f"/api/voting/elections/{election_id}/results", headers=voter)
    assert early_results.status_code == 403

    closed = client.patch(
        f"/api/admin/elections/{election_id}",
        headers=admin,
        json={"status": "closed"},
    )
    assert closed.status_code == 200

    results = client.get(f"/api/voting/elections/{election_id}/results", headers=voter)
    assert results.status_code == 200
    assert results.json()["total_ballots"] == 1
    assert sum(row["votes"] for row in results.json()["results"]) == 1

    report = client.get("/api/admin/reports/overview", headers=admin)
    assert report.status_code == 200
    election_report = report.json()["elections"][0]
    assert election_report["ballot_count"] == 1
    assert election_report["authorization_count"] == 1
    assert election_report["counts_match"] is True

    audit = client.get("/api/admin/reports/audit", headers=admin)
    assert audit.status_code == 200
    actions = {event["action"] for event in audit.json()["events"]}
    assert "election.created" in actions
    assert "candidate.created" in actions
    assert "election.updated" in actions


def test_region_mismatch_and_candidate_from_other_election_are_rejected(client):
    admin = headers(register(client, "Demo Admin", "admin@example.com"))
    voter = headers(register(client, "Demo Voter", "region-voter@example.com"))
    election_id, candidate_ids = create_published_election(client, admin, region="Pune")
    verify_demo_voter(client, voter, region="Mumbai")

    eligibility = client.get(f"/api/voting/elections/{election_id}/eligibility", headers=voter)
    assert eligibility.status_code == 200
    assert eligibility.json()["eligible"] is False
    rejected = client.post(
        f"/api/voting/elections/{election_id}/ballot",
        headers=voter,
        json={"candidate_id": candidate_ids[0]},
    )
    assert rejected.status_code == 409

    other_id, other_candidates = create_published_election(client, admin, region="Pune")
    # Re-submit the synthetic demo reference with the correct declared region; this resets OTP.
    verify_demo_voter(client, voter, region="Pune")
    cross_election = client.post(
        f"/api/voting/elections/{election_id}/ballot",
        headers=voter,
        json={"candidate_id": other_candidates[0]},
    )
    assert cross_election.status_code == 422


def test_unauthorized_and_non_admin_access_is_denied(client):
    admin = headers(register(client, "Demo Admin", "admin@example.com"))
    voter = headers(register(client, "Demo Voter", "ordinary@example.com"))

    assert client.get("/api/admin/elections").status_code == 401
    assert client.get("/api/admin/reports/overview", headers=voter).status_code == 403
    assert client.get("/api/admin/reports/audit", headers=voter).status_code == 403

    denied = client.post(
        "/api/admin/elections",
        headers=voter,
        json={"title": "Not allowed", "region": "Pune"},
    )
    assert denied.status_code == 403


def test_otp_attempt_limit_and_resend_cooldown(client):
    voter = headers(register(client, "Demo Voter", "otp-voter@example.com"))
    submitted = client.post(
        "/api/verification/kyc",
        headers=voter,
        json={"demo_reference": "DEMO-OTP-12345", "region": "Pune"},
    )
    assert submitted.status_code == 200
    first = client.post("/api/verification/otp/request", headers=voter)
    assert first.status_code == 200

    cooldown = client.post("/api/verification/otp/request", headers=voter)
    assert cooldown.status_code == 429

    for _ in range(5):
        wrong = client.post(
            "/api/verification/otp/verify",
            headers=voter,
            json={"code": "000000" if first.json()["demo_otp"] != "000000" else "000001"},
        )
        assert wrong.status_code == 400
    locked = client.post(
        "/api/verification/otp/verify",
        headers=voter,
        json={"code": first.json()["demo_otp"]},
    )
    assert locked.status_code == 429


def test_admin_activity_is_aggregate_and_does_not_expose_voter_or_choice(client):
    admin = headers(register(client, "Demo Admin", "admin@example.com"))
    voter = headers(register(client, "Private Voter", "private-voter@example.com"))
    election_id, candidates = create_published_election(client, admin)
    verify_demo_voter(client, voter, region="Pune")
    cast = client.post(
        f"/api/voting/elections/{election_id}/ballot",
        headers=voter,
        json={"candidate_id": candidates[0]},
    )
    assert cast.status_code == 201

    activity = client.get("/api/admin/reports/activity", headers=admin)
    assert activity.status_code == 200
    payload = activity.json()
    assert payload["registered_accounts"] == 2
    assert payload["kyc_submitted_accounts"] == 1
    assert payload["otp_verified_accounts"] == 1
    row = payload["participation_by_election"][0]
    assert row["authorized_participants"] == 1
    assert row["ballot_count"] == 1
    serialized = str(payload)
    assert "private-voter@example.com" not in serialized
    assert "Private Voter" not in serialized
    assert "candidate_id" not in serialized
    assert "candidate_choice" not in serialized


def test_election_lifecycle_cannot_reopen_or_skip_publish(client):
    admin = headers(register(client, "Demo Admin", "admin@example.com"))
    created = client.post(
        "/api/admin/elections",
        headers=admin,
        json={"title": "Lifecycle Test", "region": "Pune"},
    )
    assert created.status_code == 201
    election_id = created.json()["id"]

    skip_publish = client.patch(
        f"/api/admin/elections/{election_id}",
        headers=admin,
        json={"status": "closed"},
    )
    assert skip_publish.status_code == 409

    for name, symbol in [("Candidate A", "A"), ("Candidate B", "B")]:
        added = client.post(
            f"/api/admin/elections/{election_id}/candidates",
            headers=admin,
            json={"full_name": name, "party_name": "Demo", "symbol": symbol},
        )
        assert added.status_code == 201
    published = client.patch(
        f"/api/admin/elections/{election_id}",
        headers=admin,
        json={"status": "published"},
    )
    assert published.status_code == 200
    reverted = client.patch(
        f"/api/admin/elections/{election_id}",
        headers=admin,
        json={"status": "draft"},
    )
    assert reverted.status_code == 409
    closed = client.patch(
        f"/api/admin/elections/{election_id}",
        headers=admin,
        json={"status": "closed"},
    )
    assert closed.status_code == 200
    reopened = client.patch(
        f"/api/admin/elections/{election_id}",
        headers=admin,
        json={"status": "published"},
    )
    assert reopened.status_code == 409
