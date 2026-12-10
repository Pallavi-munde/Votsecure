# VoteSecure

VoteSecure is an academic prototype for a privacy-aware digital voting workflow.

## Technology stack
- Frontend: Flutter and Dart
- Backend: Python and FastAPI
- Database: PostgreSQL

## Repository layout
- `frontend/`: Flutter application
- `backend/`: FastAPI service
- `docker-compose.yml`: local PostgreSQL service

## Current development status
- [x] Initial repository documentation
- [x] Flutter starter dashboard
- [x] FastAPI service with system and database health endpoints
- [x] Local PostgreSQL development configuration
- [x] Email-based voter registration and login with Argon2 password hashing and short-lived JWT access tokens
- [x] Authenticated voter profile endpoint (`GET /api/auth/me`)
- [x] Synthetic demo KYC and OTP verification (no SMS or government identity check)
- [x] Election and candidate management with administrator access
- [x] Voter eligibility checks using demo region and verification state
- [x] Transaction-safe ballot submission and database-enforced duplicate-vote prevention
- [x] One-time receipt codes with hashed storage and receipt verification
- [x] Results released after an administrator closes the election
- [x] Administrator audit trail, election overview, and CSV report endpoint
- [x] Automated API workflow and access-control tests (GitHub Actions)

## Run the backend
From the repository root, start PostgreSQL:

```bash
docker compose up -d postgres
```

Create a virtual environment and install dependencies:

```bash
cd backend
python -m venv .venv
# Windows PowerShell:
.venv\\Scripts\\Activate.ps1
pip install -r requirements.txt
uvicorn app.main:app --reload
```

Before starting the API, set a local JWT secret in PowerShell (keep it private and never commit it):\n\n\`\`\`powershell\n$env:SECRET_KEY = [guid]::NewGuid().ToString() + [guid]::NewGuid().ToString()\n\`\`\`\n\nOpen the API documentation at http://127.0.0.1:8000/docs. Authentication endpoints are `POST /api/auth/register`, `POST /api/auth/login`, and `GET /api/auth/me`. The profile endpoint requires `Authorization: Bearer <access_token>`.

## Run the Flutter app
In a separate terminal:

```bash
cd frontend
flutter pub get
flutter run
```

The Flutter screen is currently a starter dashboard; feature workflows will be connected incrementally.

## Privacy and safety
The design aims to keep voter identity data separate from ballot records. Vote submission must be implemented with database transactions and uniqueness constraints. Do not store identity fields alongside ballot selections or expose voter-to-ballot mappings in the UI.

**Academic prototype only:** Do not use real voter data, production credentials, or this software to conduct real elections. Face and fingerprint checks are planned demonstration flows and are not real biometric authentication. A real-world system would require independent security, privacy, accessibility, legal, and election-integrity reviews.


## Run backend tests

From the repository root:

```bash
pip install -r backend/requirements.txt pytest httpx
cd backend
PYTHONPATH=. pytest -q
```

The tests use an isolated in-memory SQLite database and synthetic test accounts. They do not create test voters, elections, or ballots in the hosted PostgreSQL database.

The GitHub Actions workflow runs these tests on pushes and pull requests to `develop` and `main`.

## Implemented demo workflow

1. Register and log in.
2. Submit a synthetic demo KYC reference and declared region.
3. Request and verify a demo OTP (no SMS is sent).
4. Check election eligibility.
5. Submit one ballot; a database uniqueness constraint prevents a second ballot by the same account in the same election.
6. Verify the one-time receipt code.
7. An administrator closes the election; results and CSV reporting become available.

**Security boundary:** This is an academic prototype. Identity/authorization records and ballot records are stored in separate tables, but the design is not a cryptographically anonymous voting protocol and has not undergone an independent security audit. Do not use it for real elections or submit real identity/biometric data.


## Final project package

The project presentation and review documents are maintained in `docs/`:

- [System architecture and Mermaid diagrams](docs/ARCHITECTURE.md)
- [Security, privacy safeguards and known limitations](docs/SECURITY.md)
- [End-to-end presentation demonstration guide](docs/DEMO_GUIDE.md)

### Admin activity monitoring

The administrator dashboard includes aggregate registered-account, KYC-submitted, OTP-verified, and election participation metrics. The activity endpoint is `GET /api/admin/reports/activity`. It intentionally returns no voter names, email addresses, account IDs, or candidate choices. This is operational monitoring, not a voter-level tracking feature.

### Election lifecycle controls

Election states follow a one-way lifecycle: `draft → published → closed`. Draft elections must have at least two candidates before publishing. A draft cannot be closed without publishing, published elections cannot be reverted to draft, and closed elections cannot be reopened or edited through the admin update endpoint.

### New automated checks

The backend test suite also verifies that the admin activity response contains aggregate metrics only and that invalid election state transitions are rejected. Run the suite using the instructions above.
