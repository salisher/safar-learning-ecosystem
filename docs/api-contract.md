# API contract notes

The source of truth is the live OpenAPI schema at `/docs` (and `/openapi.json`) once the API is running. This file holds behavioral contracts that don't fit cleanly in OpenAPI: auth flow, idempotency semantics, offline sync, and client failure recovery.

## Auth

Phone-OTP sign-in (`POST /auth/otp/request`, `POST /auth/otp/verify`) returns a bearer JWT access token and a rotating refresh token (`POST /auth/refresh`, `POST /auth/logout`). Roles are `guardian`, `teacher`, `therapist`, and `admin`.

- Always send a single in-flight refresh per device; replaying an already-rotated refresh token revokes every refresh token for that user and requires a fresh OTP sign-in.
- Access tokens are sent in the `Authorization: Bearer <token>` header (never cookies).

## Onboarding options and school search

`GET /onboarding/options` requires an active user's bearer token, including the first
load without a query. Missing or invalid credentials return 401. The guardian signs
in before onboarding and can load options before creating a child.

With no `q`, a blank value or fewer than 3 characters after trimming, the response
is 200 with the usual choices and `schools: []`. Longer queries use case-insensitive
literal substring matching. Percent signs and underscores are ordinary characters.
The server orders by name and then ID and returns at most 20 matches. Manual
school entry remains available through `school_name` on `POST /onboarding`.

Pending team confirmation, `SCHOOL_SEARCH_MIN_LENGTH` must be at least 3 and
`SCHOOL_SEARCH_LIMIT` must be between 1 and 20 inclusive. Invalid backend settings
prevent startup. For a stricter minimum, match the Flutter build flag (for example
`--dart-define=SCHOOL_SEARCH_MIN_LENGTH=4`). Flutter falls back to 3 for invalid or
lower values, displays at most 20 matches and clears a selected school when the
guardian edits the search. The server enforces its own limits on every request.

## Dashboard account and access

The app selects the guardian, teacher, therapist, or admin landing page from authenticated
`GET /auth/me`. Staff roster screens load through `GET /me/children`, which checks each current
grant and teaching consent. The admin landing uses the account response. A role that cannot be
confirmed shows a retry. Gameplay already open on an authorized device can still save its events
locally during a connectivity interruption.

Guardians use `GET /children/{id}/week1-progress`, `GET /children/{id}/today`, and
`GET /children/{id}/plan`. `GET /children/{id}/recent-activities` returns the ten newest
completed runs with activity keys and completion timestamps. Guardian sharing uses existing
`POST/GET/DELETE /children/{id}/care-team[/{grant_id}]`. The list includes staff display names
and `access_active`, reflecting current account, grant, and consent status. Phone numbers are
used when granting and omitted from the roster response. A teacher grant requires
`teacher_share`; disabling it suspends teacher access and removes its assignments from Today.

## Teacher-assigned practice

- `GET /practice-games` lists the teacher's assignable published Flutter games. The current playable set is Stars, Pond, and Which Word.
- `POST /children/{id}/assignments` accepts `activity` and optional ISO calendar `due_date`.
  It requires the teacher's current grant and sharing consent, and pins the published manifest.
  The due date is an aid for planning. An overdue assignment can still be played.
- `GET /children/{id}/assignments` returns active-grant assignments. A teacher sees their own
  assignments for that child. A guardian sees all current assignments for their child, also
  available separately in `today.assignments`.
- A guardian starts assigned practice with `POST /activity-runs` using the matching child
  session, activity, version, and `assignment_id`. Omit `day_index`. The server checks the
  pinned content and the grant again at start, event ingest, and finish.
  `GET /activity-runs/{id}/assigned-response-ids` lets an authorized guardian resume a
  locally saved assigned run with the union of synced and device-queued responses.
- `PATCH /activity-runs/{id}` marks practice complete after the matching run has all archived
  deterministic response IDs from its pinned manifest. Sync evidence before finishing. A replay
  returns the same completion, and only one completed run can belong to an assignment.
  A skip or quit leaves it available. Assignments never count toward Week 1, baseline scoring,
  or recheck completion. Revoking the original grant permanently closes its assignments.
  Turning off teacher sharing suspends access while consent is off.

## Therapist practice review

