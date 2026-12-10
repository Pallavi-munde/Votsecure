# VoteSecure — Final Project Demonstration Guide

## Demonstration goal

Show the complete academic workflow using synthetic accounts and a disposable demo election. The presentation should demonstrate access control, eligibility checks, duplicate-vote prevention, receipt verification, result release, and privacy-aware admin monitoring.

## Before the presentation

- Confirm the hosted frontend and backend are available.
- Confirm the backend health endpoint returns `{"status":"ok"}`.
- Sign in to the admin account configured through the Render `ADMIN_EMAILS` environment variable.
- Prepare two synthetic voter email accounts with passwords of at least eight characters.
- Use a demo region such as `Pune-Demo` consistently for the election and voter KYC.
- Do not use personal identity numbers, real voter information, or real phone numbers.
- Create a fresh draft election with a clear demo title and region. Add at least two fictional candidates with distinct symbols.

## Live demonstration sequence

1. **Registration and login:** Register a synthetic voter and sign in. Explain JWT-protected API access.
2. **Admin setup:** Show the admin-only election management panel. Create a draft, add two candidates, and publish it. Show that a draft cannot be closed directly and a published election cannot return to draft.
3. **KYC:** As the voter, submit a synthetic reference such as `DEMO-PRESENTATION-001` and the exact demo region.
4. **OTP:** Generate the simulated OTP and verify it. State clearly that no SMS is sent.
5. **Eligibility:** Check eligibility before and after verification if time permits. Explain that the backend checks election status, region, KYC, OTP, schedule, and prior authorization.
6. **Ballot:** Select one fictional candidate and submit one demo ballot. Save the one-time receipt code privately.
7. **Duplicate attempt:** Try to submit a second ballot for the same election. Show the expected conflict response and explain the database uniqueness constraint.
8. **Receipt:** Verify the receipt. Point out that the result confirms acceptance but does not display the candidate choice.
9. **Admin monitoring:** Return to the admin dashboard. Refresh reports and show registered, KYC-submitted, OTP-verified, and election participation totals. Explain that the activity endpoint exposes aggregate metrics, not voter identities or choices.
10. **Close and results:** Close the election as admin. Return to the voter view and load final results. Show the CSV report option.
11. **Audit trail:** Show recent admin actions and explain that the audit list records management actions, not individual ballot selections.

## Expected proof points

| Test | Expected result |
|---|---|
| Non-admin opens admin report | HTTP 403 |
| Unauthenticated user opens admin endpoint | HTTP 401 |
| Voter not verified | Not eligible |
| Region mismatch | Not eligible |
| Second ballot for same election | HTTP 409 |
| Candidate belonging to another election | HTTP 422 |
| Receipt verification | Accepted; no candidate choice returned |
| Results before close | HTTP 403 |
| Results after close | Final tally returned |
| Admin activity response | Aggregate counts only; no voter identity or choice fields |
| Reopen closed election | HTTP 409 |

## Recovery tips

- If an election is already closed, create a new draft; closed elections are intentionally final.
- If a voter has already voted in the demo election, register a new synthetic voter account for another run.
- If OTP cooldown is active, wait for the cooldown rather than repeatedly requesting codes.
- If the hosted API is asleep, wait for the Render service to wake and retry the health endpoint.
- If the admin panel is missing, confirm the signed-in email exactly matches the server-side `ADMIN_EMAILS` value, then sign out and sign in again.

## Presentation closing statement

“VoteSecure demonstrates a privacy-aware digital voting workflow with authenticated access, synthetic identity verification, one-vote enforcement, receipt verification, delayed result release, and aggregate admin monitoring. It is an academic prototype; it is not certified or approved for real elections.”
