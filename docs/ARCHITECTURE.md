# VoteSecure — System Architecture

## Component architecture

```mermaid
flowchart TB
  V[Voter / Admin] --> UI[Flutter Web Frontend]
  UI -->|HTTPS + Bearer JWT| API[FastAPI REST API]
  API --> AUTH[Authentication]
  API --> VERIFY[KYC and simulated OTP]
  API --> ELECTION[Election and candidate management]
  API --> VOTE[Voting and receipt service]
  API --> REPORT[Admin reports and audit]
  AUTH --> DB[(PostgreSQL)]
  VERIFY --> DB
  ELECTION --> DB
  VOTE --> AUTHZ[VoteAuthorization table]
  VOTE --> BALLOT[Ballot table]
  AUTHZ --> DB
  BALLOT --> DB
  REPORT --> DB
```

## Voting sequence

```mermaid
sequenceDiagram
  actor V as Voter
  participant F as Flutter UI
  participant A as FastAPI
  participant D as PostgreSQL
  V->>F: Register / sign in
  F->>A: POST auth endpoint
  A->>D: Store account and password hash
  V->>F: Submit synthetic KYC and verify demo OTP
  F->>A: Verification requests
  A->>D: Store verification state
  V->>F: Check eligibility
  F->>A: GET election eligibility
  A->>D: Check election, region, KYC, OTP and prior authorization
  A-->>F: Eligible / reason
  V->>F: Select candidate and submit ballot
  F->>A: POST ballot
  A->>D: Transaction: unique voter authorization + ballot + receipt hash
  D-->>A: Commit / uniqueness conflict
  A-->>F: One-time receipt code (on success)
  V->>F: Verify receipt
  F->>A: GET receipt status
  A-->>F: Accepted status; no candidate choice
  Note over A,D: Results are released only after admin closes election
```

## Data separation (prototype-level)

- `voter_accounts` and `voter_verifications` contain account/verification information.
- `vote_authorizations` enforces one participation per voter and election; it contains no candidate ID.
- `ballots` stores election and candidate IDs plus a hashed receipt; it contains no voter ID.
- The admin activity endpoint returns aggregate counts only. It does not return names, email addresses, voter IDs, or ballot choices.

**Important:** Separate tables are not equivalent to cryptographic anonymity. Timing, infrastructure logs, privileged database access, and operational correlation may still create linkage risks.

## Main API groups

| Area | Endpoints |
|---|---|
| Auth | `/api/auth/register`, `/api/auth/login`, `/api/auth/me` |
| Verification | `/api/verification/kyc`, `/api/verification/otp/request`, `/api/verification/otp/verify` |
| Elections | `/api/elections`, `/api/elections/{id}/candidates` |
| Admin | `/api/admin/elections`, `/api/admin/reports/overview`, `/api/admin/reports/activity`, `/api/admin/reports/audit` |
| Voting | `/api/voting/elections/{id}/eligibility`, `/api/voting/elections/{id}/ballot`, `/api/voting/receipts/{code}`, `/api/voting/elections/{id}/results` |

## Deployment topology

- Flutter Web static frontend: Render static site.
- FastAPI backend: Render web service.
- PostgreSQL: Render managed database.
- GitHub Actions: isolated automated backend tests on pushes and pull requests.

Use HTTPS in hosted environments and keep all credentials in the hosting provider's secret environment settings.