`GET /children/{id}/practice-review` requires a therapist's active child grant. It provides
the child's baseline and latest completed recheck, plus current and superseded saved plan
versions. It exposes dimension scores without raw evidence, account identifiers, confidence,
clinical notes, or support-signal records. Latest-recheck scores are shown when the scored
rows explicitly reference that recheck. Older completed rechecks may have a date with an empty
score list. Existing plan records carry active/superseded status. A separate approval state
for historical plans has no established contract.

`PUT /children/{id}/plan` uses the existing clinical authorization and replacement history.
The caller must provide a nonblank `rationale.reason` of up to 1000 characters. A historical
`rationale.note` also satisfies this requirement. Audit metadata records who wrote the
version. Use practice-focused wording in the reason.

## Idempotency & Start Contracts

### `POST /sessions` and `POST /activity-runs`

Both endpoints accept an optional `Idempotency-Key` header of 1–255 characters.

- Generate a fresh random UUID per new start and persist `{key, body}` locally before sending.
- **Same authorized caller, endpoint, key, and validated payload:** returns **HTTP 201** with the **original resource ID** and current representation; zero duplicate rows are inserted.
- **Same key with a different validated payload:** returns **HTTP 409** without modifying the original row.
- **No key:** every request creates a separate resource.
- Authorization is re-checked on every request (including replays). Keys are scoped per caller and endpoint, and stored on the resource row (deleting the resource removes the retry record).

### `PATCH /activity-runs/{run_id}` and `PATCH /sessions/{session_id}`

- `PATCH /activity-runs/{run_id}` is idempotent when retried with the **same** terminal status (`completed`, `skipped`, or `quit`): returns **HTTP 200** without overwriting `ended_at`, and idempotently advances the Week-1 gate if needed.
- `PATCH /activity-runs/{run_id}` with a **different** status after the run already reached a terminal state returns **HTTP 409** without altering the run.
- `PATCH /sessions/{session_id}` is first-write-wins for `ended_at`: retrying after a dropped response returns **HTTP 200** and preserves the original `ended_at`.

### `POST /events/batch`

- De-duplicates on client-generated `event_id` (UUID primary key). Re-sending an entire batch, an overlapping batch, or repeated `event_id`s within one batch creates **zero duplicate rows** and reports them in `duplicates`.
- Each event must reference an existing `activity_run_id` matching the event's `(session_id, child_id, activity)`.
- Invalid events are rejected individually inside `rejected_events` (HTTP 200) so valid events in the same batch still commit:
  - `unregistered_activity`: unknown activity key.
  - `no_access`: caller lacks `PLAY` access for `child_id`.
  - `invalid_run_context`: `activity_run_id` does not exist or mismatches `(session_id, child_id, activity)`.
- **Late arrivals:** events arriving after an activity run or session has already closed (or after Week 1 has completed) are still accepted and stored idempotently without recomputing an existing Week-1 baseline or active plan.

## Resumable Week-1 Runs (`GET /children/{child_id}/today`)

For callers with `PLAY` access during Week 1, `today.resumable_run` returns the newest open (`status="started"`) run on the current day whose session is still open and whose activity has not already been finished on that day. Supported resumable activities and deterministic event ID namespaces (UUIDv5 with `run_id` as namespace):

| Activity | Version | `trial_order` | Response event ID name | Quit event ID name |
|---|---|---|---|---|
| `stars_not_clouds` | `2.0.0` | 80-item list (`60 go`, `20 nogo`) | `stars_not_clouds:response:<index>` | `stars_not_clouds:quit` |
| `watch_the_pond` | `2.0.0` | `[]` (fixed schedule per day) | `watch_the_pond:response:<index>` | `watch_the_pond:quit` |
| `which_word` | `1.0.0` | `[]` (fixed 20-trial list) | `which_word:response:<index>` | `which_word:quit` |
| `copy_the_pattern` | `1.0.0` | `[]` (fixed 10-trial schedule per day) | `copy_the_pattern:response:<index>` | `copy_the_pattern:quit` |

Before resuming, the client snapshots local pending events scoped to `(child_id, session_id, run_id, activity, activity_version)` and unions them with `resumable_run.accepted_event_ids` (or uses local pending events alone when resuming offline from persisted local run context) to pick the next unanswered trial index.

## Versioned Activity & Stimulus Catalog (B2)

