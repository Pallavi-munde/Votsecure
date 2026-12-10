# VoteSecure — Security and Privacy Notes

## Scope

This document describes safeguards currently implemented in this academic prototype. It is not a penetration-test report, certification, legal assessment, or claim that the system is suitable for public elections.

## Implemented safeguards

- Passwords are stored as Argon2 hashes; passwords are not stored in plaintext.
- Authenticated API routes use short-lived JWT access tokens.
- Administrator endpoints check the configured `ADMIN_EMAILS` allowlist server-side.
- KYC uses a synthetic demo reference; OTP is simulated and has expiry, resend cooldown, and attempt limits.
- Election eligibility checks published status, configured schedule, submitted KYC, verified OTP, declared region, and prior participation.
- A database uniqueness constraint on `(election_id, voter_id)` prevents a second authorization for the same account and election, including concurrent requests.
- Ballot and authorization records are written in one database transaction.
- Receipt codes are generated randomly; only SHA-256 hashes are stored.
- Receipt verification confirms acceptance and does not return the candidate selection.
- Results are blocked until the election is closed.
- Admin activity metrics are aggregated. They do not expose voter names, emails, account IDs, or candidate choices.
- Election state transitions are one-way: draft → published → closed. Closed elections cannot be reopened or edited through the admin update endpoint.
- GitHub Actions runs backend tests against an isolated in-memory SQLite database.

## Data handling rules for demonstrations

1. Use synthetic names, emails, regions, and references only.
2. Never enter Aadhaar, PAN, real voter ID, real phone numbers, or real biometric data.
3. The demo OTP is displayed by the API/UI for testing. It is not sent by SMS and is not a real second factor.
4. Do not commit secrets, access tokens, database URLs, or environment files.
5. Do not share a receipt code publicly; it is a bearer-style proof that should be kept by the demo voter.
6. Use dedicated synthetic accounts for a presentation. Do not run test ballots in an actual election.

## Known limitations and risks

- No government identity, electoral-roll, SMS gateway, face recognition, fingerprint reader, or biometric verification integration exists.
- Identity/authorization and ballot tables are separated, but there is no cryptographic mixnet, blind-signature protocol, homomorphic tally, zero-knowledge proof, or independently verifiable public bulletin board.
- Database administrators and infrastructure operators remain privileged trust points. Timing and logs may enable correlation.
- No independent penetration test, threat-model review, privacy impact assessment, accessibility certification, legal review, or election authority approval has been completed.
- The current admin allowlist is email-based; production-grade admin MFA, role separation, key rotation, and tamper-evident external audit storage are not implemented.
- The project uses lightweight startup table creation/additive migration logic; a real production system requires versioned database migrations, backups, restore drills, monitoring, and incident response.

## Production-readiness blockers

Do not use this prototype to conduct real elections. Before any real-world consideration, the system would require independent cryptographic design and review, formal threat modelling, secure development lifecycle, penetration testing, accessibility and legal review, operational controls, election authority oversight, and verifiable end-to-end election procedures.
