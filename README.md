# VoteSecure

VoteSecure is an academic prototype for a privacy-aware digital voting workflow.

## Technology stack
- Frontend: Flutter and Dart
- Backend: Python and FastAPI
- Database: PostgreSQL

## Planned modules
1. Voter registration and login
2. KYC workflow and OTP verification
3. Face-verification demo and fingerprint simulator
4. Panchayat and State election management
5. Candidate listing and vote submission
6. Duplicate-vote prevention and voting receipts
7. Election results and administrative audit records

## Privacy design
The prototype is intended to keep voter identity data separate from ballot records. The implementation must enforce one-vote-per-eligible-voter rules transactionally and must not expose a voter's identity alongside their ballot.

## Development status
This repository is being initialized. Features will be implemented incrementally with tests and setup instructions.

## Local development
See the backend and frontend folders as they are added. Never use real voter data or production election credentials.

> **Important:** VoteSecure is an educational prototype, not a certified election system. Face and fingerprint checks are simulated until a properly reviewed, secure integration is implemented. It must not be used to conduct real elections.
