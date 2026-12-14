# Teacher assignment calendar and practice coverage

1. Use an isolated seeded API. As the guardian, choose a school learner with teacher sharing enabled. Grant access to the fictional teacher `+923000000003`. Sign in as that teacher in a separate profile.
2. Open **Classes**, create a class, add the shared learner and assign **Copy the pattern**. Group retries use the original request key. A retry after a calendar change returns current state without adding work.
3. Open **Calendar & follow-ups**. Filter by class and date or switch between upcoming, past due, completed and cancelled. Dates are inclusive. Undated work uses its UTC creation date for filtering and stays upcoming until completion or cancellation.
4. Reschedule pending practice or remove its due date. Enter an optional note and open the change history. The updated date also appears on the guardian’s Today screen. Completion and cancellation are terminal. Cancelled practice remains available in the cancelled calendar filter.
5. Open **Practice coverage**. Select a class, game or period. Refresh after a completion or revocation. Each eligible assignment counts once even after an offline replay. Coverage excludes cancelled work and learners whose original grant or consent has ended. Follow-ups list pending tasks without ranking children.
6. Revoke sharing in the guardian profile. Refresh both teacher screens and verify that the learner disappears. Direct changes to the old assignment are refused.

The API checks the teacher role, class ownership, active account, original grant and guardian consent. Assignment changes and history records commit together. The child lock serializes changes with run completion, revocation and consent updates. See [API contracts](api-contract.md) and [isolated setup](admin-workflow.md).