- `GET /catalog/activities` returns an entry for each distinct scheduled Week 1 key. The current schedule has 16 keys, including two keys for the Tower game.
- `GET /catalog/activities/{activity}` returns the current entry. Supplying `?content_version=<ver>` requests a specific published manifest and returns `404` for an unknown version or a catalog-only activity.
- Published manifests carry `activity`, `activity_version`, `content_version`, `review_status` (`approved` or `provisional_pending_content_review`), `locales`, `timing`, `assets`, and `trial_schema`. Existing published manifests retain their original shape and values; `copy_the_pattern` (`v1.0.0`, content `2026.12.1`) is published alongside `stars_not_clouds`, `watch_the_pond`, and `which_word`.
- Catalog-only entries have `availability: "catalog_only"`, `review_status: "unpublished"`, `content_version: null`, and `locales: []` until locale keys are confirmed for playable content. They also document `events`, `media_requirements`, and `requires_audio_consent`. In `events`, parentheses distinguish payload variants of one event type and `?` marks optional fields. See the [activity signal map](activity-signal-map.md#week-1-catalog).
- `POST /activity-runs` binds the run to `content_version` (using the caller's validated `content_version` if provided, otherwise the server's current published version for that activity) and returns `content_version` on `ActivityRunOut`.
- `GET /children/{child_id}/today` includes `resumable_run.content_version`. Flutter saves the fetched manifest with its active run so it can resume with the same content offline. A run pinned to a newer version requires its saved or fetched manifest. Built-in content covers the original bundled version `2026.12.1` and older unpinned clients.

## Client Failure Recovery Matrix

| Endpoint & failure | Server state | Required client recovery |
|---|---|---|
| `POST /sessions` or `POST /activity-runs` — timeout, offline, `5xx`, `429` | May or may not have committed | Keep `{Idempotency-Key, body}` locally. Retry with the **exact same key and body** until HTTP 201 returns the original ID, then clear the pending start. |
| `POST /sessions` or `POST /activity-runs` — `409 Conflict` | Key already committed with a different payload | Stop retrying the stale key, inform the user calmly, clear the conflicting pending start on explicit retry/reset, and generate a fresh key for a new start. |
| `POST /sessions` or `POST /activity-runs` — `400`, `403`, `404`, `422` | Not committed (invalid or unauthorized) | Clear the pending start so it does not retry forever; refresh session/schedule or surface the error. |
| `POST /events/batch` — timeout, offline, `5xx`, `429`, `401` (after refresh failure) | Batch may have partially or fully committed | Keep every event pending locally and retry with exponential backoff + jitter. Safe because `event_id` is deduplicated server-side. |
| `POST /events/batch` — `200` with `rejected_events` | Accepted/duplicate events stored; named events refused permanently | Delete accepted/duplicate events from the local queue; **park** every named rejected event locally with its `reason` (never retry it and never silently drop it). If counts don't match the batch size, keep the whole batch pending and retry. |
| `POST /events/batch` — `422 Unprocessable Entity` | Whole batch failed schema validation; nothing committed | Narrow down by sending one event at a time; park any individually rejected `422` event locally and deliver the rest. |
| `PATCH /activity-runs/{id}` — timeout, offline, `5xx` | Run may already be closed | Deliver queued evidence first, keep the pending finish stored locally, and retry `PATCH` with the same status. |
| `PATCH /activity-runs/{id}` — `409 Conflict` | Run already closed with a different terminal status | Clear the local pending finish and reload `GET /children/{id}/today` to reconcile with server state. |
| `PATCH /sessions/{id}` — timeout, offline, `5xx` | Session may already be ended | Keep the pending session end (`session_id`, `mood_after`) persisted locally and retry until HTTP 200. |
| `GET /children/{id}/today` — offline after restart | Server unreachable | If local storage holds an active in-progress run for this child, offer to resume it offline (queueing trials locally) alongside a **Reconnect** action and current sync status. |

## Support Diagnostics & Request IDs (B5)

- Every HTTP response carries an `X-Request-ID` header (allowed and exposed via CORS).
  - If the caller supplies a safe `X-Request-ID` matching `^[A-Za-z0-9._-]{1,64}$`, the server echoes it back and binds it to the request context.
  - Otherwise, the server generates a fresh UUIDv4 so malformed or overly long headers cannot break logs.
- `POST /events/batch` writes a structured PII-free outcome line to the `safar.sync` logger (`events_batch request_id=... role=... total=... accepted=... duplicates=... rejected=... reasons=...`).
  - Support can trace any partial or rejected sync by correlating `X-Request-ID` with the outcome counts and rejection reasons (`unregistered_activity`, `no_access`, `invalid_run_context`).
  - Child names, phone numbers, dates of birth, and raw event payloads are never logged.
- Per-child access decisions (`VIEW`, `PLAY`, `MANAGE`, `CLINICAL`) across `guardian`, `teacher`, `therapist`, and `admin` are enforced server-side on every request and recorded in `access_log` with the caller, child ID, action, and `granted` flag.

## Teacher Classes & Group Assignments (B02)

Teachers own private classes (`teacher_classes`) and rosters (`teacher_class_members`), and can assign a playable game to selected class members in one batch without breaking individual learner assignments (`POST /children/{child_id}/assignments`).

- `GET /classes`: returns the signed-in teacher's classes with `eligible_count` and `unavailable_count`, re-checking each member's current per-child `VIEW` access and `teacher_share` consent on every request.
- `POST /classes`: creates a teacher-owned class (`name`, 1–120 chars after trimming).
- `GET /classes/{class_id}`: returns the class roster. Eligible learners include `child_id`, `child_name`, `age_band`, `avatar`, and their teacher assignments. Revoked or consent-paused learners are masked as `{access_available: false, unavailable_reason: "access_unavailable"}` with `child_id`, `child_name`, `age_band`, and `avatar` set to `null` and `assignments: []` so zero private child data is exposed.
- `POST /classes/{class_id}/members`: adds a child (`child_id`) to the class after verifying the teacher holds active `PLAY` access and `teacher_share` consent; idempotent if the child is already in the class.
- `DELETE /classes/{class_id}/members/{member_id}`: removes a roster slot (including masked unavailable slots) and returns `204 No Content`.
- `POST /classes/{class_id}/assignments`: creates individual `PracticeAssignment` rows linked to `class_id` for the requested `child_ids` and playable `activity` (plus optional `due_date`).
  - Re-checks class membership, active per-child `PLAY` access, and `teacher_share` consent for every selected learner; returns `403` if any selected learner is no longer eligible.
  - Accepts an optional `Idempotency-Key` header (1–255 chars). Retrying with the same key and validated payload returns HTTP `201` with `replayed: true, created_count: 0` and the original assignments without inserting duplicates. Reusing the same key with a different payload returns HTTP `409 Conflict`.
  - Non-teacher accounts receive `403` on all `/classes` endpoints; another teacher's class returns `404`.

## Guardian Learning History (B03)

- `GET /children/{child_id}/learning-history` (guardian-only via `Access.MANAGE`, audited in `access_log`; teachers, therapists, admins, and other guardians receive `403`):
  - Optional query params: `days` (`1..365`, e.g. `7` or `30`) to filter timeline entries by recency, and `limit` (`1..100`, default `50`) to bound results (`has_more: bool`).
  - Returns exact `week1_completed_days` and `week1_total_days`, a guardian-safe `next_practice` summary (`phase`, `day_index`, `recheck_sequence`, `suggested_activities`, `pending_assignments`, `plan_modules`), a `baseline_summary` anchored strictly to the child's own baseline (never peer norms or therapist-only clinical notes), and newest-first `items`.
  - Each timeline item distinguishes `category` (`week1`, `assigned_practice`, `later_practice`, `recheck`) and `status` (`completed`, `skipped`, `stopped`, `assigned`), keeping existing `/recent-activities`, `/week1-progress`, and `/assignments` endpoints unchanged.

## Admin Staff Lifecycle and Review Workspace (B04)

All routes below require a current administrator account. An absent, expired or disabled session receives `401`. Authenticated guardians, teachers and therapists receive `403`.

| Method and path | Contract |
|---|---|
| `GET /admin/staff` | Accepts `search` (up to 200 characters), `role=teacher\|therapist\|admin`, `status=active\|deactivated`, `offset` (default 0) and `limit` (1–100, default 25). Returns `{items, total, offset, limit}` ordered by newest creation time, then ID. Names are searched case-insensitively. Phone lookup supports digits, formatted mobile numbers and the Pakistani local prefix. |
| `GET /admin/staff/summary` | Returns `{total, active, teachers, therapists, deactivated}`. Role counts include both statuses. |
| `POST /users` | Accepts `{name, phone, role}` and returns the existing `UserOut` with HTTP 201. Names are trimmed (1–200 characters), and Pakistani mobile numbers are normalized server-side. A duplicate phone receives `409` and invalid input receives `422`. The account signs in with the existing phone OTP flow. |
| `GET /admin/staff/{staff_id}` | Returns a staff account with `deactivated_by` and `deactivation_reason` when recorded. Non-staff and unknown IDs receive `404`. |
| `POST /admin/staff/{staff_id}/deactivate` | Accepts `{reason}` (1–1000 characters after trimming). Returns updated staff details. Repeating a completed deactivation returns its original details. Self-deactivation and last-admin deactivation receive `409`. |
| `GET /admin/reviews/queues` | Returns `{queues: []}` pending field and workflow approval. This response contains no child data. |

Directory items contain `id`, `name`, `phone`, `role`, `is_active`, `created_at`, `deactivated_at` and `can_deactivate`. Deactivation timestamps and history are nullable for accounts without a recorded deactivation. `can_deactivate` aids presentation. The server rechecks the acting administrator, staff eligibility and last-admin rule in the transaction.

Deactivation flips `users.is_active`, revokes the target’s refresh tokens, consumes all pending OTPs for the phone, and records the lifecycle action in one transaction. Access tokens depend on the live account check on every protected request. OTP verification and refresh issuance take the same user-row lock as deactivation. Disabled accounts cannot sign in via OTP. OTP request preserves the generic acknowledgement and skips delivery for a disabled account. Flutter retries a protected request at most once after token rotation. An unavailable refresh service preserves the local session for retry. A refused refresh or a second 401 clears credentials and returns to sign-in. Queued learning events stay on the device.

The `admin_actions` ledger stores actor and target IDs, the action, previous and new status, a timestamp, and a reason for deactivation. The existing permitted administrative review actions on `PATCH /safety-flags/{id}` and `PATCH /support-signals/{id}` append status history in the same transaction as the review. Their existing authorization and data contracts continue to apply. The new workspace omits legacy review payloads until the product owner approves specific queues, fields, actions and history. Audit records have no standalone public API.

### Compatible staff routes

The authenticated admin requirement also applies to the following routes. They share the same queries and state changes with the directory above.

- `GET /users` accepts `role`, `is_active`, `limit` (1–100, default 20) and `offset` (default 0). The active-first page includes `has_more` and deactivation metadata including `deactivated_by_name` and `deactivated_reason`.
- `POST /users/{id}/deactivate` accepts the same written reason. It preserves the earlier client's `422` for a guardian and `409` on repeat. The canonical admin route returns the original details on repeat. Neither retry changes state or writes a second action.
- `GET /users/{id}/audit` returns up to `limit` (1–100, default 50) lifecycle entries newest first. Each includes `id`, `target_user_id`, `actor_user_id`, `actor_name`, `action` (created or deactivated), `previous_status`, `new_status`, `reason` and `created_at`. Unknown and non-staff IDs receive `404`.
- Existing admin queue reads at `GET /safety-flags` and `GET /support-signals` filter by status with a limit of 1–200 (default 50). Their existence does not approve workspace display. No workspace queue keys are enabled.

## Admin Extensions: Access Audit Explorer (AD01) & Content Review (AD02)

All `/admin/*` endpoints strictly require `role == "admin"` (`403` for guardians, teachers, and therapists; `401` unauthenticated).

- **Access Audit Explorer (AD01):**
  - `GET /admin/audit-events`: unified newest-first read-only explorer over care-team grants & revocations (`care_team_grants`), staff account creations & deactivations (`admin_actions` and legacy `staff_audit_events`), and per-child access logs (`access_log`).
  - Supports filters: `action_type` (`grant_created | grant_revoked | staff_created | staff_deactivated | child_access`), `staff_user_id`, `child_id`, `date_from`, `date_to` (`422` if `date_from > date_to`), and bounded pagination (`limit` `1..100` default `25`, `offset >= 0`).
  - The database filters before counting and paging, with inclusive UTC dates and descending time and event ID. The response contains `items`, `total`, `offset`, `limit` and `has_more`. Child filters omit staff events. Actor and target names, role, IDs, outcome and relevant action detail are available to admins. Child references use opaque IDs. Child profiles, raw request paths, phone fields, review evidence and authentication data are excluded. Keep private information out of written reasons.
- **Activity Content Review & Publishing (AD02):**
  - `GET /admin/content-versions`: lists built-in bundled manifests (`source: "builtin"`, e.g. `2026.12.1`) and database-managed versions (`activity_content_versions`, `source: "database"`) with optional `activity` and `status` (`draft | approved | published`) filters plus readiness flags (`has_approved_locales`, `has_assets`, `ready_to_publish`).
  - `POST /admin/content-versions`: creates a `draft` version for a playable activity (`stars_not_clouds`, `watch_the_pond`, `which_word`, `copy_the_pattern`), cloning the current manifest's timing/assets/trial schema unless overridden, with strict `409` duplicate protection on `(activity, content_version)`.
  - `POST /admin/content-versions/{version_id}/approve`: requires a non-blank `note` (`1..500` chars) and verified approved locales (`en`, `ur`, `ur-Latn`) and assets (`422` for incomplete readiness, `409` unless still a draft). Records `approved_by`, `approved_at`, and `approval_note`.
  - `POST /admin/content-versions/{version_id}/publish`: row-locked (`FOR UPDATE`), requires `status == "approved"` with complete locales and assets (`409` if still draft or already published; DB `CHECK` constraint prevents bypassing approval). Published rows are immutable (`409` on any subsequent mutation).
  - Catalog integration: `GET /catalog/activities[/{activity}]`, `POST /activity-runs`, and `POST /children/{id}/assignments` resolve the newest DB-published version for an activity when present, while built-in `2026.12.1` and earlier published versions remain permanently fetchable by `?content_version=<ver>` so in-progress runs stay pinned to the version they started with.

## Teacher Extensions: Assignment Calendar (TE01) & Class Practice Coverage (TE02)

All `/teacher/*` endpoints strictly require `role == "teacher"` (`403` for guardians, therapists, and admins; `401` unauthenticated) and re-check live per-child grants and `teacher_share` consent on every request.

- **Assignment Calendar & Follow-ups (TE01):**
  - `GET /teacher/assignments`: lists the signed-in teacher's assignments across currently authorized learners, filterable by `bucket` (`all | upcoming | past_due | completed | cancelled`), `class_id` (ownership verified → `404`), `activity`, and inclusive `date_from` / `date_to` (due date or UTC creation date if unset, `422` for inverted dates). The default `all` bucket omits cancelled work. Revoked or consent-paused learners are never exposed. Each item includes `is_past_due`, `can_modify`, `unavailable_reason`, and its newest-first `history` of reschedule/cancel events.
  - `PATCH /teacher/assignments/{assignment_id}`: row-locked (`FOR UPDATE`), verifies ownership (`404`), active grant + `Access.PLAY` + `teacher_share` consent (`403` with reason if revoked/paused), and pending status (`409` if completed or cancelled). Updates `due_date`, records a `rescheduled` row in `practice_assignment_events`, and reflects the new date immediately on the child's `GET /children/{id}/today`.
  - `POST /teacher/assignments/{assignment_id}/cancel`: same ownership, lock, access, and pending-status checks. Marks `cancelled_at` / `cancelled_by` and records a `cancelled` row in `practice_assignment_events`. Cancelled assignments immediately leave active lists (`GET /teacher/assignments`, `GET /children/{id}/today`, `GET /children/{id}/assignments`, and pending items in `GET /children/{id}/learning-history`) and cannot start new runs (`403`), while completed runs and Week 1 progress remain untouched.
- **Class Practice Coverage (TE02):**
  - `GET /teacher/practice-coverage`: summarizes non-cancelled assignments across currently authorized learners with optional `class_id`, `activity`, and `date_from` / `date_to` (`422` if inverted) filters.
  - Returns task-completion counts only (`assigned_total`, `completed_total`, `pending_total`, `past_due_total`, `by_game`, and `follow_ups`), deduplicating completed runs per assignment so replayed syncs never double-count. Never exposes child skill scores or learner rankings.
  - Both teacher lists use the same date rule. The calendar accepts `{due_date, reason?}` with a nullable date, and cancellation accepts an optional `{reason}`. Reasons are at most 500 characters. Group assignment retries match the original payload and report the current due date and status, including `cancelled`.

## Therapist Extensions: Practice Goals (TH01) & Guardian Practice Notes (TH02)

All therapist endpoints enforce per-child `Access.CLINICAL` with `roles=("therapist",)` (recorded in `access_log`; ungranted or revoked therapists, guardians, teachers, and admins receive `403`, unauthenticated `401`). All guardian shared-note endpoints enforce `Access.MANAGE` with `roles=("guardian",)`.

- **Practice Goals & Follow-up Dates (TH01):**
  - `GET /children/{child_id}/practice-goals`: optional `status` filter (`open | reviewed`). Returns goals with author/last-updated-by names, follow-up due state, and newest-first change `history` (`created`, `updated`, `reviewed`, `reopened`).
  - `POST /children/{child_id}/practice-goals`: creates an open learning goal (`title` 1–200 chars, optional validated published `suggested_activity`, optional `follow_up_date`, optional `note`). Completely separate from automated 6-week `rechecks` and saved `plans`.
  - `PATCH /children/{child_id}/practice-goals/{goal_id}`: row-locked (`FOR UPDATE`), edits fields or transitions `open` ↔ `reviewed` while preserving full append-only history (`practice_goal_events`).
- **Guardian Practice Notes (TH02):**
  - `GET/POST /children/{child_id}/practice-notes`: therapist-only list and draft creation (`what_helped` 1–1000 chars, `try_next` 1–1000 chars, optional published `activity`). New notes always start as private `draft` and remain invisible to guardians. Strictly isolated from `safety_flags`, `support_signals`, and `tutor_turns`.
  - `PATCH /children/{child_id}/practice-notes/{note_id}`: draft-only update (`409` once shared).
  - `POST /children/{child_id}/practice-notes/{note_id}/share`: explicit row-locked share action (`draft` → `shared`, stamps `shared_by` and `shared_at`, appends `shared` event; `409` if already shared).
  - `GET /children/{child_id}/shared-practice-notes` (guardian-only) and `shared_notes` on `GET /children/{child_id}/learning-history`: returns **only** `status == "shared"` notes for that child (`author_name`, `activity`, `what_helped`, `try_next`, `shared_at`), never drafts or internal history.

## Consent-Checked Audio Capture & Upload (B05)

Raw audio bytes live exclusively in MinIO/S3 object storage (never in PostgreSQL profile tables; Rule #6). Default recording format is Whisper-compatible **16 kHz mono 16-bit PCM WAV (`audio/wav`)** (allowlist: `audio/wav`, `audio/x-wav`, `audio/wave`, `audio/mp4`, `audio/m4a`, `audio/webm`, `audio/ogg`; max 10 MB, max 120 s). No public audio playback/download route is exposed.

- `GET /children/{child_id}/audio-consent` (`Access.PLAY`): returns live `{audio_consent_active, allowed_activities, default_content_type, max_bytes, max_duration_ms}` so clients can offer a calm neutral skip path before requesting microphone permission.
- `POST /media/upload-url` (`Access.PLAY`, `201`): validates child, run ownership, audio-enabled activity (`speak_this_line`, `name_the_picture`, `retell_the_story` → `422` otherwise), allowlisted audio MIME type (`422`), and live `consent.audio == true` (`403`). Accepts optional `clip_key` (`1..128` chars) backed by `UNIQUE (activity_run_id, clip_key)`: retrying with the same `clip_key` reuses the original `media_object_id` and `storage_key` without creating a second attachment (`already_attached: true` once linked).
- `PUT /media/{media_object_id}/content` (`Access.PLAY`, `200`): consent-checked direct proxy upload to MinIO/S3 (works cleanly from Chrome and Android USB without MinIO CORS/port forwarding), enforcing live consent, MIME allowlist, and the 10 MB cap (`413`).
- `POST /media/{media_object_id}/attach` (`Access.PLAY`, `200`): row-locked (`FOR UPDATE`), re-checks live `consent.audio == true` a second time (if revoked mid-upload, purges the MinIO/S3 blob, marks the row `abandoned`, and returns `403`), verifies the object exists in MinIO/S3 (`409` if missing), and links it (`status = "attached"`). Retrying `/attach` is idempotent.
- `POST /admin/media/cleanup-unlinked` (admin-only): abandons expired `pending` uploads (`expires_at < now`) and deletes their unattached blobs from object storage.
