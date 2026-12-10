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
- [ ] OTP verification and account activation
- [ ] KYC and OTP workflow
- [ ] Face-verification demo and fingerprint simulator
- [ ] Election and candidate management
- [ ] Transaction-safe vote submission and duplicate-vote prevention
- [ ] Receipts, results, audit trail, and automated tests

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
