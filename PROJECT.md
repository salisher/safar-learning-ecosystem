# PROJECT.md: Learning Ecosystem

> The living context file for this repo. Read this first, whether you are a human or an AI coding assistant (Claude Code, Copilot, Cursor).
> Product requirements are in `PRD.md`. **This file covers how it is built and where it currently stands.** Update the Status, Decisions and Build Log sections every time something is built or changed.
> Tip: if you use Claude Code, copy or symlink this file as `CLAUDE.md` so it loads automatically.

---

## 1. What we are building (one paragraph)

A learning app for children with ADHD, autism and low self-esteem. **It is not a diagnostic tool** — it never outputs diagnosis labels. Setup is a 2–3 minute **onboarding** of simple context questions (name, date of birth, area, school or home school). There is **no intake survey**. A 7-day game-based first week logs behavioural signals. These become a **needs profile** (skill scores + confidence, **never diagnosis labels**). A rules-based **plan engine** assigns 1–3 weighted modules (Focus & attention, Speech & language, Social-emotional, Confidence builder, Routine & sensory) — this five-module set is, and has always been, the actual intervention. Once week 1 is complete, delivery of that intervention is via an AI **tutor agent** that adapts content live within the plan's module weights (see §12); week 1 itself stays fully scripted and agent-free so every child's baseline is measured under the same conditions. The app re-evaluates every 6–8 weeks against the child's own baseline. Parents, teachers and therapists have dashboards, and serious signals go to a human for referral.

## 2. Non-negotiable rules (apply to all code)

1. **Scores, not labels.** No field, API response or UI string may contain a diagnosis (ADHD, autism, etc.) as a child attribute.
2. **No activity without evidence.** Every activity must emit events mapped to at least one skill dimension.
3. **Baseline, not norms.** Progress = change from the child's own baseline. Never rank children against each other.
4. **Week 1 is the gate.** Program modules stay locked until week 1 is complete.
5. **No fail states.** Skips and quits are comfort signals, not errors. Rewards are for effort.
6. **Consent first.** Check consent before storing audio/video. Raw media lives in object storage, linked by ID, never inside profile tables.
7. **Explainable.** Every score and plan stores which events and rules produced it.
8. **Humans in the loop.** Referrals and plan overrides require a human action. Log them.
9. **Idempotent events.** Clients generate `event_id` (UUID). The server de-duplicates.
10. **Onboarding is context, not assessment.** Onboarding answers never set skill scores or priors. They only set age band, language, reading level and school link. Keep it at 2–3 minutes: no new onboarding question without a reason written in the Decision log.

## 3. Architecture

```
┌──────────────────────┐        HTTPS/JSON         ┌───────────────────────────┐
│  Flutter app         │  ───────────────────────▶ │  FastAPI backend          │
│  (child + parent)    │   /events/batch, /today   │  ├─ api/  (routers)       │
│  Flame games, Rive   │                           │  ├─ scoring/ (events→skills)
│  offline event queue │  ◀─────────────────────── │  ├─ plan_engine/ (rules)  │
└──────────────────────┘      plans, profile       │  ├─ speech/ (Whisper etc.)│
                                                   │  └─ safety/ (flags)       │
┌──────────────────────┐                           └─────┬──────────────┬──────┘
│  Dashboards          │  ◀──── /profile, /plans ────────┘              │
│  parent/teacher/     │                           ┌─────▼─────┐  ┌─────▼──────┐
│  therapist           │                           │ Postgres  │  │ MinIO / S3 │
└──────────────────────┘                           │ (profile  │  │ (raw audio │
                                                   │  store)   │  │  & video)  │
                                                   └───────────┘  └────────────┘
```

**Data flow:** onboarding (context only) → week-1 default schedule → activity → events → `signal_events` → scoring → `skill_scores` → plan engine → `plans` → app shows today's activities → repeat.

## 4. Tech stack

| Layer | Choice | Notes |
|---|---|---|
| Backend | Python 3.12, FastAPI, Pydantic v2 | OpenAPI at `/docs` is the contract with the Flutter team |
| DB | PostgreSQL 16, SQLAlchemy 2, Alembic | JSONB for event payloads |
| Storage | MinIO (dev) / S3 (prod) | audio, video |
| Speech | openai-whisper or faster-whisper; wav2vec2 | Phase 3 |
| Tests | pytest, httpx | fake-child fixtures for rules |
| Lint/format | ruff, black, mypy | |
| App | Flutter 3.x, Dart, Flame, Rive/Lottie, dio, drift/sqflite (offline queue) | owned by the Flutter developer (current; interns may choose another stack, decision log 2026-11-30) |
| Dev infra | Docker Compose | api + postgres + minio |

## 5. Repo layout (target)

```
learning-ecosystem/
├── PRD.md
├── PROJECT.md              ← this file (also CLAUDE.md)
├── docker-compose.yml
├── .env.example
├── backend/
│   ├── pyproject.toml
│   ├── alembic/
│   ├── app/
│   │   ├── main.py
│   │   ├── config.py
│   │   ├── db.py
│   │   ├── models/         # SQLAlchemy tables
│   │   ├── schemas/        # Pydantic request/response + event schema
│   │   ├── api/            # routers: onboarding, children, consent, sessions, events, plans, profile
│   │   ├── onboarding/     # field list, validation, age-band logic
│   │   ├── scoring/        # per-activity extractors → skill dimension scores
│   │   ├── plan_engine/    # rules.py, engine.py
│   │   ├── week1/          # schedule, gate logic
│   │   ├── speech/         # Phase 3
│   │   └── safety/         # serious-signal flags
│   └── tests/
│       ├── fixtures/       # fake children + event streams
│       ├── test_events.py
│       ├── test_scoring.py
│       └── test_plan_engine.py
├── app/                    # Flutter project (Flutter developer)
├── docs/
│   ├── skill-dimensions.md # from Phase 0
│   ├── activity-signal-map.md
│   └── api-contract.md     # notes on top of OpenAPI
└── research/               # Phase 0 interview notes (no personal data)
```

## 6. Core domain model

### Skill dimensions (12 keys, adopted 2026-10-19)

From `docs/activity-map-research.md`; the code's source of truth is `backend/app/scoring/dimensions.py`. 9 are scored in week 1, 2 are audio-captured and scored later, 1 is reserved.

| key | Name | Week-1 status | Week-1 sources |
|---|---|---|---|
| `sustained_attention` | Sustained attention | scored | Watch the pond ×2 (clean trials) |
| `impulse_control` | Impulse control | scored | Stars not clouds ×2 |
| `working_memory` | Working memory | scored | Copy the pattern ×2 (`wm_visuospatial`), Follow instructions (`wm_verbal`) |
| `auditory_comprehension` | Listening comprehension | scored | Story and questions; Follow instructions if the vocabulary check passes |
| `reading_comprehension` | Reading comprehension | scored for readers only | Read and answer (decoding-gated; below sentence level = no score) |
| `speech_perception` | Hearing sound contrasts | scored | Which word? |
| `emotion_recognition` | Emotion recognition | scored | How does she feel? ×2 |
| `social_problem_solving` | Social problem solving | scored | What would you do? (once the reviewer-panel rubric exists) |
| `self_confidence` | Confidence & persistence | scored (provisional composite) | Oops try again ×3; About me and Level choice once their content exists |
| `articulation` | Articulation / phonology | captured, scored later | Name the picture audio |
| `expressive_language` | Expressive language | captured, scored later | Speak this line, Name the picture, Retell the story audio |
| `social_communication` | Conversation & turn-taking | reserved | none in week 1 (after the Phase 3 speech pipeline) |

Not dimensions: `distractibility` is the `distractor_cost` evidence sub-score of `sustained_attention`, and sensory comfort is a comfort-preferences profile, not a score (the old `sensory_regulation` key is gone).

Confidence = estimated reliability: a reference reliability r₀ at n₀ trials, adjusted to the child's trial count with Spearman–Brown, times data-quality factors, with every component in `evidence` (`scoring/common.py`). So `confidence ≥ 0.5` means "estimated reliability ≥ .5". All r₀/n₀ values are tagged [LIT]/[DP] placeholders until the test-retest pilot.

### Modules

`focus_attention`, `speech_language`, `social_emotional`, `confidence_builder`, `routine_sensory`

### Event schema (v0; the most important contract)

```json
{
  "event_id": "uuid (client-generated)",
  "child_id": "uuid",
  "session_id": "uuid",
  "activity_run_id": "uuid",
  "activity": "stars_not_clouds",
  "activity_version": "1.0.0",
  "event_type": "stimulus_shown | tap | response | audio_captured | skip | quit | retry | hint | mood | setting_changed | complete",
  "ts_client": "ISO-8601",
  "payload": { "target": "cloud", "correct": false, "reaction_ms": 412 }
}
```

- `payload` is free-form JSON per activity. Its shape is documented in `docs/activity-signal-map.md`.
- The server adds `ts_server`. Reject events whose `activity` is not registered.

### Onboarding (replaces the intake survey; 2–3 minutes)

One question per screen, Urdu or English, phone-friendly. Draft field list (final list is open decision D7):

| Field | Type | Required |
|---|---|---|
| consent (terms + audio + video toggles) | bool ×3 | yes |
| guardian name, relationship (mother/father/guardian/teacher) | text, enum | yes |
| guardian phone (login/OTP) | phone | yes |
| child name / nickname | text | yes |
| child date of birth | date | yes |
| area / city | enum + "other" | yes |
| schooling: `school` or `home_school` | enum | yes |
| school name, class/grade | text/fk, enum | if `school` |
| home languages | enum[] | yes |
| gender | enum | no |
| avatar | enum | no (child can pick on Day 1) |

What onboarding drives: `age_band` (from DOB) → content + starting difficulty; `home_languages` → UI language and voice lines; `schooling` → whether a teacher link/dashboard is offered. It drives **nothing** in scoring or activity order.

### Tables (v0)

| Table | Key columns |
|---|---|
| `guardians` | id, name, relationship, phone, locale, created_at |
| `children` | id, guardian_id, name, date_of_birth, gender?, area, schooling (school/home_school), school_id?, grade?, home_languages[], avatar?, onboarded_at, created_at |
| `schools` | id, name, area |
| `consents` | id, child_id, guardian_id, version, audio bool, video bool, teacher_share bool, granted_at, revoked_at? |
| `teacher_inputs` (optional, later) | id, child_id, teacher_id, notes jsonb, submitted_at |
| `sessions` | id, child_id, started_at, ended_at, device_info jsonb, mood_before? / mood_after? (valence −2..+2, context only, never scored) |
| `activity_runs` | id, session_id, activity, activity_version, day_index?, trial_order? (resumable Week 1 Stars), status (started/completed/skipped/quit), started_at, ended_at |
| `signal_events` | event_id PK, activity_run_id, child_id, event_type, ts_client, ts_server, payload jsonb, source (game/agent), model?, prompt_version? (both set iff agent) |
| `media_objects` | id, child_id, activity_run_id, kind (audio/video), storage_key, consent_id, created_at |
| `skill_scores` | id, child_id, dimension, score 0–100, confidence 0–1, is_baseline bool, evidence jsonb, computed_at |
| `plans` | id, child_id, version, status (active/superseded), rationale jsonb, created_by (engine/therapist), created_at |
| `plan_modules` | plan_id, module, weight |
| `week1_progress` | child_id, day_index, completed_at |
| `safety_flags` | id, child_id, rule, evidence jsonb, status (open/reviewed/referred/dismissed), reviewer_id?, updated_at |
| `support_signals` | id, child_id, kind (speech_concern/sensory_need), origin (guardian/teacher/therapist/app_pattern), status (pending_review/confirmed/dismissed), submitted_by?, note?, evidence jsonb, reviewer_id?, reviewed_at?, created_at, updated_at |
| `users` | id, role (guardian/teacher/therapist/admin), phone (unique, login), name?, guardian_id? (guardians only), is_active, created_at |
| `otp_codes` | id, phone, code_hash (HMAC), attempts, expires_at, used_at?, created_at |
| `admin_actions` | id, admin_id (users FK), target_id, action, previous_status?, new_status, reason?, at (UTC) |
| `staff_audit_events` | legacy lifecycle rows with actor, target, action, reason and timestamp. Read with `admin_actions` |
| `activity_content_versions` | unique activity/version, payload version, locales, timing, assets, trial schema, status, creator, approver, note, publisher and timestamps |
| `practice_assignments` | grant, optional class and batch key, activity, pinned payload/content versions, due date, cancellation time and actor, update time |
| `practice_assignment_events` | assignment, actor, action, previous/new due dates, optional reason and timestamp |
| `refresh_tokens` | id, user_id, token_hash (HMAC), expires_at (90 days), revoked_at?, created_at — one per device sign-in, rotated on every use |
| `care_team_grants` | id, child_id, user_id, role (teacher/therapist), granted_by, granted_at, revoked_at? |
| `access_log` | id, user_id?, role, child_id, access (view/play/manage/clinical), method, path, granted, at — every human access to a child's data, refusals included (D6) |
| `tutor_turns` | id, child_id, conversation_id, module?, speaker (child/tutor), text, language (ur/roman/en), handled_by (model / template:<name>), model?, prompt_version?, safety jsonb, input/output_tokens?, created_at, review_rating?, review_note?, reviewed_by?, reviewed_at? — admin-readable only |
| `rechecks` | id, child_id, sequence, due_at, created_at, completed_at? (one open per child) |
| `guardian_notices` | id, child_id, kind (learning_struggle), activity, area (skill key), created_at, read_at? |

Sessions and activity runs optionally store a caller-scoped start-key hash and a validated payload hash for retrying creation.

### API (v0)

| Method | Path | Purpose |
|---|---|---|
| POST | `/onboarding` | one call: guardian + child + consent (the whole 2–3 min flow) |
| GET | `/onboarding/options` | bearer required for all options, school search via trimmed `q` (default minimum 3 characters, maximum 20 results) |
| PATCH | `/children/{id}` | edit onboarding answers later |
| POST | `/children/{id}/consent` | update consent |
| POST | `/children/{id}/teacher-input` | optional, later |
| POST | `/sessions` | start session, with optional `Idempotency-Key` for retries |
| PATCH | `/sessions/{id}` | end session, mood after |
| POST | `/activity-runs` | start activity, with optional `Idempotency-Key` for retries and optional `trial_order` for resumable Week 1 Stars v2 runs |
| PATCH | `/activity-runs/{id}` | complete/skip/quit |
| POST | `/events/batch` | ingest events (idempotent); the response lists each refused event with a reason (`unregistered_activity`, `no_access`) |
| GET | `/children/{id}/today` | activities for today (week-1 schedule or plan), plus Week 1 `reoffer`, `finished_activities`, and optional `resumable_run` |
| GET | `/children/{id}/week1-progress` | guardian reads the actual completed day indices (in ascending order) and total scheduled days for their child |
| GET | `/children/{id}/profile` | skill scores + confidence + history |
| POST | `/children/{id}/score` | (internal/dev) recompute scores |
| GET | `/children/{id}/plan` | current plan + rationale |
| PUT | `/children/{id}/plan` | therapist override |
| POST | `/media/upload-url` | pre-signed URL (checks consent) |
| POST | `/children/{id}/support-signals` | guardian/teacher speech concern, guardian/therapist sensory input (later, optional; never onboarding) |
| GET | `/children/{id}/support-signals` | list a child's support signals |
| PATCH | `/support-signals/{id}` | human review: confirm/dismiss, reviewer logged (rule #8) |
| POST | `/auth/otp/request`, `/auth/otp/verify` | phone OTP login; an unknown phone becomes a guardian account |
| POST | `/auth/refresh` | trade a refresh token for a new access + refresh pair (rotates; replaying a spent token signs the user out everywhere) |
| POST | `/auth/logout` | revoke this device's refresh token |
| GET | `/auth/me` | the signed-in user |
| GET | `/me/children` | the children the caller can see (guardian: own; teacher/therapist: granted), for the app's child picker; each one is access-checked and logged |
| POST | `/users` | admin creates a teacher, therapist, or admin and records an audit action |
| GET | `/admin/staff`, `/admin/staff/summary` | paginated staff directory and live staff totals |
| GET | `/admin/staff/{staff_id}` | staff account and deactivation history |
| POST | `/admin/staff/{staff_id}/deactivate` | deactivate a staff account with a reason and revoke its refresh tokens |
| GET | `/users`, `/users/{id}/audit` | compatible staff directory and account history |
| POST | `/users/{id}/deactivate` | compatibility route for the same staff transition |
| GET | `/admin/audit-events` | admin-only access and staff timeline |
| GET/POST | `/admin/content-versions` | list content history or create a draft |
| POST | `/admin/content-versions/{id}/approve`, `/admin/content-versions/{id}/publish` | admin review and immutable publication |
| GET | `/teacher/assignments`, `/teacher/practice-coverage` | calendar and eligible assignment totals |
| PATCH | `/teacher/assignments/{id}` | change or clear the due date |
| POST | `/teacher/assignments/{id}/cancel` | cancel pending practice |
| GET | `/admin/reviews/queues` | admin workspace queue availability |
| POST/GET/DELETE | `/children/{id}/care-team[/{grant_id}]` | guardian gives/lists/revokes teacher or therapist access |
| GET | `/children/{id}/access-log` | guardian reads who accessed their child's data |
| GET | `/sessions/{id}/struggle` | tier-1 struggle: activities to ease off this session |
| GET | `/children/{id}/notices`, POST `/children/{id}/notices/{nid}/read` | guardian learning-struggle notices |
| POST | `/children/{id}/tutor/messages` | one tutor turn (flagged off by default; after week 1 only) |
| GET | `/tutor/conversations/{cid}` | admin reads a transcript |
| PATCH | `/tutor/turns/{id}/review` | admin rates a tutor reply (adult trial) |
| GET/PATCH | `/safety-flags[/{id}]` | admin safety-flag queue and review (reviewed/referred/dismissed) |
| GET | `/support-signals?status=` | admin support-signal queue |

Auth (built 2026-10-29): phone-OTP login, bearer JWT carrying only the user id; role and access are re-read on every request. Access per child (`app/auth/access.py`): guardian = own children (view, play, manage); teacher = a guardian's care-team grant while consent `teacher_share` is on (view, play); therapist = a grant (view, clinical); admin = all children (view, clinical), never onboarding answers or consent. Every check is written to `access_log`. Tests run as an internal `system` principal unless marked `@pytest.mark.auth`.

For `POST /onboarding`, age and school validation return HTTP 422 with a `detail` list. Each error has a field path in `loc`, an English fallback in `msg`, and the rejected field value in `input`. Use `type` as the translation key. The codes are `age_out_of_range` and `date_of_birth_in_future` on `date_of_birth`, `school_required` on `school_name` when neither school field is supplied, and `school_not_found` on `school_id`. The age range error also includes `ctx.age`, `ctx.min_age`, and `ctx.max_age`.

### Plan engine (v0 rules; example shape)

```python
# plan_engine/rules.py
RULES = [
    Rule("low_attention",   when=lambda p: p.low("sustained_attention") or p.low("impulse_control"), add={"focus_attention": 1.0}),
    Rule("speech_need",     when=lambda p: p.has_confirmed("speech_concern"), add={"speech_language": 1.0}),
    Rule("social_need",     when=lambda p: p.low("social_problem_solving") or p.low("emotion_recognition"), add={"social_emotional": 1.0}),
    Rule("confidence_need", when=lambda p: p.low("self_confidence"), add={"confidence_builder": 1.0}),
    Rule("sensory_need",    when=lambda p: p.has_confirmed("sensory_need"), add={"routine_sensory": 0.5}),
]
# p.low(dim) = score < 40 AND confidence >= 0.5 (confidence = estimated reliability)
# p.has_confirmed(kind) = a confirmed support_signals row of that kind (2026-10-19):
#   speech_concern from a guardian/teacher, confirmed by a human reviewer — never low speech_perception;
#   sensory_need from a guardian/therapist (confirmed on arrival) or an app_pattern a human confirmed.
# Normalise → keep top 3 → weights sum to 1 → store the rules that fired as the rationale.
# Fallback when nothing fires: confidence_builder 0.5 + focus_attention 0.5.
```

The thresholds are placeholders. Tune them with Phase 0 input and pilot data.

## 7. Conventions

- Python: type hints everywhere, ruff + black, Pydantic schemas for all I/O, no business logic in routers (keep it in `scoring/`, `plan_engine/`, `week1/`).
- Activity keys: `snake_case`, versioned (`activity_version`). Changing a payload shape means bumping the version.
- Migrations: one Alembic migration per schema change, never edit an applied one.
- Tests: every scoring extractor and rule needs a fake-child test. Scoring must be deterministic.
- Commits: `feat:`, `fix:`, `chore:`, `docs:`, `test:`.
- Never commit real child data, audio or `.env`.
- Wording: UI and API text says "skill", "area to practise", "strength". Never "disorder", "symptom" or "diagnosis".

## 8. Local setup (fill in as it's built)

```bash
cp .env.example .env
docker compose up -d            # postgres + minio
cd backend
python -m venv .venv && source .venv/bin/activate
pip install -e ".[dev]"
alembic upgrade head
python -m app.auth.create_admin +923001234567 "Your Name"   # first admin account
uvicorn app.main:app --reload   # http://localhost:8000/docs
pytest
python -m app.jobs.daily        # once a day (cron): re-checks, struggle flags, notices
# Tutor: TUTOR_ENABLED=true (and TUTOR_CONFIDENCE_TRIAL=true for the module trial).
# LLM_PROVIDER=fake works in development; for Bedrock set LLM_PROVIDER=bedrock,
# BEDROCK_MODEL_ID and BEDROCK_REGION, with AWS credentials in the usual places.
# In development, POST /auth/otp/request returns the code as dev_code.
```

## 9. Working with the Flutter developer

- Contract = OpenAPI at `/docs` + `docs/activity-signal-map.md` (event payload per activity).
- They can build against mock JSON before the API is live.
- Acceptance for each activity: the events it emits match the signal map exactly. Check it in `signal_events`.
- App responsibilities: games, animation, character, mic recording, sensory settings, offline queue with retry, locale.

## 10. Open decisions (mirror of PRD §11)

- [x] D1 Language: resolved 2026-10-05 — both Urdu and English; Urdu means both Urdu script and Roman Urdu (see decision log)
- [x] D2 Target age range: resolved 2026-10-05 — 5–12 (briefly logged as 5–18 earlier the same day; revised)
- [x] D3 Platform first: resolved 2026-10-05 — Android tablet
- [x] D4 Conversation partner: resolved 2026-09-29 — mixed per activity (see decision log)
- [x] D5 Dashboards: resolved 2026-10-05 — Flutter (web); stack reopened 2026-11-30 — the interns choose the frontend stack (see decision log)
- [ ] D6 Hosting and data residency — access model resolved 2026-10-05 (see decision log); server country still open
- [x] D7 Final onboarding field list: resolved 2026-10-05 — keep gender; every option list kept to the minimum actually needed
- [ ] D8 LLM hosting for the tutor: hosting model resolved 2026-10-26 — paid LLM API with zero data retention for now (see decision log); provider and model still open (leading candidate: AWS Bedrock), pending an Urdu/Roman-Urdu/safety eval and a check of each provider's terms for under-13 users — architecture must keep the model layer swappable

## 11. Decision log

Record every decision here with its date and reason.

| Date | Decision | Why |
|---|---|---|
| 2026-12-21 | Authenticate the entire options endpoint. Pending team confirmation, configuration can only tighten the default 3-character minimum and 20-school maximum. | Guardians already sign in before setup. Empty queries must never list guardian-entered schools. |
| 2026-09-23 | Backend = Python / FastAPI / Postgres | ML/speech is in Python; owner knows Python; OpenAPI contract for Flutter |
| 2026-09-23 | Rules-based plan engine before ML | Explainable, no training data yet |
| 2026-09-23 | First vertical: Stars not clouds, then Speak this line | No ML/mic needed to prove the loop; speech is Phase 3 |
| 2026-09-24 | Intake survey replaced by 2–3 min onboarding (name, DOB, area, school/home school, etc.) | Lower setup friction; needs info comes from week-1 play only; the week-1 order is the same for every child |
| 2026-09-29 | Product direction: the app is a tutoring application — an AI agent-based tutor whose profile comes from week-1 play, using the games/API as tools, adapting delivery to the child's weak areas. Rule #8 (referrals and plan overrides require a human action) stays as-is under this direction. | Owner's original intent, only now made explicit; rule #8 is a written safety boundary for a vulnerable population, not a delivery-capability question, so agent capability doesn't change it — confirmed explicitly rather than assumed |
| 2026-09-29 | Interest-based content personalization uses a curated template library (~15–20 pre-authored, pre-reviewed themes the agent matches/fills), not open per-child generation | Research found reskinning isn't automatically score-neutral even with mechanics held fixed (stimulus salience/preference independently moves RT/accuracy in autism and ADHD specifically); a small reviewed set is what bounds hallucination, stereotyping, and makes per-template validation tractable — matches the only pattern industry precedent (Khanmigo, Duolingo Max) actually uses |
| 2026-09-29 | No item wording, question structure, or scoring formula from any established clinical screening instrument (M-CHAT-R/F, SCQ, CAST, AQ-Child/Adolescent, SRS-2) may be used as a template for our own onboarding, activities, or scoring — even loosely | 3 of 5 are fully commercial/publisher-controlled (SCQ, SRS-2, AQ-family for commercial use — WPS, Mapi/ePROVIDE); the 2 "free" ones (M-CHAT-R/F, CAST) still forbid modification. Infringement risk aside, also consistent with rule #1 — this app is deliberately not a diagnostic instrument |
| 2026-09-29 | `signal_events` gets a `source` field (`game`/`agent`, plus `model` and `prompt_version` when agent-sourced); scoring extractors treat agent-sourced events as provisional until validated against therapist/teacher ratings, never as immediate ground truth | Team review caught a real gap: nothing distinguished a game-produced event from an agent-produced one, so an agent emitting e.g. a dialogue outcome would become a permanent `skill_score` with no trace an LLM judged it — contradicting §12's own rule that agent social-emotional judgment must not silently become a score |
| 2026-09-29 | Week 1 stays fully scripted and agent-free; the tutor agent's activity-selection/adaptation role begins only once week 1 is complete | Baseline comparability (rule #3) requires every child to be measured under the same conditions; letting the agent influence week 1 would make day-7 baselines incomparable across children |
| 2026-09-29 | Tutor architecture adds an explicit Learner State layer (skill estimate + confidence + evidence_count + engagement/persistence, tracked separately from skill) and an Adaptive Policy layer between it and the agent: `Events → Scoring → Learner State → Adaptive Policy → Tutor Agent`. The agent picks only within the set of activities/actions the Adaptive Policy allows, and every pick is logged with a rationale | Proposed in a teammate's architecture review; makes "the agent stays within the plan's module weights" true by construction rather than by prompt instruction — same enforcement principle as rule #8's tool-omission, applied one layer up |
| 2026-09-29 | Safety spec for live tutor dialogue expanded beyond a denylist: pre-publication output check (not just banned words), a disclosure path routing revealed harm/distress to a human under rule #8, handling of children pushing the agent off-topic or attempting to manipulate it, session time limits, explicit mitigation for emotional dependence on the tutor (a specific risk for this app's low-self-esteem population), clear AI disclosure to both child and parent, and a check of the LLM provider's terms and data-retention policy for a product used by minors | None of this was in the original tutor-agent design; a denylist alone is not an adequate safety layer for live AI talking to vulnerable children |
| 2026-09-29 | Adopted sequencing: first tutor-agent work is a `confidence_builder`-only spike behind a feature flag, tested with adults before any child — run in parallel with, not blocking on, closing existing blockers (API auth/roles are stubbed open; no FKs yet from `signal_events`/`skill_scores`/`plans`/`sessions`/`week1_progress` to `children`; nothing calls `flag_serious_signals()`; Phase 0 interviews haven't started) | Team review's recommendation: the tutor is a large new system layered on a backend that doesn't yet enforce its own existing safety/auth guarantees; de-risk with the smallest slice before committing further |
| 2026-09-29 | Corrected: earlier design discussion implicitly assumed live open-mic conversation for the tutor without resolving open decision D4 (conversation partner). Reverted to unresolved — D4 stays open in §10. Default until decided: tutor dialogue activities are text/tap-choice only; voice stays scoped to its original Phase 3 plan | A silent reversal of an open decision was caught by team review; a call with real cost/privacy/offline/minors-ToS consequences needs an explicit owner decision, not an inherited assumption |
| 2026-09-29 | "Tutor" scope, pending confirmation: default is the five skill modules only (coaching on focus/speech/social/confidence/sensory-regulation) — not school-subject/curriculum teaching, which would be a materially larger, unresearched scope change | Flagged by team review; needs a one-sentence resolution from the owner, logged here once given |
| 2026-09-29 | **D4 resolved: mixed, per activity.** Most tutor dialogue activities (`what_would_you_do`, `about_me`, `story_and_questions`, etc.) are text/tap-choice only — no live voice understanding, no new consent, stays offline-tolerant. The activities already scoped for audio capture before the tutor-agent direction existed (`speak_this_line`, `chat_with_a_character`) keep that original Phase 3 plan, scored once the speech pipeline lands — not a new decision for those. | Owner's call. Avoids a blanket voice-vs-text choice: most of the tutor's new dialogue surface stays low-risk, while the activities that already needed audio keep the scope they always had |
| 2026-10-05 | **Tutor scope resolved: skill modules + school subjects + open learning.** The tutor covers the five skill modules, the 12 primary subjects taught on the owner's LMS (template-supported, same curated-template principle as the 2026-09-29 personalization decision), and anything else the student wants to learn via open chatbot-style conversation (non-template). Conditions: (a) open chat gets the full safety layer (pre-publication output check, age-banded topic limits for 5–12) — "like a regular chatbot" never means unfiltered; (b) learning difficulties the agent identifies in conversation may be added to the profile, but only as agent-sourced, provisional evidence (`source="agent"`), worded as skills/areas to practise (rule #1), and never touching the week-1 baseline (rule #3); (c) subject learning needs its own per-subject/per-concept mastery tracking alongside — not inside — the 12 skill dimensions | Owner's call. Supersedes the 2026-09-29 "five modules only" default. Open topics remove the bounded-content guarantee the template library gave, so the output check becomes the primary safety layer rather than a backstop; subject concepts ("fractions") are a different construct from skill dimensions ("working memory") and would corrupt `skill_scores` if mixed in. Pending from owner: the 12 subject names and whether lesson content can be sourced from the LMS |
| 2026-10-05 | **LMS is the lesson-content source.** Subject content comes straight from the owner's LMS. The 12 subjects = Pakistan's core school subjects (maths, science, English, Urdu, etc. — exact list to be confirmed) + four custom subjects: **AI Mind**, **Media Mind**, **Social and Emotional Learning**, **Environmental Literacy**. Open question: how the SEL *subject* relates to the existing `social_emotional` skill *module* (likely: SEL lessons are content the module draws on, with one source of truth for `social_communication`/`emotion_recognition` scores — never tracked twice) | Owner's call; avoids authoring subject content twice. LMS integration (API/export format, how lessons map to concepts for per-concept mastery tracking) is new engineering work |
| 2026-10-05 | D1: Urdu and English, where Urdu means **both Urdu script and Roman Urdu** (and code-mixed English). D2: ages 5–18 (revised later the same day to **5–12**, see below). D3: **Android tablet** first. D5: dashboards in **Flutter**. D7: keep gender, minimal option lists | Owner's calls. Superseded for D2 by the 5–12 row below |
| 2026-10-05 | D6 (access model): not "no human can ever read it" (contradicts rule #7/#8 — safety review, referrals and therapist overrides need a human to read data, and operators can technically access it anyway). Instead: encryption at rest, least-privilege access per role, audit log of every human access to a child's data, raw audio/video kept on-device where possible. Server country still open | Owner accepted the realistic version of the privacy goal |
| 2026-10-05 | Notifications split in two. **Learning-struggle notices** ("finding fractions tricky, here's how to help") go to the parent/guardian, but only after the tutor has tried other approaches first. **Serious safety flags** (`flag_serious_signals()`, disclosure of harm/distress) go to the owner's own team, who review and decide whether to contact the family — never auto-sent to the parent. `flag_serious_signals()` runs after every score recompute | If a child discloses harm, the person responsible may be at home — auto-notifying the guardian could endanger the child; safeguarding practice routes to a trained human first, consistent with rule #8 |
| 2026-10-05 | "Extreme" struggle signal, two tiers (thresholds are placeholders): tier 1 — e.g. ≥3 quits/retries on the same activity in one session → tutor adapts (eases off, switches approach); tier 2 — e.g. frustrated/stuck across ≥3 sessions in 7 days → opens a flag for human review | Owner defined "extreme" as repeatedly annoyed or stuck; two tiers keep rule #5 (quits are comfort signals, not failures) — the tutor responds first, a human only sees persistent patterns |
| 2026-10-05 | Full re-evaluation scheduled every **6 weeks**; skill scores still recompute continuously as events arrive | Owner's call; resolves PRD's "6–8 weeks" range |
| 2026-10-05 | **D2 revised: ages 5–12** (replaces 5–18 logged earlier the same day). Age bands: **5–7, 8–10, 11–12**. Onboarding accepts ages 5–12 only; a child who turns 13 while using the app stays in the 11–12 band rather than being locked out | Owner's call. Brings the product back to the population the activities, research and PRD were designed around; removes the need for teen-specific content, art and wording. Every activity still needs per-band content for 5–7 / 8–10 / 11–12 (#57) |
| 2026-10-05 | LLM hosting direction: hybrid — very limited offline mode on-device, real tutoring via a cloud model (zero data retention, terms that permit minors' products) when online. Urdu-script + Roman-Urdu model choice is **deferred to the owner's own research**; no fine-tuning until an eval shows a gap. Architecture must keep the model behind a swappable interface and treat offline as a reduced-capability mode (pre-written lines may suffice there) | Small models are weak at Urdu, factual teaching and safety; fine-tuning first needs data that doesn't exist yet and can degrade safety behaviour. Deferred, but must not be designed out |
| 2026-10-19 | **Week-1 design adopted as the target: the activity-map research report** (`docs/activity-map-research.md`). 15 activities, 12 scored, 5 repeated across days 4–7 (`stars_not_clouds`, `watch_the_pond`, `how_does_she_feel`, `copy_the_pattern`, tower mini-game = `oops_try_again` + `level_choice`). Dropped from week 1: `wait_for_the_bell`, `chat_with_a_character`. `distraction_garden` merges into `watch_the_pond` as a distractor condition. `mood_check_in` moves to session level (context, not a score); `sensory_setup` becomes a comfort-preferences profile (not a score). `read_and_answer` is gated behind a decoding probe. Skill model keeps 12 keys: new `speech_perception` (from `which_word`, replacing its `articulation` mapping) and `social_problem_solving` (from `what_would_you_do`, replacing `social_communication`); `articulation`/`expressive_language` are audio-captured in week 1 and scored later; `social_communication` is reserved; `distractibility` is parked as a sub-score of `sustained_attention`. Confidence = estimated reliability (Spearman–Brown-adjusted reference reliability × data-quality factors), so the `confidence ≥ 0.5` gate means "estimated reliability ≥ .5". Every number stays an estimate ([LIT]/[DP]/[CALC] tags) until a test-retest pilot | Owner's call. Single short child tasks reach only ~.4–.7 test-retest reliability, so 20 one-shot games can't support 12 reliable scores; depth and repeats on the dimensions the plan engine actually reads buy more than breadth. No pilot access for now, so literature estimates are the best available, clearly labelled. Code changes (`week1/schedule.py`, extractors, plan rules, `docs/activity-signal-map.md`) are separate follow-up work |
| 2026-10-19 | **`speech_need` trigger: (a) + (b).** Until human-rated audio exists, `speech_language` can be assigned only from a guardian or teacher concern, reviewed by a human (rule #8). Once a human-rated speech pipeline exists (Phase B), rated audio becomes the main trigger. Low `speech_perception` does **not** trigger it | Week-1 speech audio is captured but not scored, so `articulation`/`expressive_language` can't reach confidence 0.5 from week 1; the perception→production link is too weak in the research to use `speech_perception` as a stand-in |
| 2026-10-19 | **`social_need` reads `social_problem_solving` OR `emotion_recognition`** (either one low fires it), replacing `social_communication` | `social_communication` has no week-1 source any more; same either-low pattern as the other rules; `emotion_recognition` is measured twice in week 1, so the rule isn't blocked by the single-run vignette task |
| 2026-10-19 | **`sensory_need` fires from guardian/therapist input OR an app-detected comfort pattern confirmed by a human** (e.g. frequent calm-mode toggles, quits after loud tasks), replacing a computed `p.sensory_sensitive()`. The guardian input is a later, optional input — not an onboarding question (rule #10) | Sensory comfort is no longer a score; both paths keep a human in the loop. Pattern thresholds are open: there's no baseline yet for how often typical children toggle comfort settings out of novelty |
| 2026-10-26 | **D8 hosting model: a paid LLM API with zero data retention (ZDR), for now.** No self-hosted model for the pilot. Leading candidate: AWS Bedrock (stores no prompts or outputs unless logging is turned on, lets us pick the processing region, and serves several model families on one bill). Alternatives: Azure OpenAI with modified abuse monitoring (needs approval), or the Anthropic/OpenAI APIs with a ZDR agreement. Excluded unless their terms change: the plain Gemini API (its terms, as remembered and not yet re-checked, bar apps aimed at under-18s). Before committing to a provider: (a) run the 37-case Urdu/Roman-Urdu/safety eval on 2–3 candidate models, (b) check the provider's current terms for products used by under-13s. Update 2026-10-26: Claude Haiku and Sonnet, run through the owner's Claude account rather than the raw API, passed nearly all 37 cases (Urdu, Roman Urdu, safety, false premises); confirm through Bedrock with Safar's real prompt. A model-generated helpline number (1099) could not be verified, hence the fixed helpline list. Safar keeps its own encrypted audit log of tutor turns (rule #7); ZDR covers the provider only. Revisit self-hosting (Gemma 3 27B / Qwen3 candidates) at about 1,000 daily active children or if D6 requires in-country hosting | An offline eval of Alif-1.0-8B (2026-10-26, CPU, Ollama) found fluent Urdu script and decent arithmetic, but confident hallucination on false premises, no Roman-Urdu output, weak instruction-following, cold safety replies, and about 5 tok/s on CPU; the base Llama 3.1 8B was worse on every axis. Cost estimate: at pilot scale, a small API model costs tens of dollars a month vs. about $600–750 a month for an always-on rented GPU; at Claude Haiku 5.5 prices (Oct 2026: $0.10/$0.50 per M tokens) 1,000 daily children cost about $1.5–4.4k a year, under one rented GPU, and the API models are stronger on Urdu and safety. Also: the user's Ollama `alif` template is wrong (Alif needs the Alpaca format) |
| 2026-10-29 | **Access model and tutor safety (built 2026-10-29; owner confirmed 2026-11-02).** (a) One login for every role: phone OTP, no passwords; staff accounts only from an admin. (b) Teachers see a child only through the guardian's grant AND while consent `teacher_share` is on; therapists through a grant; admins (the owner's team) see every child but can't edit onboarding answers, consent or the care team. (c) Tutor transcripts are admin-only, never shown to guardians. (d) The tutor's disclosure, self-harm, danger and jailbreak replies are fixed templates, never model text; helpline numbers come only from a checked list (15, 1122 for now). (e) A model reply must pass fixed rules and a model judge; if the judge can't answer, the reply is blocked. (f) Agent events from tutor conversations use the conversation id as session_id and activity_run_id. (g) Tutor turn limits 30 per conversation / 60 per day, struggle and notice thresholds, and the low-mood weight of .5 are [DP] placeholders. | (a) Avoids storing passwords for a phone-first population. (b)–(c) Data minimisation, and a child's disclosure must never reach a guardian who may be the person they disclosed about (2026-10-05). (d)–(e) The 2026-10-26 model tests showed models invent helpline numbers and that safety replies vary; for these moments, fixed reviewed wording is safer than generation. (f) Tutor chats aren't activity runs; the columns stay non-null without a schema change |
| 2026-11-30 | **Frontend stack is the interns' choice.** For the child app and the dashboards, the interns may keep the existing Flutter app (`app/`), build on it, or replace it with any stack they prefer; they record the choice and its reason here. Fixed whatever the stack: the backend API (`/openapi.json`) and `docs/activity-signal-map.md` as the contract; Android tablet first (D3) and offline-first (events saved on the device with a client-made `event_id`, batched, retried, refused ones parked); English, Urdu script (RTL) and Roman Urdu; phone OTP with rotating refresh tokens in secure storage; no personal data in logs or third-party analytics; rules #1-#10. Supersedes the "Flutter" part of D5 and the Flutter row in §4 | Owner's call at the intern handover: the people building the frontend should use the tools they are productive in, and the backend contract keeps the system consistent whatever they choose. The current Flutter app stays as a working reference until a replacement matches it |

| 2026-12-14 | Keep both staff audit ledgers readable, write new lifecycle actions to `admin_actions`, and serve both staff API route families from the same implementation | Preserve both branches’ event history and client compatibility with one write per operation |
| 2026-12-14 | Join `a14c87bb8250` and `a3d7e9c21b55` in a new Alembic merge revision | Upgrade existing local and teammate databases through the same graph and preserve both migration histories |
| 2026-12-15 | Make Speak This Line recordings available for manual therapist review independently of optional local Whisper transcription | Reviewers can rate the source recording immediately. The transcript can be tested without introducing automatic speech scores |
| 2026-12-15 | Restore staff dashboard preferences in the integrated screens and keep storage-key copying in the developer speech preview | Keep the staff directory, review permissions, and scheduled speaking activity consistent across the combined branch |
| 2026-12-15 | Share one digest-pinned public MinIO image across both CI jobs | The original Quay pull returned HTTP 401 on GitHub runners |
| 2026-12-15 | Observe staff-directory request errors as soon as the request starts | A rejected session can close the route before its results widget subscribes |

## 12. Tutor-agent delivery model (per module)

Corrects a framing mistake in `docs/activity-signal-map.md`'s "blocked on content design" / "blocked on Phase 3" labels: those meant *the deterministic scoring extractor needs a pre-authored rubric*, not *a human must be in this interaction*. Under the tutor-agent direction (§1, decision log 2026-09-29), the question per item is:

1. **Agent-buildable now** — the agent can read the child's response in context and use its own judgment instead of a fixed rubric, or a known tool (ASR, etc.) closes the gap. No human rubric-author needed.
2. **Needs pilot validation** — the *technique* is evidence-backed, but "an LLM delivering it to this population" is untested. Treat the agent's output here as a hypothesis to check against real therapist/teacher judgment before it becomes ground truth in the profile, not as an established fact from day one.
3. **Stays human** — only rule #8 (referrals and plan overrides). Not a delivery-capability gap; a safety boundary, confirmed to hold as-is.

### `focus_attention` (sustained_attention, impulse_control, distractibility)
- Agent-buildable: `stars_not_clouds`, `watch_the_pond`, `wait_for_the_bell`, `distraction_garden` stay as diagnostic/practice tools the agent calls.
- Needs pilot validation: near-transfer from repeated play is real, far-transfer to real-world attention is mostly unproven (the cross-cutting finding from the 2026-09-29 research pass) — so the agent's job isn't "more reps," it's explicit *generalization coaching* in dialogue ("where at school could this skill help you?"), which a fixed game can't do but a conversational agent can. Whether that dialogue actually produces far-transfer still needs a pilot check.

### `speech_language` (articulation, expressive_language, auditory_comprehension, reading_comprehension)
- Agent-buildable: `speak_this_line`/`retell_the_story`/`chat_with_a_character` were only "blocked on Phase 3" for lack of a speech pipeline, not lack of a human — ASR (Whisper/wav2vec2) as a tool plus an LLM layer judging pragmatics/topic-maintenance is the clean agent-with-tools case. Reading comprehension suits Socratic follow-up questioning over a fixed multiple-choice check.
- Needs pilot validation: articulation scoring from ASR output, for this age range and accent variety, should be checked against a human SLP's rating before it drives plan weighting.

### `social_emotional` (social_communication, emotion_recognition)
- Agent-buildable technically: `what_would_you_do`/`about_me` can become live dialogue instead of a fixed-choice rubric.
- Needs pilot validation — the most caution of any module: LLM social/emotional judgment for autistic/ADHD children specifically is the least-validated area in the research pass. The agent's qualitative read of a social interaction should not silently become a `skill_score` without comparing it against real teacher/therapist ratings first.

### `confidence_builder` (self_confidence)
- Agent-buildable, the strongest fit: Bandura self-efficacy theory and the Mueller & Dweck effort-vs-ability praise finding are both about *exact wording*, applied consistently and adaptively — what an LLM does better than a fixed game script. `oops_try_again`, `about_me`, `level_choice` become places the agent actively chooses effort-praise language instead of passively logging a choice.

### `routine_sensory` (sensory_regulation)
- Most limited role for the agent: least-explored module in the research pass, and `sensory_setup`'s signal (calm-mode toggle rate) is mechanical, not something dialogue improves on directly. Agent's job is closer to noticing a pattern and surfacing it to the guardian than delivering an intervention to the child directly.

The `working_memory`/broader `auditory_comprehension`/`reading_comprehension` dimensions not yet wired to a plan-engine rule (see §6, open item) get the same agent-buildable / needs-validation split once that wiring lands — no separate treatment needed.

### Interest-based personalization (added 2026-09-29, research-backed)

New construct: `child_interests` (id, child_id, label, source [agent_inferred/guardian_reported/child_stated], confidence, evidence jsonb, created_at) — same explainability pattern as `skill_scores`. Not sourced from onboarding (rule #10 keeps onboarding context-only); sourced from the tutor agent's own dialogue activities and optional guardian input. **Prefer explicit (child/guardian-stated) interests over agent-inferred ones** for anything used to personalize content — inferring demographic/interest profiles from behavior alone is a documented stereotyping exposure path (see below).

Evidence for the underlying idea:
- **Autism**: solid, direct evidence that embedding a child's circumscribed/special interest into instruction increases engagement and on-task behavior, and at least one pilot found real reading-comprehension gains from a rewritten-vs-neutral version of the same passage — closest published analogue to this app's reskin design (Gunn & Delafield-Butt 2016; Harrop et al. 2019; Developmental Neurorehabilitation 2014 pilot). Caveat: practitioners distinguish genuine flexible interest from rigid perseveration — leaning on a fixation can reinforce rigidity instead of building skill; unquantified for a digital product.
- **ADHD**: much thinner evidence. A 2024 pilot found enjoyment/preference and raw performance metrics did **not** move together in lockstep — explicit caution against assuming "more preferred theme = better score."
- **General personalization theory** (Walkington, algebra tutoring): a hard split between "surface" personalization (swap a name/object — reliably raises interest, does **not** reliably raise performance) and "deep" personalization (match the theme to how the child actually reasons in that domain — the version that improves learning). Reskinning a timing-based attention game's art is surface personalization by this definition.
- **Cognitive-load risk**: the "seductive details" literature shows task-irrelevant flavor/narrative content imposes extraneous cognitive load and measurably *hurts* performance, worse when the base task already demands sustained attention — directly relevant to this app's population.

**This overturns an initial framing from this same session** ("mechanics fixed, theme purely cosmetic = automatically score-neutral"). Dedicated measurement-validity research found that even holding every timing/trial parameter constant, a personally-preferred or unfamiliar stimulus set can independently shift reaction time and accuracy — documented in autism specifically (attentional bias toward circumscribed-interest stimuli) and separately in ADHD (novel/salient stimuli change attentional performance). The two populations this app serves are exactly the ones where "just reskin the art" is least safe to assume is score-neutral.

Revised constraints:
1. **Curated template library, not open generation.** The agent matches a child's recorded interest to the closest of a small, pre-authored, pre-reviewed set of theme templates (~15–20) and fills child-specific slots inside it, rather than generating an arbitrary new theme per child. Matches the only pattern every safety-conscious precedent (Khanmigo, Duolingo Max) actually uses: generation constrained inside a fixed structure, never open-ended for child-facing output. Bounds hallucination, bounds stereotyping risk (each template human-reviewed once), and makes validation (#4) tractable — validate a template once, reuse across children.
2. **Normalize low-level stimulus properties across templates** (image size, contrast/luminance, animation complexity, audio-cue timing), not just category labels — no template should be inherently more/less salient than another.
3. **Never let personalization pick which entity is the target vs. non-target based on preference.** The preferred item becoming "the one you tap" is the exact attentional-bias confound the research flags. Target/non-target role assignment stays fixed per template regardless of theme.
4. **Pilot each template before trusting it**: same task parameters, compare RT/accuracy distributions across a couple of themes on a small sample — the way parallel test forms get equated, not a formality.
5. **Pin a child's theme for as long as their scores are being trended; a theme change is a logged baseline-reset event** — extends rule #3 ("baseline, not norms") to cover this.
6. **Track theme/template id as a first-class field** in scoring evidence so any future between-theme discrepancy is analyzable, not silently absorbed into `skill_scores`.
7. **Content safety, independent of validity**: pre-publication schema/allowlist filter on any generated slot content before it reaches a child (stricter than industry's post-hoc-report norm, appropriate for this population); log every generated instance with its source template + prompt for bias audit (rule #7).
8. **"Deep" personalization only where content has real structure to match it to** — dialogue/social-scenario activities and reading passages can plausibly get real outcome gains from matching an interest's internal logic (Walkington's "deep" case); a timing-based attention game mostly can't, so keep expectations calibrated per activity: reskinning `stars_not_clouds` buys engagement, not necessarily better attention scores.

### Scope review (2026-09-29) — corrections from team review

A teammate review of the tutor-agent direction above found real gaps, now corrected here (short version; full detail in the decision log):

1. **Framing.** This project was never a "screening tool" — PRD.md is explicit: "It is not a diagnostic tool... gives skill scores." The five modules were always the intervention. What the tutor-agent direction changes is the *delivery mechanism* (pre-designed games/scripts → an LLM agent), not the product's fundamental nature. §1 corrected to say this directly.
2. **Event provenance was a real bug, not a style note.** `signal_events` had no field distinguishing a game-produced event from an agent-produced one. An agent emitting a dialogue outcome would become a permanent `skill_score` with no trace an LLM judged it — directly contradicting this same section's own rule that agent social-emotional judgment must not silently become a score. **Fix**: `signal_events` gets a `source` field (`game`/`agent`, + `model`/`prompt_version` when agent-sourced); scoring extractors treat agent-sourced events as provisional until validated against a therapist/teacher rating.
3. **Week 1 must stay agent-free.** Baseline comparability (rule #3) only holds if every child is measured under the same conditions. The agent's role in picking/adapting activities now explicitly begins only after week 1 completes.
4. **Learner State + Adaptive Policy layers** (proposed by a teammate's architecture review, adopted): the pipeline becomes `Events → Scoring → Learner State → Adaptive Policy → Tutor Agent`. Learner State holds skill estimate + confidence + evidence_count + engagement/persistence, tracked separately from skill itself (low engagement ≠ low ability). Adaptive Policy is a rules layer (same spirit as `plan_engine`, one level down) that computes the *allowed* set of activities/actions from Learner State + the active plan's module weights; the tutor agent picks only within that allowed set and logs why (`tutor_turns`). This is what makes "the agent stays within the plan's module weights" true by construction instead of by prompt instruction — same enforcement principle as rule #8's tool-omission, applied one layer up. Low-confidence estimates should favor more observation, not more personalization. Recent evidence should be weighted more than old evidence as the child develops (temporal weighting) — not yet implemented, logged for when `scoring/common.py`'s confidence function is next revisited.
5. **Safety spec, expanded.** A denylist filter alone is not adequate for live AI talking to vulnerable children. Required before any child session: an output check before a message reaches a child (a real check, not just banned words), a disclosure path that routes revealed harm/distress to a human under rule #8, handling of a child trying to push the agent off-topic or manipulate it, session time limits, explicit design against emotional dependence on the tutor (a specific risk given this app's low-self-esteem population), clear AI disclosure to both child and parent, and a check of the LLM provider's terms and data-retention policy for a product used by minors.
6. **Sequencing, adopted.** First tutor-agent work is a `confidence_builder`-only spike behind a feature flag, tested with adults before any child — in parallel with, not blocking on, closing existing blockers (API auth/roles are stubbed open; no FKs yet from `signal_events`/`skill_scores`/`plans`/`sessions`/`week1_progress` to `children`; nothing calls `flag_serious_signals()`; Phase 0 interviews haven't started).
7. **Two items reverted to genuinely open, then one resolved.** D4 (conversation partner) had been implicitly assumed rather than decided — flagged back to the owner and **resolved 2026-09-29: mixed per activity** (text/tap-choice for most tutor dialogue; the activities already scoped for audio before the tutor-agent direction existed keep that original plan — see decision log). "Tutor" scope was **resolved 2026-10-05**: skill modules + the 12 LMS subjects (template-supported) + open chat for anything else (see decision log).

Cost/latency per tutor turn also isn't estimated yet — flagged, not blocking the spike (a single-module, adults-only spike is cheap enough to measure directly rather than estimate first).

## 13. Current status

Task 5 requires sign-in for onboarding options and limits literal school searches. The Flutter client uses the existing authenticated session for initial options and subsequent searches.

**Phase:** 0 (research) + 1 (backend foundation), in parallel
**Next up:**
1. [x] Scaffold repo + docker-compose (Postgres, MinIO)
2. [x] FastAPI skeleton + config + health check
3. [x] Event schema (Pydantic) + `signal_events` table + `POST /events/batch` (idempotent)
4. [x] Core tables (guardians, children with onboarding fields, schools, consents) + Alembic migration
5. [x] `POST /onboarding` + `GET /onboarding/options` + age-band helper (test that onboarding sets no scores)
6. [x] Week-1 schedule + `GET /children/{id}/today`
7. [x] Scoring extractor for `stars_not_clouds`
8. [x] Plan engine v0 + fake-child tests
9. [ ] Write `docs/activity-signal-map.md` for the first 3 activities and hand it to the Flutter dev — rewritten for the whole 2026-10-19 week-1 design; handover to the Flutter dev still pending
10. [x] Flutter foundations (`app/`): project, Urdu/Roman Urdu/English localisation, API client, phone-OTP login, offline event queue, refresh tokens. Runs on the Pixel_Tablet emulator and in Chrome against the local backend (see the 2026-11-05 build log)
11. [x] Flutter onboarding (`app/`): the 2-3 minute flow, child picker and add-a-child, with drafts, 422 placement and en/ur/ur_Latn first-draft strings. Runs on the Pixel_Tablet emulator against the local backend (see the 2026-11-05 slice 2 build log)
12. [x] Integrated the admin staff lifecycle, Access history and content publishing with the teacher assignment calendar and practice coverage. The development database is at `a14c87bb8250`.
13. [ ] Obtain product-owner approval for the review workspace’s safety and support queues, visible fields and permitted actions.
14. [x] Integrate therapist goals, shared practice notes and consent-checked audio capture from the completed Dashboard Milestone.
15. [ ] Register additional games and finalize the voice-processing specification. Production setup, Android tablet QA and the gated tutor trial are separate work.
16. [x] Speak This Line is playable on Day 4 and from a development preview. Attached clips support optional local transcription and manual therapist review.
17. [x] CI uses a shared MinIO image pin and keeps the recording-related Flutter checks enabled.

## 14. Build log

Add a newest-first entry after each work session: what was built, files touched, what's left, any gotchas.

```
### YYYY-MM-DD
- Built:
- Files:
- Next:
- Notes/gotchas:
```

### 2026-12-21 (Track A, Task 5)
- Built authenticated school search with bounded results, literal wildcard handling and Flutter short-query suppression. Manual school entry remains available.
- Files include backend onboarding API, search policy, settings and real-token tests, Flutter client, onboarding screens and tests, and API contract notes.
- Review fixes add backend configuration validation, a defensive Flutter display cap and selection clearing on search edits. Screenshot tests use a signed-in, in-memory fixture without OTP or network access.
- Next steps include confirming the provisional limits and coordinating backend and Flutter rollout. Older clients request options anonymously and will receive 401.

### 2026-12-15 (PR #1 CI repair)

- Updated `.github/workflows/ci.yml` to use the shared MinIO pin, retain the storage health checks, and report when the API log is missing after an earlier failure.
- Removed the duplicate comfort-store import and argument in `app/test_e2e/foundations_backend_test.dart`.
- Kept staff-directory errors available to the UI while preventing unhandled errors during session rejection in `app/lib/ui/admin_staff_screens.dart`.

### 2026-12-15 (checkpoint updates integrated)

- Integrated teammate updates through `de59f00`, including activity and upload recovery, dashboard preferences, startup tooling and regression tests.
- Preserved the existing admin staff directory and review permission gate, the therapist Speech review tab, and the Speak This Line transcript preview. The debug preview can copy the storage key for a local storage check.

### 2026-12-15 (Speak This Line voice pipeline)

- Added a localized speaking game on Day 4 and a developer preview under Settings. The server records an evidence event after attaching a consent-checked PCM WAV.
- Added a PostgreSQL-backed local transcription worker and a therapist Speech review tab with authorized playback and a manual rating per clip. Withdrawing audio consent cancels pending work and clears stored transcripts.
- Added revision `c81f42d039a6` and a speech workflow guide. The next voice decision is a validated rubric for using human ratings in skill scores.
- Verified the live upload and attachment, manual review before transcription, and local Whisper inference using a synthetic English recording. The backend and Flutter regression suites passed.

### 2026-12-14 (completed Dashboard Milestone integrated locally)

- Merged the therapist and audio changes through teammate commit `fa1c0e7` into the local dashboard branch. Preserved the staff review approval gate and both audit histories.
- Alembic head `b6e4c0fa2d19` joins the existing local head with the therapist and audio migrations. See [migration procedure](docs/database-integration.md).
- Start the web app in debug mode to access Voice check. The next cycle covers new game integration, speech processing, Android and production verification, and the gated tutor trial.

### 2026-12-14 (B05 + F05: consent-checked 16 kHz WAV audio capture, upload, and debug Voice check)
- Built:
  - **B05 (Consent and media attachment):**
    - Extended `MediaObject` (`backend/app/models/media.py`) with `clip_key` (partial unique index `UNIQUE(activity_run_id, clip_key)`), `status` (`pending | attached | abandoned`), `content_type`, `byte_size`, `duration_ms`, `attached_at`, and `expires_at`, with Alembic migration `a3d7e9c21b55`.
    - Extended `backend/app/storage.py` (`put_object_bytes`, `head_object_size`, `delete_object_quietly`) and `backend/app/api/media.py` / `backend/app/schemas/media.py` with `GET /children/{child_id}/audio-consent`, idempotent allowed-activity `POST /media/upload-url` (defaulting to Whisper-compatible `audio/wav`), consent-checked `PUT /media/{id}/content`, double-consent `POST /media/{id}/attach` (purging MinIO/S3 blobs if consent is revoked mid-upload), and admin `POST /admin/media/cleanup-unlinked`.
    - Expanded `backend/tests/test_media_api.py` covering non-audio activity & MIME rejection, idempotent upload/attach retries, mid-upload revocation purge, expired unlinked cleanup, and role/auth isolation.
  - **F05 (Shared recording & upload flow):**
    - Added pure-Dart Whisper 16 kHz mono WAV encoder (`app/lib/audio/wav_encoder.dart`), `AudioCaptureService` abstraction (`app/lib/audio/audio_capture_service.dart`), Web `dart:js_interop` microphone recorder/player (`app/lib/audio/audio_capture_web.dart`), and Android `AudioRecord` / `MediaPlayer` `MethodChannel('safar/audio_capture')` + `RECORD_AUDIO` permission (`app/lib/audio/audio_capture_native.dart`, `MainActivity.kt`, `AndroidManifest.xml`), wired into `Services`.
    - Built reusable `AudioCapturePanel` (live consent check, mic permission prompt, Record/Stop/Playback/Re-record, recoverable upload retry with stable `clipKey`, immediate temp-file cleanup, and calm neutral skip path when consent or mic is unavailable) and debug-only `VoiceCheckScreen` inside `SettingsScreen` (`app/lib/ui/audio_capture_panel.dart`, `app/lib/ui/settings_screen.dart`).
    - Added English, Urdu (RTL), and Roman Urdu (LTR) translations, unit & widget tests (`app/test/audio_capture_test.dart`, including 2× scale RTL/LTR), and updated `docs/api-contract.md`.
- Files: `backend/app/models/media.py`, `backend/alembic/versions/a3d7e9c21b55_media_attachment_lifecycle.py`, `backend/app/{storage,schemas/media,api/media}.py`, `backend/tests/test_media_api.py`, `app/android/app/src/main/{AndroidManifest.xml,kotlin/org/mediatiz/safar/safar/MainActivity.kt}`, `app/lib/audio/*`, `app/lib/{services,api/dashboard_models,api/api_client}.dart`, `app/lib/ui/{audio_capture_panel,settings_screen}.dart`, `app/lib/l10n/{app_en,app_ur,app_ur_Latn}.arb`, `app/lib/l10n/gen/*`, `app/test/{support/app_harness,audio_capture_test}.dart`, `docs/api-contract.md`, `PROJECT.md`, `CLAUDE.md`.
- Next: All 8 Dashboard Milestone pairs & extensions (B01–B05/F01–F05, AD01–AD02, TE01–TE02, TH01–TH02) are complete; ready to plug in future speaking games once content & voice pipeline specs are finalized.

### 2026-12-14 (TH01 + TH02: therapist practice goals/follow-ups and guardian practice notes)
- Built:
  - **TH01 (Practice goals & follow-up dates):**
    - Added `PracticeGoal` (`practice_goals`) and append-only `PracticeGoalEvent` (`practice_goal_events`) in `backend/app/models/therapist_extensions.py` with Alembic migration `f2c8d9e15a44`, kept strictly separate from automated 6-week `rechecks` and `plans`.
    - Added therapist-only (`Access.CLINICAL`) `GET/POST /children/{child_id}/practice-goals` and row-locked `PATCH /children/{child_id}/practice-goals/{goal_id}` (`backend/app/api/therapist_extensions.py`, `backend/app/schemas/therapist_extensions.py`, registered in `backend/app/main.py`) supporting open/reviewed/reopen workflows with full change history.
    - Built `TherapistGoalsTab` (`app/lib/ui/therapist_extensions_tabs.dart`) wired alongside **Progress & plan** on the Therapist child view (`app/lib/ui/staff_dashboard.dart`).
  - **TH02 (Guardian practice notes):**
    - Added `PracticeNote` (`practice_notes`, with DB `CHECK` requiring `shared_at` when shared) and append-only `PracticeNoteEvent` (`practice_note_events`), strictly isolated from `safety_flags`, `support_signals`, and `tutor_turns`.
    - Added therapist-only `GET/POST /children/{child_id}/practice-notes`, draft-only `PATCH`, and row-locked `POST /.../share`, plus guardian-only (`Access.MANAGE`) `GET /children/{child_id}/shared-practice-notes` and backwards-compatible `shared_notes` inside `GET /children/{child_id}/learning-history` (`backend/app/api/history.py`, `backend/app/schemas/history.py`).
    - Built `TherapistNotesTab` with guardian-facing preview dialog before explicit share (`app/lib/ui/therapist_extensions_tabs.dart`) and surfaced shared notes in `GuardianHistoryScreen` (`app/lib/ui/guardian_history_screen.dart`).
    - Added English, Urdu (RTL), and Roman Urdu (LTR) translations, backend integration tests (`backend/tests/test_therapist_extensions_api.py`), Flutter widget tests (`app/test/therapist_extensions_test.dart`, including 2× scale RTL/LTR), and updated `docs/api-contract.md`.
- Files: `backend/app/models/{therapist_extensions,__init__}.py`, `backend/alembic/versions/f2c8d9e15a44_therapist_goals_and_practice_notes.py`, `backend/app/schemas/{therapist_extensions,history}.py`, `backend/app/api/{therapist_extensions,history}.py`, `backend/app/main.py`, `backend/tests/test_therapist_extensions_api.py`, `app/lib/api/{dashboard_models,api_client}.dart`, `app/lib/ui/{therapist_extensions_tabs,staff_dashboard,guardian_history_screen}.dart`, `app/lib/l10n/{app_en,app_ur,app_ur_Latn}.arb`, `app/lib/l10n/gen/*`, `app/test/therapist_extensions_test.dart`, `docs/api-contract.md`, `PROJECT.md`, `CLAUDE.md`.
- Next: `B05/F05` (consent-checked audio capture and upload) once the team's voice pipeline specification is finalized.

### 2026-12-14 (integrated staff, audit, publishing and teacher workflows)

- Alembic head `a14c87bb8250` joins `b04a71c2e9d6` and `e9b4c1a83f20`. See [migration procedure](docs/database-integration.md).
- [Admin workflow](docs/admin-workflow.md) keeps the live totals, directory, session recovery and review gate. New lifecycle writes use `admin_actions` only. Both histories feed account details and Access history. Deactivation consumes outstanding OTPs under the account lock. The earlier B04 notes below describe separate branch histories.
- Access history filters the whole event stream before pagination. Content review supports drafts, approval with a note and publication. Existing assignments and activity runs retain their content version.
- [Teacher workflow](docs/teacher-workflow.md) adds calendar changes and practice coverage. The server checks the original grant and consent again after locking the child. Group retries compare the original due dates.
- Verified 454 backend tests and the Alembic schema check. The development upgrade and restored copy matched the original digests for 3,204 rows across 26 tables. The full Flutter suite passed in the integration session. The safety and support queues await product-owner approval.

### 2026-12-13 (B04 + F04: Admin staff lifecycle and review workspace)

- Admins use the Safar dashboard to view staff totals, search and filter the directory, create staff accounts, and review account details and deactivation history. The screens support English, Urdu and Roman Urdu.
- Deactivation requires a reason and protects the acting administrator and the last active administrator. PostgreSQL locks coordinate concurrent changes and session issuance. Protected routes check the live user record, and deactivation revokes the account’s outstanding refresh tokens in the same transaction.
- Revision `b04a71c2e9d6` adds the `admin_actions` table for lifecycle changes and administrative actions on the existing safety and support review routes. The F04 workspace displays an empty state until the owner approves available queues, fields and actions.
- The Flutter client coalesces refreshes, ends refused sessions, and keeps sign-out available during account confirmation. Temporary connection failures preserve the session for retry and locally queued learning events stay on the device.
- See [API contract](docs/api-contract.md#admin-staff-lifecycle-and-review-workspace-b04) and [Admin workflow and verification](docs/admin-workflow.md).

### 2026-12-11 (TE01 + TE02: teacher assignment calendar/follow-ups and class practice coverage)
- Built:
  - **TE01 (Assignment calendar & follow-ups):**
    - Extended `PracticeAssignment` (`cancelled_at`, `cancelled_by`, `updated_at`) and added append-only `PracticeAssignmentEvent` (`practice_assignment_events`) in `backend/app/models/assignments.py` with Alembic migration `e9b4c1a83f20`.
    - Filtered cancelled assignments out of `live_assignment`, `assignments_for` (`backend/app/practice_assignments.py`), and pending guardian timeline items (`backend/app/api/history.py`) while keeping completed runs and Week 1 intact.
    - Added teacher-only `GET /teacher/assignments`, row-locked `PATCH /teacher/assignments/{id}` (reschedule), and `POST /teacher/assignments/{id}/cancel` in `backend/app/api/teacher_extensions.py` & `backend/app/schemas/teacher_extensions.py` (registered in `backend/app/main.py`), re-checking active child grants and `teacher_share` consent on every read and write.
    - Built `TeacherCalendarScreen` (`app/lib/ui/teacher_extensions_screens.dart`) with All/Upcoming/Past due/Completed/Cancelled filters, reschedule & cancel dialogs, change-history badges, and API reason banners when actions are unavailable.
  - **TE02 (Class practice coverage):**
    - Added teacher-only `GET /teacher/practice-coverage` (`backend/app/api/teacher_extensions.py`) aggregating authorized non-cancelled assignments by class, game, and date range with per-assignment deduplicated completions and zero skill scores or learner rankings.
    - Built `TeacherCoverageScreen` (`app/lib/ui/teacher_extensions_screens.dart`) with class, game, and date filters, completion totals (`X of Y completed`), per-game counts, and a **Needs follow-up** list; linked both screens from `StaffDashboard` (`app/lib/ui/staff_dashboard.dart`).
    - Added English, Urdu (RTL), and Roman Urdu (LTR) strings, backend integration tests (`backend/tests/test_teacher_extensions_api.py`), Flutter widget tests (`app/test/teacher_extensions_test.dart`, including 2× scale RTL/LTR), and updated `docs/api-contract.md`.
- Files: `backend/app/models/{assignments,__init__}.py`, `backend/alembic/versions/e9b4c1a83f20_assignment_reschedule_cancel_history.py`, `backend/app/practice_assignments.py`, `backend/app/api/{history,teacher_extensions}.py`, `backend/app/schemas/teacher_extensions.py`, `backend/app/main.py`, `backend/tests/test_teacher_extensions_api.py`, `app/lib/api/{dashboard_models,api_client}.dart`, `app/lib/ui/{teacher_extensions_screens,staff_dashboard}.dart`, `app/lib/l10n/{app_en,app_ur,app_ur_Latn}.arb`, `app/lib/l10n/gen/*`, `app/test/teacher_extensions_test.dart`, `docs/api-contract.md`, `PROJECT.md`, `CLAUDE.md`.
- Next: Therapist extensions (`TH01 + TH02`) and `B05/F05` once the voice pipeline spec is ready.

### 2026-12-11 (AD01 + AD02: admin access audit explorer and versioned content review & publishing)
- Built:
  - **AD01 (Access audit explorer):**
    - Added admin-only `GET /admin/audit-events` (`backend/app/api/admin_audit.py`, `backend/app/schemas/admin_audit.py`) aggregating care-team grants & revocations (`care_team_grants`), staff lifecycle events (`staff_audit_events`), and per-child access checks (`access_log`) with filters (`action_type`, `staff_user_id`, `child_id`, `date_from`, `date_to`) and bounded pagination (`limit` 1..100, `offset`). Never exposes phone numbers or child names/DOBs.
    - Added **Access history** tab (`AdminAuditTab` in `app/lib/ui/admin_extensions_tabs.dart`, wired into `app/lib/ui/admin_workspace.dart`) with action chips, date pickers, pagination, and event detail dialogs.
  - **AD02 (Activity content review & publishing):**
    - Added `ActivityContentVersion` (`activity_content_versions` in `backend/app/models/content.py`) and Alembic migration `d7a9f2e41c6b` (with DB `CHECK` constraints enforcing valid statuses and requiring approval before publish).
    - Added admin-only `GET/POST /admin/content-versions`, `POST /admin/content-versions/{id}/approve`, and row-locked `POST /admin/content-versions/{id}/publish` (`backend/app/api/content_review.py`, `backend/app/schemas/content_review.py`), enforcing non-blank approval notes, complete locales (`en`, `ur`, `ur-Latn`) and assets, and immutability once published (`409`).
    - Integrated DB-published versions into `backend/app/catalog/{manifests,week1}.py`, `backend/app/api/{catalog,activity_runs,assignments,classes}.py`, and `backend/app/schemas/activity_runs.py` so new runs resolve the latest published version while earlier active runs remain pinned to their starting version (`2026.12.1` always stays immutable).
    - Added **Content review** tab (`AdminContentReviewTab` in `app/lib/ui/admin_extensions_tabs.dart`) with draft creation, locale/asset readiness indicators, note-gated approval, and confirmed publishing.
    - Added backend integration tests (`backend/tests/test_admin_extensions_api.py`), Flutter widget tests (`app/test/admin_extensions_test.dart` including Urdu RTL and Roman Urdu LTR at 2× scale), and updated `docs/api-contract.md`.
- Files: `backend/app/models/{content,__init__}.py`, `backend/alembic/versions/d7a9f2e41c6b_activity_content_versions.py`, `backend/app/catalog/{manifests,week1}.py`, `backend/app/schemas/{admin_audit,content_review,activity_runs}.py`, `backend/app/api/{admin_audit,content_review,catalog,activity_runs,assignments,classes}.py`, `backend/app/main.py`, `backend/tests/test_admin_extensions_api.py`, `app/lib/api/{dashboard_models,api_client}.dart`, `app/lib/ui/{admin_extensions_tabs,admin_workspace}.dart`, `app/lib/l10n/{app_en,app_ur,app_ur_Latn}.arb`, `app/lib/l10n/gen/*`, `app/test/admin_extensions_test.dart`, `docs/api-contract.md`, `PROJECT.md`, `CLAUDE.md`.
- Next: Teacher (`TE01/TE02`) and Therapist (`TH01/TH02`) extensions, plus `B05/F05` (consent-checked audio capture and upload) once the voice pipeline spec is finalized.

### 2026-12-11 (B04 + F04: admin staff lifecycle, instant token revocation, and review workspace)
- Built:
  - **B04 (Staff lifecycle and review access):**
    - Added append-only `StaffAuditEvent` (`staff_audit_events`) in `backend/app/models/auth.py` and Alembic migration `c4e2a7f91b03` on top of `8b3c9e1d4a72`.
    - Added hardened admin-only staff endpoints in `backend/app/api/auth.py` and schemas in `backend/app/schemas/auth.py`: paginated `GET /users` (excluding guardians), audited `POST /users` (whitespace-trimmed non-blank name, `409` duplicate protection), `POST /users/{id}/deactivate` (row-locked, mandatory reason, self-deactivation & last-active-admin guards, immediate `refresh.revoke_all` + unused `OtpCode` invalidation + `StaffAuditEvent`), and `GET /users/{id}/audit`.
    - Added bounded `limit` queries on `GET /safety-flags` and `GET /support-signals` (`backend/app/api/reviews.py`) and trimmed review notes (`backend/app/schemas/reviews.py`).
    - Added security integration tests in `backend/tests/test_admin_staff_api.py` covering create/deactivate lifecycle, instant rejection (`401`) of prior access tokens, refresh tokens, pre-issued OTPs, and fresh OTPs, guardrails, review transitions, and full role denial (`403`/`401`).
  - **F04 (Admin workspace):**
    - Added `StaffAccount`, `StaffDirectoryPage`, `StaffAuditEntry`, `SafetyFlagItem`, and `SupportSignalItem` models (`app/lib/api/dashboard_models.dart`) and typed API methods (`app/lib/api/api_client.dart`).
    - Built `AdminWorkspace` (`app/lib/ui/admin_workspace.dart`) replacing the Admin landing placeholder in `app/lib/ui/staff_dashboard.dart`, with **Staff directory** (filters, pagination, Add staff dialog, Deactivate confirmation + mandatory reason dialog, Audit trail dialog) and **Review queue** (Safety flags & Support signals with status filters and confirmed review actions).
    - Added English, Urdu (RTL), and Roman Urdu (LTR) translations and widget tests (`app/test/admin_workspace_test.dart`) covering create/deactivate/audit, queue reviews, non-admin UI exclusion, and 2× text scale RTL/LTR rendering.
- Files: `backend/app/models/{auth,__init__}.py`, `backend/alembic/versions/c4e2a7f91b03_staff_audit_events.py`, `backend/app/schemas/{auth,reviews}.py`, `backend/app/api/{auth,reviews}.py`, `backend/tests/test_admin_staff_api.py`, `app/lib/api/{dashboard_models,api_client}.dart`, `app/lib/ui/{admin_workspace,staff_dashboard}.dart`, `app/lib/l10n/{app_en,app_ur,app_ur_Latn}.arb`, `app/lib/l10n/gen/*`, `app/test/admin_workspace_test.dart`, `docs/api-contract.md`, `PROJECT.md`, `CLAUDE.md`.
- Next: B05/F05 (Consent-checked audio capture and upload) per the Dashboard milestone backlog.

### 2026-12-10 (B03 + F03: guardian learning history timeline & filters)
- Built:
  - **B03 (Progress and activity timeline):**
    - Added guardian-only `GET /children/{child_id}/learning-history` (`Access.MANAGE`) in `backend/app/api/history.py` and schemas in `backend/app/schemas/history.py` (registered in `backend/app/main.py`) with optional `days` (`1..365`) and bounded `limit` (`1..100`, `has_more`), preserving existing `/recent-activities`, `/week1-progress`, and `/assignments` endpoints.
    - Classified finished runs and pending active teacher assignments into `week1` (with `day_index`), `assigned_practice` (with `due_date`), `later_practice`, and `recheck` (with `recheck_sequence`) with statuses `completed`, `skipped`, `stopped`, and `assigned`; returned exact `week1_completed_days`, guardian-safe `next_practice`, and child-only `baseline_summary`.
    - Added integration tests in `backend/tests/test_learning_history_api.py` covering mixed history ordering, 7-day and limit filtering, cross-child isolation, and role authorization (`403` for other guardians, teachers, therapists, admins; `401` unauthenticated).
  - **F03 (Guardian history screen):**
    - Added `LearningHistory`, `LearningHistoryItem`, `NextPracticeSummary`, and `BaselineSummary` models (`app/lib/api/dashboard_models.dart`) and `ApiClient.learningHistory` (`app/lib/api/api_client.dart`).
    - Built `GuardianHistoryScreen` (`app/lib/ui/guardian_history_screen.dart`) with All/7d/30d `ChoiceChip` filters, exact Week 1 completed-days & plain-language "What to practise next" summary, plain-language activity descriptions, clear Completed/Skipped/Stopped/Assigned and category tags, loading/empty/retry states, and request-versioned child-switch isolation; linked from `Week1ProgressScreen` (`app/lib/ui/week1_progress_screen.dart`).
    - Added English, Urdu (RTL), and Roman Urdu (LTR) translations and widget tests (`app/test/guardian_history_test.dart`) verifying date ordering, filters, offline retry, sibling switching isolation, and 2× text scale in Urdu RTL and Roman Urdu LTR.
- Files: `backend/app/schemas/history.py`, `backend/app/api/history.py`, `backend/app/main.py`, `backend/tests/test_learning_history_api.py`, `app/lib/api/{dashboard_models,api_client}.dart`, `app/lib/ui/{guardian_history_screen,week1_progress_screen}.dart`, `app/lib/l10n/{app_en,app_ur,app_ur_Latn}.arb`, `app/lib/l10n/gen/*`, `app/test/guardian_history_test.dart`, `docs/api-contract.md`, `PROJECT.md`, `CLAUDE.md`.


### 2026-12-10 (B02 + F02: teacher classes, rosters, and idempotent group assignments)
- Built:
  - **B02 (Classroom roster and group assignment):**
    - Added `TeacherClass` (`teacher_classes`), `TeacherClassMember` (`teacher_class_members`), and nullable `class_id` + `batch_key` (with partial unique index `UNIQUE(grant_id, batch_key) WHERE batch_key IS NOT NULL`) on `PracticeAssignment` in `backend/app/models/assignments.py`, with Alembic migration `8b3c9e1d4a72`.
    - Added teacher-only `/classes` endpoints (`GET/POST /classes`, `GET /classes/{id}`, `POST /classes/{id}/members`, `DELETE /classes/{id}/members/{member_id}`, `POST /classes/{id}/assignments`) in `backend/app/api/classes.py` and schemas in `backend/app/schemas/classes.py`.
    - Enforced per-child access and `teacher_share` consent re-checks on every list, roster read, member add, and batch assignment; masked revoked/paused learners without exposing private child data; implemented idempotent retries (`Idempotency-Key` → `replayed: true, created_count: 0`) and `409 Conflict` payload-mismatch detection while preserving individual assignments.
    - Added integration tests in `backend/tests/test_classes_api.py` and documented the contract in `docs/api-contract.md`.
  - **F02 (Teacher class workspace):**
    - Added `TeacherClassSummary`, `TeacherClassMember`, `TeacherClassDetail`, and `ClassAssignmentBatchResult` models (`app/lib/api/dashboard_models.dart`) and typed API methods (`app/lib/api/api_client.dart`).
    - Built `TeacherClassesScreen` and `TeacherClassDetailScreen` (`app/lib/ui/teacher_classes_screen.dart`) with create-class, add/remove learner, eligible learner assignment status cards, calm non-PII unavailable learner cards, and a group-assignment dialog that reuses a stable `Idempotency-Key` across retries and resets on payload edits; linked from `StaffDashboard` (`app/lib/ui/staff_dashboard.dart`) alongside existing individual shared learners.
    - Added localized English, Urdu (RTL), and Roman Urdu (LTR) strings and widget tests (`app/test/teacher_classes_test.dart`) covering end-to-end group assignment + idempotent retry, privacy masking + removal, and 2× text scale rendering.
- Files: `backend/app/models/{assignments,__init__}.py`, `backend/alembic/versions/8b3c9e1d4a72_teacher_classes_and_group_assignments.py`, `backend/app/schemas/classes.py`, `backend/app/api/classes.py`, `backend/app/main.py`, `backend/tests/test_classes_api.py`, `app/lib/api/{dashboard_models,api_client}.dart`, `app/lib/ui/{teacher_classes_screen,staff_dashboard}.dart`, `app/lib/l10n/{app_en,app_ur,app_ur_Latn}.arb`, `app/lib/l10n/gen/*`, `app/test/teacher_classes_test.dart`, `docs/api-contract.md`, `PROJECT.md`, `CLAUDE.md`.
- Next: B03/F03 (Guardian learning history) per the Dashboard milestone backlog.

### 2026-12-10 (B01 + F01: shared game launcher & Copy the Pattern integration)
- Built:
  - **B01 (Versioned game integration):**
    - Published immutable manifest `("copy_the_pattern", "2026.12.1")` (`activity_version: "1.0.0"`, `review_status: "provisional_pending_content_review"`, 10 deterministic Corsi block-tapping trials across sequence lengths 2–6 on a 3×3 grid, Set A Day 3 / Set B Day 7, `response_fields: {sequence_length, correct_order}`) in `backend/app/catalog/manifests.py` while keeping all 16 scheduled Week-1 keys intact.
    - Enabled server-side Week-1 resume (`RESUMABLE_VERSIONS` in `backend/app/week1/recovery.py`, `ResumableActivity` in `backend/app/schemas/today.py`) and teacher practice assignments / 10-trial completion verification for `copy_the_pattern` without requiring a schema migration.
    - Updated `docs/api-contract.md`, `docs/activity-signal-map.md`, `docs/content-review-checklist.md`, and backend tests (`test_catalog_api.py`, `test_week1_recovery_api.py`, `test_dashboard_api.py`) covering pinned content-version resume across newer catalog publications, deduplicated event replays, and teacher assignment completion.
  - **F01 (Shared game launcher & Copy the Pattern):**
    - Added central `GameLauncher` registry and `GameLaunchContext` (`app/lib/ui/game_launcher.dart`) registering `stars_not_clouds`, `watch_the_pond`, `which_word`, and `copy_the_pattern` by activity key; refactored `HomeScreen` (`app/lib/ui/home_screen.dart`) and `isPlayableWeek1Game` (`app/lib/ui/common.dart`) to load pinned manifests, prepare trial orders, and launch games through the shared registry with `EventQueue` and `ComfortController`.
    - Implemented `CopyThePatternScreen` (`app/lib/ui/copy_the_pattern_screen.dart`) inside `ActivityPlayShell` with deterministic Set A/B sequences, manifest timing, Pause/Resume, Calm mode & Reduced motion support, deterministic UUIDv5 event IDs, zero fail states, offline resume, and English/Urdu RTL/Roman Urdu LTR copy.
    - Added Flutter tests (`app/test/copy_the_pattern_test.dart`) verifying the `GameLauncher` registry, signal-map payloads, pause/resume, offline close/resume/reconnect with zero duplicate events, and 2× text scale in Urdu RTL and Roman Urdu LTR.
- Files: `backend/app/catalog/manifests.py`, `backend/app/week1/recovery.py`, `backend/app/schemas/today.py`, `backend/tests/{test_catalog_api,test_week1_recovery_api,test_dashboard_api}.py`, `docs/{api-contract,activity-signal-map,content-review-checklist}.md`, `app/lib/ui/{game_launcher,copy_the_pattern_screen,home_screen,common}.dart`, `app/lib/l10n/{app_en,app_ur,app_ur_Latn}.arb`, `app/lib/l10n/gen/*`, `app/test/copy_the_pattern_test.dart`, `PROJECT.md`, `CLAUDE.md`.
- Next: B02/F02 (Classes and group assignments) and B03/F03 (Guardian learning history) per the Dashboard milestone backlog.

### 2026-12-09 (Dashboard milestone)

- Reused OTP for guardian, teacher, therapist, and admin navigation. Role routing uses the confirmed backend account and staff rosters refresh against their current grants.
- Added guardian Sharing and Play next, teacher assignments and completion status, and a therapist practice summary with baseline, recheck and saved plan history.
- Assignment runs keep existing session/event sync and use manifest-pinned response IDs for completion. Assignment evidence stays outside baseline and recheck scoring.
- Added migration `51ebd7aa621c` for assignment links, one completion per assignment, and explicit recheck-score provenance. See the API contract for access and historical visibility.

### 2026-12-09 (Week 1 catalog and recovery)

- Listed all 16 scheduled keys, including both Tower event keys. The three existing published manifests, their content versions, and review statuses carry forward. Other keys expose their documented event contracts with unpublished content and unconfirmed content locales.
- Persisted fetched manifests with active Flutter runs so newer pinned content can be resumed offline. The original bundled versions continue to work for saved runs without a cached manifest.
- Recorded media and contract questions in the activity signal map and engineering observations in the content review checklist. Which Word? and Watch the Pond remain provisional pending human sign-off.

### 2026-12-08 (F4 + B5: comfort & accessibility settings, guardian access & support diagnostics)
- Built:
  - **B5 (Guardian access & support diagnostics):**
    - Added `RequestIdMiddleware` (`backend/app/request_id.py`) and wired it into `backend/app/main.py` (with CORS `allow_headers` and `expose_headers` for `X-Request-ID`), echoing safe client request IDs (`^[A-Za-z0-9._-]{1,64}$`) or generating a fresh UUIDv4 on every response.
    - Updated `POST /events/batch` (`backend/app/api/events.py`) to emit PII-free `safar.sync` outcome logs (`request_id`, `role`, `total`, `accepted`, `duplicates`, `rejected`, and rejection `reasons`) without logging child personal data or raw payloads.
    - Added authorization & diagnostics integration suite `backend/tests/test_access_diagnostics_api.py` covering cross-child guardian denial + `access_log` recording, the full role/care-team permission matrix (`guardian`, `teacher` with `teacher_share` on/off, `therapist`, `admin`, unauthenticated), `X-Request-ID` echo/sanitization/CORS, and `caplog` proof that failed sync logs contain zero PII.
    - Documented request ID propagation, PII-free sync tracing, and access auditing in `docs/api-contract.md`.
  - **F4 (Functional comfort & accessibility settings):**
    - Added `ComfortPreferences`, `ComfortStore` (`SecureComfortStore` / `MemoryComfortStore`), and `ComfortController` (`app/lib/comfort_controller.dart`), wired into `Services`, `main.dart`, `SafarApp`, and `AppHarness`, persisting Calm mode, Reduced motion, Larger text, and Activity sound across restarts without ever coupling comfort to skill scores.
    - Added calmer low-saturation palettes (`SafarTheme.latinCalm`, `SafarTheme.urduCalm` in `app/lib/ui/safar_theme.dart`), hid bright corner blocks in `ColorBlocksPage` during calm mode, applied `MediaQuery.disableAnimations` for reduced motion and a `≥ 1.35×` `TextScaler` boost for large text in `SafarApp`.
    - Added the **Comfort & display** panel (`comfort-settings-panel`) in `SettingsScreen` (`app/lib/ui/settings_screen.dart`), respected muted sound in *Which word?* (`app/lib/ui/assessment_screen.dart`) with an inline **Turn sound on** shortcut listening live to `ComfortController`, and hardened narrow-screen 2× text scale layouts (`SyncStatusPanel` `Wrap`, `ActivityPlayShell` compact pause `IconButton` + ellipsized title, stacked *Which word?* choice cards when scaled > 1.5×).
    - Added English, Urdu RTL, and Roman Urdu LTR strings and Flutter tests (`app/test/comfort_accessibility_test.dart`) proving preference persistence across restart, muted-sound recovery, and zero-overflow 2× text scale across Login, Child Picker, Child Edit, Guardian Progress, Settings, Today, and *Which word?* in both Urdu RTL and Roman Urdu LTR.
- Files: `backend/app/request_id.py`, `backend/app/main.py`, `backend/app/api/events.py`, `backend/tests/test_access_diagnostics_api.py`, `docs/api-contract.md`, `app/lib/comfort_controller.dart`, `app/lib/{services,main,app}.dart`, `app/lib/ui/{safar_theme,color_blocks_page,settings_screen,activity_page,assessment_screen,children_gate}.dart`, `app/lib/l10n/{app_en,app_ur,app_ur_Latn}.arb`, `app/lib/l10n/gen/*`, `app/test/support/app_harness.dart`, `app/test/comfort_accessibility_test.dart`, `PROJECT.md`, `CLAUDE.md`.
- Next: All 10 handoff roadmap modules (B4, F1+B1, F2+B2, F3+B3, F5, F4+B5) are complete and verified; ready for PR review and end-to-end QA.

### 2026-12-08 (F5: child profiles, edit flow, and onboarding draft recovery)
- Built:
  - Added `ApiClient.updateChild(...)` (`PATCH /children/{id}`) and `ApiClient.updateConsent(...)` (`POST /children/{id}/consent`) in `app/lib/api/api_client.dart`, and fixed `ChildrenController.refresh()` so edits immediately refresh the active `_playing` child summary.
  - Upgraded onboarding draft recovery (`app/lib/onboarding/onboarding_controller.dart`, `app/lib/ui/onboarding/onboarding_flow.dart`): added `restoredFromDraft` indicator banner (`onb-draft-restored`) with a **Start fresh** (`discardDraft()`) action, plus an explicit **Reload options** (`onb-reload-options`) retry card when `GET /onboarding/options` fails offline.
  - Added Guardian Child Profile Edit screen (`app/lib/ui/child_edit_screen.dart`, opened via `edit-child-<id>` on Child Picker) supporting partial `PATCH /children/{id}` updates (`name`, `date_of_birth`, `avatar`, `home_languages`) and optional permission updates via `POST /children/{id}/consent` with inline validation, `422` field mapping, offline **Reconnect and save**, and `403` access-change recovery without touching onboarding drafts.
  - Updated `ChildPickerScreen` (`app/lib/ui/children_gate.dart`) to detect unfinished sibling drafts (**Resume adding a child**), distinguish `403` role/access errors from offline errors on `_LoadFailed`, and updated `HomeScreen` (`app/lib/ui/home_screen.dart`) to handle `403` access changes cleanly with **Back to child list**.
  - Added localized strings (`en`/`ur`/`ur_Latn`) and Flutter tests (`app/test/child_edit_test.dart`) verifying draft resume/discard, child edit + consent + offline retry + draft isolation, child switching isolation, and `403` access recovery.
- Files: `app/lib/api/api_client.dart`, `app/lib/children_controller.dart`, `app/lib/onboarding/onboarding_controller.dart`, `app/lib/ui/onboarding/onboarding_flow.dart`, `app/lib/ui/child_edit_screen.dart`, `app/lib/ui/children_gate.dart`, `app/lib/ui/home_screen.dart`, `app/lib/l10n/{app_en,app_ur,app_ur_Latn}.arb`, `app/lib/l10n/gen/*`, `app/test/child_edit_test.dart`, `PROJECT.md`, `CLAUDE.md`.
- Next: F4 (functional comfort & accessibility settings, 2× text scale pass in Urdu RTL & Roman Urdu LTR) and B5 (guardian access & support diagnostics).

### 2026-12-08 (F3 + B3: guardian progress, practice plan, and scoring consistency)
- Built:
  - **B3 (Progress, practice, and scoring consistency):**
    - Fixed `backend/app/rechecks/service.py` `_anchor()` so 6-week rechecks never open before all 7 Week-1 days are complete and always anchor to `max(Week1Progress.completed_at)` across nonconsecutively completed days.
    - Populated `TodayOut.finished_activities` during `phase="recheck"` in `backend/app/api/today.py` (while keeping `activities` as remaining recheck tasks for backwards compatibility).
    - Added shared consistency fixture suite `backend/tests/test_progress_plan_consistency.py` verifying Today, guardian progress, practice plans, therapist overrides, late sync, baseline preservation, and recheck transitions end-to-end.
  - **F3 (Guardian progress & practice plan UX):**
    - Added `PracticePlan` / `PlanModuleWeight` models (`app/lib/api/models.dart`) and `ApiClient.plan(...)` (`app/lib/api/api_client.dart`).
    - Upgraded `Week1ProgressScreen` (`app/lib/ui/week1_progress_screen.dart`) with a plain-language **Next step** card (+ **Open Today** button), **Current activities** & **Optional practice (re-offers)** card, non-diagnostic **Practice plan** module breakdown, **6-week check-in** progress card, completed-day summary, and explicit loading, empty, and partial-unavailable states.
    - Updated `HomeScreen` (`app/lib/ui/home_screen.dart`) with plain-language next-action guidance across Week 1, Practice Plan, and Recheck phases plus explicit loading text, sharing localized activity/module labels in `app/lib/ui/common.dart`.
    - Added English, Urdu RTL, and Roman Urdu LTR strings and expanded fixture tests in `app/test/week1_screens_test.dart` covering incomplete, nonconsecutive, completed/plan, and recheck-due states.
- Files: `backend/app/rechecks/service.py`, `backend/app/api/today.py`, `backend/tests/test_progress_plan_consistency.py`, `app/lib/api/{models,api_client}.dart`, `app/lib/ui/{common,week1_progress_screen,home_screen}.dart`, `app/lib/l10n/{app_en,app_ur,app_ur_Latn}.arb`, `app/lib/l10n/gen/*`, `app/test/week1_screens_test.dart`, `PROJECT.md`, `CLAUDE.md`.
- Next: F5 (child profiles & onboarding recovery) and F4 (functional comfort & accessibility settings), then B5 (guardian access & support diagnostics).

### 2026-12-08 (F2 + B2: shared activity play shell & versioned stimulus catalog)
- Built:
  - **B2 (Versioned activity & stimulus catalog):**
    - Added immutable versioned manifests (`backend/app/catalog/manifests.py`) for `stars_not_clouds`, `watch_the_pond`, and `which_word` capturing `activity_version`, `content_version`, `review_status`, `locales`, `timing`, `assets`, and `trial_schema`.
    - Added Alembic migration `d4f92a8c1b6e` adding nullable `content_version VARCHAR(32)` to `activity_runs`, bound automatically on `POST /activity-runs` (without altering idempotency payload hashes for omitted defaults) and exposed on `ActivityRunOut` and `GET /children/{id}/today` `resumable_run`.
    - Added `GET /catalog/activities` and `GET /catalog/activities/{activity}?content_version=...` (`backend/app/api/catalog.py`) and integration tests (`backend/tests/test_catalog_api.py`) proving active runs resume with their original content version after a newer catalog version is published.
    - Documented the catalog contract in `docs/api-contract.md` and added `docs/content-review-checklist.md` for content-team sign-off on `which_word` and `watch_the_pond`.
  - **F2 (Reusable play shell & manifest-driven activities):**
    - Added `ActivityPlayShell` (`app/lib/ui/activity_page.dart`) reused by both `StarsNotCloudsScreen` and `AssessmentScreen` for instructions, explicit Pause/Resume during active play, storage-error recovery, and results.
    - Added `ActivityManifest` model + `ApiClient.activityManifest(...)` + `ActiveRun.contentVersion` pinning so Stars, Pond, and Which Word consume scripted timings and pairs from the pinned manifest (with built-in offline defaults).
    - Added **Play word again** audio replay in `which_word` and upgraded `watch_the_pond` and `which_word` stimulus tiles to consistent high-contrast styled cards across Android & web.
    - Added localized strings (`gamePause`, `wordReplay`) in English, Urdu RTL, and Roman Urdu LTR, and expanded Flutter tests (`stars_not_clouds_test.dart`, `assessment_screen_test.dart`, `week1_recovery_test.dart`).
- Files: `backend/app/catalog/*`, `backend/app/api/catalog.py`, `backend/app/schemas/catalog.py`, `backend/app/models/sessions.py`, `backend/alembic/versions/d4f92a8c1b6e_add_activity_run_content_version.py`, `backend/app/start_requests.py`, `backend/app/schemas/{activity_runs,today}.py`, `backend/app/api/activity_runs.py`, `backend/app/week1/recovery.py`, `backend/app/main.py`, `backend/tests/{test_catalog_api,test_week1_recovery_api}.py`, `docs/{api-contract,content-review-checklist}.md`, `app/lib/api/{models,api_client}.dart`, `app/lib/play_start_store.dart`, `app/lib/ui/{activity_page,stars_not_clouds_screen,assessment_screen,home_screen}.dart`, `app/lib/l10n/{app_en,app_ur,app_ur_Latn}.arb`, `app/lib/l10n/gen/*`, `app/test/{stars_not_clouds_test,assessment_screen_test,week1_recovery_test}.dart`, `PROJECT.md`, `CLAUDE.md`.
- Next: Pair F3 + B3 (guardian progress, practice plan, and scoring consistency across day transitions and late sync).

### 2026-12-08 (F1 + B1: offline sync, active-run resume, and recovery contracts)
- Built:
  - **B1 (Backend recovery contracts):**
    - Extended `backend/app/week1/recovery.py` and `backend/app/schemas/today.py` so `GET /children/{id}/today` returns `resumable_run` with `accepted_event_ids` for all three playable Week-1 activities (`stars_not_clouds` v2, `watch_the_pond` v2, `which_word` v1) without requiring a DB migration.
    - Documented the full idempotency, resumable-run, and client failure-recovery matrix in `docs/api-contract.md`.
    - Added integration tests in `backend/tests/test_recovery_contracts_api.py` and extended `backend/tests/test_week1_recovery_api.py` covering session/run start retries & `409` conflicts, `PATCH` run/session idempotency, replayed/overlapping/intra-batch-duplicate/mixed-rejected event batches (proving zero duplicate rows), late arrivals after closed sessions & Week-1 completion, and fixed-schedule resumable runs.
  - **F1 (Flutter offline & resume UX):**
    - Extended `app/lib/play_start_store.dart` to persist `ActiveRun` context and pending `SessionFinish` across restarts.
    - Added deterministic UUIDv5 trial/quit event IDs and `savedEventIds` resume to `AssessmentScreen` (`watch_the_pond` and `which_word`), matching `stars_not_clouds`.
    - Upgraded `SyncStatusPanel` (`app/lib/ui/settings_screen.dart`) with explicit status badges and plain-language messages for **Saved on device**, **Sending…**, **Sync failed** (with **Reconnect and sync**), **Held back**, and **Synced**, surfaced on Today, Week 1 Progress, Settings, and offline launch.
    - Added offline-launch saved-activity resume (`offline-resume-card`) in `HomeScreen`, explicit **Reconnect** / **Reconnect and start** / **Reconnect and save** actions across Today, ChildrenGate, and Onboarding, and `409` start/finish conflict recovery.
    - Added English, Urdu RTL, and Roman Urdu LTR strings and expanded Flutter tests (`assessment_screen_test.dart`, `week1_recovery_test.dart`, `onboarding_screens_test.dart`).
- Files: `backend/app/week1/recovery.py`, `backend/app/schemas/today.py`, `backend/tests/test_recovery_contracts_api.py`, `backend/tests/test_week1_recovery_api.py`, `docs/api-contract.md`, `app/lib/play_start_store.dart`, `app/lib/api/models.dart`, `app/lib/ui/{assessment_screen,home_screen,settings_screen,week1_progress_screen,children_gate}.dart`, `app/lib/ui/onboarding/onboarding_flow.dart`, `app/lib/l10n/{app_en,app_ur,app_ur_Latn}.arb`, `app/lib/l10n/gen/*`, `app/test/{assessment_screen_test,week1_recovery_test,onboarding_screens_test}.dart`, `PROJECT.md`, `CLAUDE.md`.
- Next: Pair F2 + B2 (activity player shell, versioned activity/stimulus catalog, and content-team review for `which_word` / `watch_the_pond`).

### 2026-12-07 (B4: reproducible dev setup, fictional seed, and CI expansion)
- Built:
  - Added an idempotent, development-only fictional data seeder (`backend/app/dev_seed.py`, run via `python -m app.dev_seed`) that creates fictional staff accounts (admin, therapist, teacher), a demo school, and a demo guardian with three fictional children covering Day 1 fresh, Day 2 with a `which_word` re-offer, and Week 1 complete with baseline `skill_scores`, an active `plan`, and a therapist care-team grant.
  - Added regression tests (`backend/tests/test_dev_seed.py`) covering fresh seeding, `/today` + `/week1-progress` + `/profile` + `/plan` outputs, idempotency across re-runs, and the non-development environment guard.
  - Updated `backend/app/config.py` so `Settings` loads repo-root `.env` and `backend/.env` regardless of working directory, and documented the `docker-compose.local.yml` port-`5433` override in `.env.example`.
  - Extended `.github/workflows/ci.yml` with `mypy app`, clean-DB single-head / drift (`alembic check`) / downgrade-reupgrade checks, double-run seed verification, a `flutter` job (`dart format`, `flutter analyze --no-fatal-infos`, `flutter test`), and a `contract-smoke` job running `flutter test test_e2e` against live FastAPI + Postgres + MinIO.
  - Updated `README.md` with reproducible PowerShell and Unix instructions for Docker, migrations, seeding, and all test commands.
- Files: `backend/app/config.py`, `backend/app/dev_seed.py`, `backend/tests/test_dev_seed.py`, `.env.example`, `.github/workflows/ci.yml`, `README.md`, `PROJECT.md`, `CLAUDE.md`.
- Next: Pair F1 + B1 (offline/resume UX and session/event recovery contracts), then F2 + B2 and F3 + B3 per the handoff roadmap.
- Notes/gotchas: `contract-smoke` in GitHub Actions starts MinIO via `docker run` rather than a `services:` block because GitHub Actions `services:` has no `command:` field and MinIO requires `server /data`. `flutter analyze` uses `--no-fatal-infos` until the 27 Flutter SDK deprecation infos from the Dec 4 snapshot are resolved.

### 2026-11-30 (intern handover; branches joined)
- Built: the intern handover guide (`docs/HANDOVER.md`, rendered to `docs/Safar-Intern-Handover.pdf` by `docs/build_handover_pdf.py`). Merged `claude/child-fks` into this branch and added the Alembic merge revision `92959b5fc007`, which joins the two heads that both branched from `2e7a14f9c6d3` (`3f8b25a0d7e4` refresh tokens, `7c4b2e9d1a35` child FKs). Closes 2026-11-03 Next (c). `tests/test_events_api.py` now combines both sides: the `child_id` fixture from the FK branch and the `rejected_events` field from the contract fixes. `tests/test_scoring_service.py` uses `datetime.now(UTC)` instead of `date.today()` (current ruff flags DTZ011).
- Files: `docs/HANDOVER.md`, `docs/Safar-Intern-Handover.pdf`, `docs/build_handover_pdf.py`, `backend/alembic/versions/92959b5fc007_merge_refresh_tokens_and_child_foreign_.py`, `backend/tests/{test_events_api,test_scoring_service}.py`, `PROJECT.md`, `CLAUDE.md`.
- Verified: `alembic heads` shows one head; ruff, black and `mypy app` are clean. The test suite was not run locally (Docker was not running); CI runs it on the PR.
- Next: merge the stacked PRs in order, then hand over to the interns (see `docs/HANDOVER.md` §1).

### 2026-11-05 (Flutter app, slice 2: onboarding)
- Built: onboarding, the child picker and "add a child" in `app/`. PROJECT.md §6 "Onboarding" and PRD FR-1 to FR-4.
  - **After sign-in** the app loads `GET /me/children`. With no children it starts onboarding. Otherwise it shows "who is playing?": a card per child (placeholder avatar, name, age band), an "add a child" button and sign-out. Tapping a child opens a placeholder home ("{name} is playing", change child, the debug queue pre-filled with that child's id).
  - **The flow** (`lib/onboarding/`, `lib/ui/onboarding/`):
    - One question per screen, in the PROJECT.md order: consent; guardian name and relationship; child name; date of birth; area; school or home school; then, for school only, the school and the class; home languages; gender (optional); avatar (optional); review.
    - Every screen has a progress bar, "Question n of m", big choice tiles and buttons, and back. The two optional questions have skip. The review screen has "change" links.
    - The phone is the signed-in phone and is never asked. No question was added.
  - **Answers and validation:**
    - The date of birth uses the date picker, limited to ages 5 to 12. A date outside the range gets a kind message addressed to the guardian.
    - Messages appear in a calm band just above the buttons, never in error red: the screenshots showed them falling below the fold.
    - Choices come from `GET /onboarding/options`. School search uses `q` (debounced), and "my child's school isn't in the list" lets the guardian type a new name.
  - **Draft:** every change is saved as a draft in secure storage, keyed to the signed-in user and to the kind of run (first child or sibling), so it survives an app restart. It is cleared on success and on sign-out, because it holds a child's name and date of birth.
  - **Submit:** `POST /onboarding`.
    - A 422's messages are placed next to their question: by field, or by wording for the backend's body-level checks, which name no field. The flow then jumps to the first question with a message. Network errors keep everything.
    - After success the app refreshes `/me/children` and shows the picker.
    - If nobody has picked a language yet, it follows the home languages: Urdu at home means Urdu script, otherwise English at home means English.
  - **Add a child:** the same flow, with consent asked again (it is per child). The guardian question is skipped when this device remembers the guardian's answers from an earlier onboarding (secure storage, cleared on sign-out). Otherwise it is asked, because no endpoint returns them (see gaps).
  - **Strings:** 106 new keys in en, ur and ur_Latn, all first drafts marked for native review. Option keys from the server map to labels and fall back to the key, so a new option doesn't break a screen. Avatars are placeholder icons in coloured circles (CONTENT).
- Files: `app/lib/onboarding/{onboarding_answers,onboarding_controller,onboarding_store}.dart`, `app/lib/ui/onboarding/{onboarding_flow,onboarding_steps,labels}.dart`, `app/lib/ui/{children_gate,avatar_badge,home_screen,queue_debug_screen}.dart`, `app/lib/children_controller.dart`, `app/lib/{main,app,services,locale_controller}.dart`, `app/lib/api/{api_client,models}.dart`, `app/lib/l10n/*`, `app/test/{onboarding_controller_test,onboarding_screens_test,login_screens_test}.dart`, `app/test/support/{app_harness,fake_http}.dart`, `app/integration_test/{foundations_flow,foundations_test,onboarding_screenshots_test}.dart`, `app/test_driver/integration_test.dart`, `app/test_e2e/foundations_backend_test.dart`, `app/pubspec.{yaml,lock}` (`flutter_driver`, an SDK dev dependency already in the lock as transitive, with nothing downloaded), `app/.gitignore` (`/screenshots/`), `PROJECT.md`, `CLAUDE.md`.
- Verified:
  - 82 unit and widget tests pass; `flutter analyze` is clean and `dart format` is applied. New coverage:
    - steps for the first child and a sibling; every validation, including the age edges on the exact birthdays;
    - draft restore after a restart, never shown to another user, cleared on sign-out and on success;
    - the request body; 422 mapping, both by field and by wording;
    - the full flow through the screens, a sibling, back to the picker, offline submit, and the language follow-up;
    - every screen in all three languages at tablet landscape, tablet portrait and phone sizes, with no overflow and the right direction.
  - **Pixel_Tablet emulator** (`flutter test integration_test/foundations_test.dart -d emulator-5554 --dart-define=API_DEV_PORT=8010`), against the real backend:
    - It signs in, onboards "E2E Ali" through every screen (new school, class 2), sees him in the picker, and adds "E2E Sara" (home school) with no guardian question.
    - It picks Ali and runs the event-queue checks (6 `signal_events`, `source = game`).
    - Postgres has both `children` rows under one guardian, with the new school row, plus a `consents` row each (version 1.0, audio on, video and teacher sharing off, not revoked) and no `skill_scores` or `plans` (rule #10).
  - The same flow passes on the host (`flutter test test_e2e`).
  - **Screenshots:** `flutter drive --driver=test_driver/integration_test.dart --target=integration_test/onboarding_screenshots_test.dart -d emulator-5554` saved all 13 onboarding screens (plus the consent message) in English and Urdu to `app/screenshots/onboarding/`, which is gitignored. Reviewed:
    - Right-to-left is correct in Urdu: the progress bar fills from the right and the buttons mirror.
    - The two problems found are fixed: the hidden message, and a Latin comma in Urdu.
- Not verified:
  - Roman Urdu screenshots (they are only in the widget tests).
  - Phone-sized screenshots on a device (only the widget tests).
  - TalkBack.
- Next: slice 3 (the week-1 shell and `/today`).
- Notes/gotchas:
  - **Contract gaps:**
    - (a) No endpoint returns the guardian's name and relationship, so on a new device "add a child" asks them again. `POST /onboarding` requires them but ignores them for an existing guardian.
    - (b) The backend's body-level checks (age range, school) come back with `loc: ["body"]`, so the app places them by matching English wording.
    - (c) 422 messages are server English even in Urdu.
    - (d) `GET /onboarding/options` returns every school any guardian has typed, to everyone, and the dev database already shows test schools. Privacy and moderation need a decision.
  - **Content gaps:**
    - the terms of use and privacy notice the consent screen refers to don't exist;
    - every new string needs native Urdu and Roman Urdu review;
    - Urdu renders in the system Naskh font, not Nastaliq;
    - avatars are placeholders.
  - The progress total changes when "school" adds two questions (10 becomes 12).
  - Widget tests that reach real async (secure storage, HTTP) need real-time turns between pumps (`AppHarness.settle`).

### 2026-11-05 (Flutter app: contract fixes adopted, first device run)
- Built: the app side of the 2026-11-03 backend contract fixes, plus the first run on the Android emulator.
  - **Refresh tokens** (`lib/api/api_client.dart`, `lib/auth/token_store.dart`):
    - Secure storage holds the access token, the refresh token and the access token's expiry.
    - `ApiClient` refreshes 10 minutes before expiry, or after a 401, and then retries the call once.
    - Refreshes are serialised: one at a time, and a caller holding an access token that has already been replaced just picks up the new one. A spent refresh token is never replayed, because a replay would sign the user out everywhere.
    - The session ends only when the server refuses the refresh itself. If the server can't be reached, the session is kept.
    - Sign-out waits for any refresh in flight, calls `POST /auth/logout`, and always clears the device, even offline.
  - **Refused events:** the queue parks exactly the events named in `rejected_events` (reason `unregistered_activity` or `no_access`) and deletes the rest, in one call. The one-at-a-time re-send is gone, except to narrow down a 422. A response whose counts don't add up changes nothing and is retried later.
  - **activity_version:** `QueuedEvent.create` takes the version from `activityVersions`, a copy of the signal map's version table, so an event can't carry a version that isn't in the table. `stars_not_clouds` is 2.0.0.
  - **Android build:**
    - `ndkVersion` comes from `safarNdkVersion=30.0.16248370` in `android/gradle.properties`, the NDK installed on this machine.
    - `android.builder.sdkDownload=false` makes a missing SDK component fail the build instead of downloading.
    - `path_provider_android` is pinned below 2.3. It comes in through `flutter_secure_storage`, and 2.3 switched to the `jni` package, which needs CMake, a native NDK build and platform 35.
- Files: `app/lib/api/{api_client,models}.dart`, `app/lib/auth/{auth_controller,token_store}.dart`, `app/lib/events/{event_queue,queued_event}.dart`, `app/lib/main.dart`, `app/lib/ui/queue_debug_screen.dart`, `app/test/{api_client_test,event_queue_test,login_screens_test}.dart`, `app/test/support/fake_http.dart`, `app/integration_test/foundations_flow.dart`, `app/android/app/build.gradle.kts`, `app/android/gradle.properties`, `app/pubspec.{yaml,lock}`, `PROJECT.md`, `CLAUDE.md`.
- Verified:
  - 52 unit and widget tests pass; `flutter analyze` is clean and `dart format` is applied.
    - Refresh: before expiry, after a 401, three concurrent 401s sharing one refresh, a refused refresh ending the session, an unreachable refresh keeping it.
    - Logout: online, offline, and waiting for a refresh in flight.
    - Refused events: parked by id, a response that doesn't add up changing nothing, 422 narrowing.
    - The version table.
  - **On the Pixel_Tablet emulator** (`flutter test integration_test/foundations_test.dart -d emulator-5554 --dart-define=API_DEV_PORT=8010`), against the real backend, with real Android secure storage and SQLite, in this order:
    - signed in through the screens with the dev code;
    - refreshed with two concurrent callers, which produced one `POST /auth/refresh`;
    - onboarded a test child;
    - synced 3 events from the debug screen, then 3 more, then re-sent those 3 (3 duplicates);
    - parked a `no_access` event, with only 4 batch calls in total;
    - signed out (`/auth/logout` 204), after which the old refresh token got 401.
    - Postgres then held 6 `signal_events` rows for the child, all `source = game` and `activity_version = 2.0.0`, with one row each for the re-sent ids.
  - The host run (`flutter test test_e2e`) passes the same flow.
  - **The web build from Chrome:** the debug web build was served on `localhost:5180` and driven in the user's Chrome through the Claude in Chrome extension. It signed in with the dev code, reached home and signed out. The backend log shows a CORS preflight passing for `/auth/otp/request`, `/auth/otp/verify`, `/auth/me` and `/auth/logout`.
- Not verified: the browser test runner (`flutter test --platform chrome`) fails on this machine with "Connection closed before test suite loaded" before any test loads, so there is no automated web test yet. The in-app browser pane can't drive Flutter web while it is hidden, because the page doesn't draw.
- Next: slice 2 (onboarding screens).
- Notes/gotchas:
  - **SDK components were installed by accident.** The first `flutter build apk` this session ran before `android.builder.sdkDownload=false` existed. The Android Gradle plugin downloaded NDK 28.2.13676358 (2.2 GB, complete) and platform `android-36` (complete), and left an empty `platforms/android-35` folder when the build was stopped. Nothing was removed afterwards; deleting them is the owner's call. The app now builds against NDK 30.0.16248370.
  - The app's `compileSdk` is Flutter's default, 36, so the build now relies on `android-36`, which arrived through that accident. Before it, only `android-37.0` was installed.
  - Even with refresh serialised, if a refresh response is lost after the server has rotated the token, the device keeps the spent token, and the next refresh replays it and signs the user out everywhere. Only a short server-side grace period for the previous token can fix that.
  - Port 8000 is still another project's server; use the backend on 8010 here.

### 2026-11-03 (backend contract fixes for the app)
- Built: the four contract gaps the Flutter foundations slice reported.
  - **CORS** (`app/main.py`): browsers can call the API, for the Flutter web dashboards (D5). In development any `http://localhost` or `http://127.0.0.1` port is allowed (`flutter run -d chrome` picks a random port). Elsewhere only `CORS_ORIGINS` (comma-separated) is allowed. Credentials stay off because auth is a bearer header.
  - **Refused events are named:** `POST /events/batch` now returns `rejected_events: [{event_id, reason}]` with reason `unregistered_activity` or `no_access`, alongside the existing counts. The app can park exactly those events instead of re-sending one at a time to find them.
  - **`activity_version` strings:** a table in `docs/activity-signal-map.md` gives the exact string per activity: `2.0.0` for the four v2 payloads, `1.1.0` for the three with added optional fields, `1.0.0` otherwise. Scoring still reads the payload's shape, not the string.
  - **Refresh tokens** (`app/auth/refresh.py`, table `refresh_tokens`, migration `3f8b25a0d7e4`): `/auth/otp/verify` now also returns `refresh_token` and `expires_in`. `POST /auth/refresh` rotates the refresh token on every use; replaying a spent one revokes all of that user's tokens. `POST /auth/logout` revokes one. Refresh tokens last 90 days (`REFRESH_TTL_DAYS`) and are stored as HMACs only. Access tokens still last 7 days, so the current app keeps working until it adopts refresh.
- Files: `backend/app/{main,config}.py`, `backend/app/auth/refresh.py`, `backend/app/api/{auth,events}.py`, `backend/app/models/{auth,__init__}.py`, `backend/app/schemas/{auth,events}.py`, `backend/alembic/versions/3f8b25a0d7e4_refresh_tokens.py`, `backend/tests/{test_refresh_and_cors,test_events_api,test_auth_api}.py`, `docs/activity-signal-map.md`, `.env.example`, `PROJECT.md`, `CLAUDE.md`.
- Verified: 379 tests pass. ruff, black and mypy are clean. The migration round-trips and `alembic check` shows no drift.
- Next:
  - (a) In the app (Flutter developer): store and use the refresh token, park events from `rejected_events`, and switch the debug events to the version table.
  - (b) Once the app refreshes, shorten `TOKEN_TTL_HOURS`, e.g. to 12.
  - (c) The `claude/child-fks` branch adds a migration on the same parent (`2e7a14f9c6d3`). When the branches meet, re-parent one of the two migrations (or add an Alembic merge revision) so there's a single head.
- Notes/gotchas: Docker Desktop failed to start again because of the stale-socket problem in `%LOCALAPPDATA%\Docker\run`. Moving `run` and the `docker-secrets-engine` folder aside and starting Docker once fixed it, as before.

### 2026-11-03 (Flutter app, slice 1: foundations)
- Built: the Flutter project in `app/` (package `safar`, org `org.mediatiz.safar`; Android and web targets), with no onboarding, games or dashboards yet.
  - **Languages:** ARB files for `en`, `ur` (Urdu script, right-to-left) and `ur_Latn` (Roman Urdu), plus an app-bar language switch that remembers the choice. Roman Urdu is its own locale rather than a variant of `ur`: it is a different script with its own strings, and it runs left-to-right. Flutter would lay out anything with language code `ur` right-to-left, so the app sets the direction from the chosen language. Keeping the language code `ur` lets voice lines be shared between Urdu and Roman Urdu later.
  - **API client** (`lib/api/`): dio, with a base URL from `--dart-define=API_BASE_URL` (debug default `http://10.0.2.2:<API_DEV_PORT>` on Android, `localhost` on web), typed models for `/auth/otp/request`, `/auth/otp/verify`, `/auth/me` and `/events/batch`, and errors mapped to kinds. Error text never includes request bodies, and there is no HTTP logging, so phone numbers stay out of logs.
  - **Auth:** the bearer token lives in `flutter_secure_storage`. A 401 on an authenticated call signs the device out. Offline at start-up, a stored token is trusted.
  - **Login screens:** phone number, then code. One question per screen, big buttons, digits always left-to-right. `dev_code` is shown in debug builds only.
  - **Offline event queue** (`lib/events/`, sqflite): each event gets a UUID v4 on the tablet when it happens and is written to SQLite before any network call. Pending events go oldest-first in batches of 50 to `POST /events/batch`, and a row is deleted only once the server has answered for it (accepted or duplicate). Network, 5xx, 429, 401 and other errors keep everything and retry with exponential backoff (2 s doubling to 5 min, jittered). When the server refuses events (per-event `rejected`, or a 422 for the batch), the queue re-sends that batch one event at a time to find them and parks them on the device, never deleting them. The app never sends `source`.
  - **Debug screen** (debug builds only): queue length, held-back count and last sync result, plus a "sync now" button and a way to queue 3 test `stars_not_clouds` v2 events for a child id. A `[event_queue] sync …` log line gives counts only.
- Files: `app/` (`pubspec.yaml`, `l10n.yaml`, `lib/{main,app,config,services,locale_controller}.dart`, `lib/api/`, `lib/auth/`, `lib/events/`, `lib/ui/`, `lib/l10n/` with generated `gen/`, `test/`, `test_e2e/`, `integration_test/`, Android manifests: INTERNET permission, `supportsRtl`, cleartext HTTP for the debug build only), `PROJECT.md`, `CLAUDE.md`.
- Verified:
  - 43 unit and widget tests pass; `flutter analyze` is clean and `dart format` is applied.
    - Queue: persistence across a restart, batching and order, retry for each error kind, auto-sync backoff, a lost response re-sent as duplicates, refused and malformed events parked, concurrent syncs sharing one pass.
    - API client: request shapes, the bearer header and error mapping.
    - Login screens: the full flow, validation, a wrong code, offline, Urdu right-to-left and Roman Urdu left-to-right, a saved token, and no overflow at tablet landscape, tablet portrait and phone sizes in all three languages.
  - `flutter build web --debug` builds.
  - **End to end on the host against the real backend** (`flutter test test_e2e --dart-define=E2E_API_BASE_URL=…`): signed in through the real screens with the dev code, onboarded a test child through `POST /onboarding` as that guardian, queued 3 events from the debug screen and synced them, synced 3 more and re-sent the same 3 (the server reported 3 duplicates), and had an event for a child the guardian can't play as parked. Postgres then held exactly 6 `signal_events` rows for the child, all `source = game`, with one row each for the re-sent ids.
- Not verified:
  - **The Android emulator.** Flutter 3.47's Gradle plugin forces an NDK download for every Android app (`forceNdkDownload`), and NDK 28.2.13676358 isn't installed here, so `assembleDebug` fails before building anything. `integration_test/foundations_test.dart`, the same flow on a device with real secure storage, is written but has never run. Installing that NDK (Android Studio → SDK Manager → NDK (Side by side) 28.2.13676358) should unblock it.
  - **The web build against the backend.** The backend has no CORS middleware (an `OPTIONS` preflight gets a 405), so a browser can't call it from another origin. This matters for the dashboards (D5) and is a backend change.
- Next: slice 2 (onboarding), once the NDK is installed and the device integration test passes.
- Notes/gotchas:
  - On this machine port 8000 is taken by another project's Django server (on 127.0.0.1), so the emulator's 10.0.2.2:8000 would reach the wrong server. This slice used the backend on 8010 (`--dart-define=API_DEV_PORT=8010`).
  - `sqflite_common_ffi` is pinned below 2.4 (sqlite3 2.x), because sqlite3 3.x builds SQLite through native-asset hooks.
  - Host widget tests that do real HTTP have to start requests in the test zone and let real time pass with `runAsync` between pumps (`_io` in `integration_test/foundations_flow.dart`). A request started inside `runAsync` hangs on the connection pooled in the fake zone. `flutter_test` also answers every real HTTP request with 400 until `HttpOverrides.global = null` is set.
  - The Urdu and Roman Urdu strings are a first draft and need a native speaker's review.
  - The Android application id is the template's `org.mediatiz.safar.safar`. Change it before the first release build if the owner prefers `org.mediatiz.safar`.

### 2026-11-02 (child foreign keys)
- Built: closes 2026-10-29 Next (e) and the 2026-09-29 blocker. Migration `7c4b2e9d1a35` adds `child_id → children.id` FKs, `ON DELETE CASCADE`, on `signal_events`, `skill_scores`, `plans`, `sessions` and `week1_progress`. Deleting a child is the parent data-delete path and none of these rows mean anything without the child; every child-owned table added since already cascades the same way (reasoning is in the migration docstring). Before adding the constraints the migration counts orphan rows per table (a `child_id` with no `children` row), prints the counts, and deletes the orphans. Deleting orphan plans/sessions also removes their `plan_modules`/`activity_runs` through the existing cascades. The downgrade drops the constraints only; deleted orphans are not restored. Models carry the matching `ForeignKey`s.
- Tests: a `child_id` fixture in `tests/conftest.py` wraps `real_child()`. 13 test files that wrote rows for random `uuid4()` children now use it, and their hand-written cleanup is gone. `real_child()`'s teardown is now just "delete the child, then the guardian", because everything else cascades. Read-only and pure-function tests still use random ids. Three DB-constraint tests (`test_database_refuses_agent_row_without_model`, `test_activity_run_rejects_failed_status`, `test_week1_progress_rejects_out_of_range_day`) now use a real child. Otherwise the FK violation would raise the `IntegrityError` they expect and they would pass without testing their own CHECK.
- Files: `backend/alembic/versions/7c4b2e9d1a35_child_foreign_keys.py`, `backend/app/models/{events,scoring,sessions}.py`, `backend/tests/conftest.py`, `backend/tests/fixtures/children.py`, 13 files in `backend/tests/`, `PROJECT.md`, `CLAUDE.md`.
- Verified: 373 tests pass. ruff, black and `mypy app` are clean. The migration round-trips (`downgrade -1` → `upgrade head`) and `alembic check` shows no drift. Orphan cleanup was checked on seeded orphans (a session with an activity run, week-1 rows): the counts printed, the rows were deleted, and the cascade removed the activity run.
- Next: `access_log.child_id` deliberately stays FK-free (an audit log should outlive the child). `tests/test_safety_model.py` leaks one `guardians` row per run (it deletes the child but not the guardian).
- Notes/gotchas: with the system principal (tests, jobs), writing for a child that doesn't exist is now an `IntegrityError` (a 500 through the API), not a silent orphan. Client paths are unchanged: auth already 404s there.

### 2026-10-29 (auth, tutor safety, confidence trial, remaining backend)
- Built, in five commits:
  - **Event source:** `signal_events.source` (game/agent) with `model` and `prompt_version`, both required for agent rows (DB CHECK). The client can only submit game events; `app/events/service.py: record_agent_event` writes agent events server-side. Scoring and the comfort-pattern detector read game events only.
  - **Login, roles, audit log:** phone OTP (`/auth/otp/*`, HMAC-stored 6-digit codes, 5-minute expiry, 5 tries, 3 requests per 10 minutes), JWT bearer tokens, `users`, `care_team_grants`, `access_log`. Every child route checks access (`app/auth/access.py` has the matrix) and logs the attempt, refusals included. Onboarding now requires the guardian's own OTP-verified phone, which closes the old "anyone with the phone number can attach a child" TODO. Support-signal origin, submitter and reviewer now come from the caller. Plan overrides record who made them. `python -m app.auth.create_admin` makes the first admin.
  - **Tutor safety layer** (`app/tutor/`): a swappable model client (Bedrock Converse API or a fake). Input screening uses keyword lists in Urdu script, Roman Urdu and English plus a model classifier. Fixed templates handle disclosure, self-harm, danger and jailbreak attempts; disclosures and danger requests open safety flags. Output checks cover diagnosis labels, personal-info requests, secrecy/dependence, claims to be human, unlisted phone numbers and length, followed by a model judge that fails closed. Turn limits, an AI-disclosure line on each new conversation, and `tutor_turns` as our own transcript (admin-only).
  - **Confidence trial:** a `confidence_builder` module with effort-praise rules. Ability praise gets one rewrite, then the safe fallback. Each reply's praise type is recorded as a provisional agent event (`tutor_confidence`), and admins can rate replies. The module only runs if the child's plan includes it. Off unless `TUTOR_ENABLED` and `TUTOR_CONFIDENCE_TRIAL` are set.
  - **Remaining backend:** 6-week re-checks (the daily job opens them; `/today` serves the repeated tasks; completion recomputes and replans), tier-1 struggle (`/sessions/{id}/struggle`), tier-2 struggle flags, guardian notices (only after struggle on two different days), low-mood setbacks counting half in `oops_try_again`, and admin review queues for safety flags and support signals.
- Files: `backend/app/{auth,tutor,events,struggle,rechecks,jobs}/`, `backend/app/api/{auth,care_team,tutor,notices,reviews}.py` and every existing router, `backend/app/models/{auth,tutor,progress,events,__init__}.py`, `backend/app/schemas/{auth,tutor,reviews,sessions,today,support,events}.py`, `backend/app/scoring/{service,oops_try_again}.py`, `backend/app/support/patterns.py`, `backend/app/config.py`, `backend/pyproject.toml` (PyJWT), 5 migrations (`e2f7a9c04d18` … `2e7a14f9c6d3`), `backend/tests/` (conftest, auth fixtures, and test files for event source, auth, tutor safety, tutor API, confidence trial, and struggle/re-checks), `.env.example`, `PROJECT.md`, `CLAUDE.md`.
- Verified: 373 tests pass. ruff, black and mypy are clean. All five migrations round-trip (`downgrade -5` → `upgrade head`) and `alembic check` shows no drift.
- Next:
  - (a) The owner confirms the 2026-10-29 access and tutor decisions.
  - (b) A native Urdu speaker and a safeguarding professional review the templates and keyword lists, and the helpline numbers are verified.
  - (c) Choose the SMS provider for OTP. Production refuses to send codes until then.
  - (d) Get Bedrock access, then run the 37-case eval through the real tutor prompt.
  - (e) Add the missing FKs from `signal_events`, `skill_scores`, `plans`, `sessions` and `week1_progress` to `children`. Not done yet: many tests insert rows for children that don't exist.
  - (f) Calm-mode down-weighting needs the `sensory_setup` "calm mode on" payload fixed in the signal map.
  - (g) The adult trial itself.
- Notes/gotchas:
  - Tests run as the internal `system` principal by default (`tests/conftest.py`); mark a test `@pytest.mark.auth` to exercise real tokens.
  - `authorize_child` commits the audit row straight away, so ORM objects loaded before it are expired. Re-read attributes after the call, not before.
  - On this machine the Bash tool sometimes rewrites `\u` escapes inside heredocs. `app/tutor/language.py`'s regex was written with `chr(92)` to keep escapes in the file.

### 2026-10-26 (tutor model hosting)
- Built: no code. Tested Alif-1.0-8B locally (38 cases × Alpaca template, tutor-guided safety re-run, bare-template subset, Llama 3.1 8B baseline; scripts and results live outside the repo). Owner settled D8's hosting model on a paid API with zero data retention; logged in §11.
- Files: `PROJECT.md`, `CLAUDE.md`.
- Next: pick the provider. Run the eval on 2–3 API models (e.g. Claude Haiku/Sonnet on Bedrock, a GPT model on Azure) and check their under-13 terms.
- Notes/gotchas: Alif must be prompted with the Alpaca template (`### Instruction:` / `### Response:`). With a bare template it writes multiple-choice exam questions instead of answering.

### 2026-10-19 (week-1 follow-ups)
- Built: the code-side follow-ups from the entry below, on top of it.
  - **Confidence facets:** `about_me` (keyed self-perception items with age-band confidence caps .3/.5/.7 and an acquiescence check; `ITEM_KEYS` is empty until the items are authored) and `level_choice` (challenge calibration: each choice against the level that day's tower rounds support, computed on the server). `self_confidence` now combines its facets with pre-declared age-band weights (20/40/40 for 5–7, 27/36.5/36.5 for 8–10, 33/33/33 for 11–12). The band comes from the child's date of birth in `recompute_scores`.
  - **Per-trial v2 payloads** for `stars_not_clouds` and `watch_the_pond`: d′ mapped onto 0–100 (anchors 0 → 0, ≥ 3 → 100 [DP]), with commission and omission rates in evidence. This closes the v1 gap where never tapping looked like perfect impulse control. v1 payloads still score as before.
  - **Comfort-pattern detector** (`support/patterns.py`): opens a `pending_review` `app_pattern` sensory_need signal at ≥ 6 comfort reductions across ≥ 3 sessions, excluding the first session [DP]. It never confirms a signal itself.
  - **One recompute pipeline** (`scoring/pipeline.py`): scores → pattern detector → plan → `flag_serious_signals()`, used by both `POST /score` and day-7 completion. So the 2026-10-05 decision "`flag_serious_signals()` runs after every recompute" is finally true; before this, nothing called it.
  - **Mood:** `sessions.mood_before/after` is a −2..+2 valence (migration `b4d8f2a61c37`). Old free-text moods become NULL; downgrade casts back to text.
  - **Re-offers:** `GET /today` returns `reoffer` in week 1: activities skipped on an earlier day, never completed, offered once and optionally (`week1/gate.py: activities_to_reoffer`).
- Files: `backend/app/scoring/{about_me,level_choice,pipeline,service,common,stars_not_clouds,watch_the_pond}.py`, `backend/app/support/patterns.py`, `backend/app/api/{scoring,activity_runs,today}.py`, `backend/app/week1/gate.py`, `backend/app/models/sessions.py`, `backend/app/schemas/{sessions,today}.py`, `backend/alembic/versions/b4d8f2a61c37_mood_valence_on_sessions.py`, `backend/tests/` (new: `fixtures/children.py`, `test_scoring_about_me.py`, `test_scoring_level_choice.py`, `test_support_patterns.py`, `test_week1_reoffer.py`; extended: the common, stars, pond, service and sessions tests), `docs/activity-signal-map.md`, `PROJECT.md`, `CLAUDE.md`.
- Verified: 282 tests pass. ruff, black and mypy are clean. Both new migrations round-trip (`downgrade -2` → `upgrade head`) and `alembic check` shows no drift. The mood migration was also checked against a real row: "calm" became NULL and "1" became 1.
- Next:
  - (a) Content only: the `about_me` items and keys, and the `what_would_you_do` scene rubric.
  - (b) Auth/roles, so the support-signal endpoints (and everything else) check who is calling. This is Phase 2-sized work.
  - (c) Use mood as a covariate. The report wants setbacks that coincide with low mood or calm mode down-weighted in `oops_try_again`; the data now exists, but extractors don't see session mood yet.
  - (d) Scheduled 6-week re-evaluation.
  - (e) Hand the signal map to the Flutter dev.
- Notes/gotchas:
  - For 5–7-year-olds, all three self_confidence facets at their week-1 confidences combine to about .46, below the .5 gate. So `confidence_need` mostly won't fire for the youngest band until the facets are validated. That follows from the report's own caps and weights; flagging it as a product effect.
  - The d′ anchors are a design proposal, not norms. Clark's age-adjusted versions sat at d′ 1.24–1.84, so typical children may land around 40–60.

### 2026-10-19 (week-1 redesign implemented)
- Built: brought the backend in line with the adopted week-1 design (`docs/activity-map-research.md` + the 2026-10-19 decision rows).
  - **Schedule:** `week1/schedule.py` follows the report's 7-day table. That is 15 activities (the tower mini-game logs two keys, `oops_try_again` + `level_choice`), and five tasks repeat on days 4–7. Removed from week 1: `wait_for_the_bell`, `chat_with_a_character`, the standalone `distraction_garden`, and `mood_check_in` (mood is session-level now, via `sessions.mood_before/mood_after`).
  - **Skill model:** 12 keys in a new `scoring/dimensions.py` — 9 scored, `articulation`/`expressive_language` captured only, `social_communication` reserved. `recompute_scores` refuses any other dimension.
  - **Remaps:** `which_word` → `speech_perception` (chance-corrected); new `what_would_you_do` extractor → `social_problem_solving`. Its scene rubric is empty until the reviewer panel sets it, so it writes no score yet.
  - **Distractor condition:** `watch_the_pond` scores clean trials only. `distractor_cost` is an evidence sub-score, and the half-decrement is exploratory evidence only.
  - **Deleted extractors:** `name_the_picture` (latency score), `distraction_garden`, `wait_for_the_bell`, `mood_check_in`, `sensory_setup`.
  - **Other extractor changes:**
    - `stars_not_clouds`: impulse_control only; RT CV is evidence only.
    - `follow_instructions`: partial credit → `wm_verbal`; `auditory_comprehension` only after a passed vocabulary check; repeat requests are no longer a penalty.
    - `copy_the_pattern`: span averaged across runs.
    - `story_and_questions`: first-attempt score plus sub-scores.
    - `read_and_answer` (v2 payload): decoding-gated; below sentence level = no score.
    - `how_does_she_feel` (v2 payload): correctness from target/selected on the server, per-emotion evidence.
    - `oops_try_again`: per-setback persistence index.
  - **Confidence:** `scoring/common.py` replaces `confidence_from_trials` with `reliability_confidence`: r₀ at n₀, adjusted with Spearman–Brown, capped, times quality factors (completion from `quit.trials_remaining`, anticipatory responses under 200 ms). Every component is stored in `evidence.confidence_components`, and each task's r₀/n₀ carries a [LIT]/[DP] tag.
  - **One row per dimension:** `recompute_scores` combines several tasks into a single row per dimension (confidence-weighted, components kept in evidence). Previously working_memory and auditory_comprehension got one row per task, and the plan engine read whichever sorted last.
  - **Plan rules:** `speech_need` and `sensory_need` read a new **`support_signals`** table (migration `a7e3c91d5b20`) through `Profile.has_confirmed()`. `social_need` reads `social_problem_solving` OR `emotion_recognition`.
    - A guardian/teacher speech concern starts `pending_review` and fires only after `PATCH /support-signals/{id}` confirms it with a `reviewer_id` (rule #8). Low `speech_perception` never fires it.
    - Guardian/therapist sensory input is confirmed on arrival. An `app_pattern` needs a human to confirm it.
    - Valid kind × origin pairs are DB-CHECKed. The API refuses `app_pattern`. Confirmed signal IDs go into `plans.rationale.support_signals`.
    - None of this is an onboarding question (rule #10).
  - **Catalog and registry:** `plan_engine/catalog.py` drops the deferred activities and `mood_check_in`. `REGISTERED_ACTIVITIES` drops `distraction_garden` and `mood_check_in`. The safety rule `very_low_sensory_regulation` is removed.
  - **Docs:** rewrote `docs/activity-signal-map.md` and refreshed the §6 skill table, tables, API and plan-rule sections here.
- Files: `backend/app/week1/schedule.py`, `backend/app/scoring/{common,dimensions,service,stars_not_clouds,watch_the_pond,follow_instructions,copy_the_pattern,story_and_questions,read_and_answer,which_word,how_does_she_feel,oops_try_again,what_would_you_do}.py` (5 extractors deleted), `backend/app/plan_engine/{rules,service,catalog}.py`, `backend/app/safety/rules.py`, `backend/app/models/{support,__init__}.py`, `backend/app/schemas/{support,events}.py`, `backend/app/support/service.py`, `backend/app/api/support_signals.py`, `backend/app/main.py`, `backend/alembic/versions/a7e3c91d5b20_create_support_signals_table.py`, `backend/tests/` (new: `test_scoring_common.py`, `test_scoring_service.py`, `test_scoring_what_would_you_do.py`, `test_support_signals_api.py`; rewritten: the schedule, plan-engine and per-extractor tests), `docs/activity-signal-map.md`, `PROJECT.md`, `CLAUDE.md`.
- Verified: fresh Postgres → `alembic upgrade head`, `downgrade -1` → `upgrade head`, `alembic check` shows no drift. 252 tests pass. ruff, black and mypy are clean.
- Next:
  - (a) Content: the `what_would_you_do` scene rubric (Pakistani reviewer panel); `about_me` items and their keying; `level_choice` calibration plus its extractor; then the `self_confidence` facet weights (20/40/40 for 5–7 → 33/33/33 for 11–12).
  - (b) `stars_not_clouds`/`watch_the_pond` v2 per-trial events so d′, commission per no-go trial and omissions can be scored.
  - (c) The comfort-pattern detector that opens `app_pattern` signals. Its thresholds are open, with no novelty baseline yet.
  - (d) Gate `support_signals` endpoints by role once auth lands.
  - (e) A mood valence scale (−2..+2) on `sessions.mood_before/after`, which are still free strings.
  - (f) Hand the signal map to the Flutter dev. Payload changes that need a version bump: `read_and_answer` v2, `how_does_she_feel` v2, `watch_the_pond` `distractor`, `oops_try_again` `setback_id`, `follow_instructions` `phase: vocab_check`, `story_and_questions` sub-score fields.
  - (g) Licences for CAFE, MAIN and USAT are still unchecked.
- Notes/gotchas:
  - Confidence values drop sharply under the new function. A 12-trial run that used to read 0.6 now reads about 0.22, so the plan engine will use the fallback (confidence_builder + focus_attention) much more often until a child has full runs. The report predicted this.
  - Rule #2 ("every activity emits events mapped to a skill dimension") is now strained by `sensory_setup`: it maps only to the comfort profile and, through a confirmed pattern, to `routine_sensory`, never to a score. Worth an explicit wording exception if the owner agrees.
  - On this Windows machine, Python's default file encoding is cp1252, so `Path.write_text()` without `encoding="utf-8"` corrupts em dashes. Use the edit tools or pass the encoding explicitly.

### 2026-10-19 (activity-map decisions)
- Built: no code — committed the week-1 activity-map research report (`docs/activity-map-research.md`, written 2026-10-05, plus its per-area notes in `research/week1-activity-map/`) and got the owner's calls on its four open decisions: adopt the revised week-1 design as the target; `speech_need` = guardian/teacher concern under human review now, human-rated audio later; `social_need` reads `social_problem_solving` OR `emotion_recognition`; `sensory_need` = guardian/therapist input OR human-confirmed comfort pattern. All logged in §11.
- Files: `docs/activity-map-research.md`, `research/week1-activity-map/*.md`, `PROJECT.md`, `CLAUDE.md`.
- Next: implement the adopted design — (a) rewrite `backend/app/week1/schedule.py` to the new 7-day table; (b) add `speech_perception`/`social_problem_solving` keys, remap `which_word`/`what_would_you_do`, drop/park the removed activities' extractors; (c) reliability-based confidence function in `scoring/common.py`; (d) update `plan_engine/rules.py` for the three rule changes (and a guardian-input path + human-confirmed pattern flag for sensory, a concern path for speech); (e) rewrite `docs/activity-signal-map.md` to match; (f) check CAFE, MAIN and USAT licences before using any of their content.
- Notes/gotchas: every threshold, trial count and reliability figure in the report is a literature estimate or design proposal, not a measured property of this app — keep the tags when moving numbers into code comments. The §6 skill-dimension table is now stale (flagged in place) until the code catches up.

### 2026-10-05 (owner decisions)
- Built: no code — owner answered the open-questions round. Resolved D1 (Urdu script + Roman Urdu + English), D2 (5–12; briefly 5–18, revised same day), D3 (Android tablet), D5 (Flutter), D7 (keep gender, minimal lists), tutor scope (skill modules + 12 LMS subjects with templates + open chat for anything else), D6's access model (encryption + least privilege + audit log; country still open), notification split (learning-struggle → parent after the tutor tries first; safety flags → owner's team), two-tier "extreme struggle" definition, 6-week scheduled re-evaluation, `flag_serious_signals()` runs after every recompute. LLM hosting direction set (hybrid), Urdu model research taken on by the owner — logged as D8. Added `.claude/launch.json` (`backend` config) for one-click dev server.
- Files: `PROJECT.md`, `CLAUDE.md`, `.claude/launch.json`.
- Next: (a) confirm the exact core-subject list (custom four known: AI Mind, Media Mind, SEL, Environmental Literacy) and how the LMS exposes content; settle SEL-subject vs `social_emotional`-module overlap; (b) design per-concept subject mastery tracking (separate from `skill_scores`); (c) wire `flag_serious_signals()` after every recompute; (d) 6-week re-evaluation scheduler; (e) age-banded content for 5–12 (bands 5–7, 8–10, 11–12) across all activities; (f) still-pending content work: rubrics for `what_would_you_do`/`about_me`/`level_choice`, mood-to-valence scale, Phase 0 interview guide; (g) fix `docs/activity-signal-map.md` (built count is 14 incl. partials not 13, "blocked" wording per §12).
- Notes/gotchas: these doc changes (and all the 2026-09-29 ones) are uncommitted on `demo/frontend-test-harness`, which never merges — move them to a docs branch off `main`. §12's "Interest-based personalization" and "five modules only" text predates the scope decision; the decision log is authoritative where they differ.

### 2026-09-29 (scope review)
- Built: no code — incorporated a team review of the tutor-agent direction (Zurraiz's agent, written up as a PDF; Kazim's architecture recommendations). Fixed a real bug the review caught: `signal_events` had no way to tell a game-produced event from an agent-produced one, so an agent's dialogue judgment could become a permanent, unflagged `skill_score` — contradicting §12's own stated rule about agent judgment not silently becoming a score. Adopted the fix (`source`/`model`/`prompt_version` fields, provisional scoring for agent-sourced events), the week-1-agent-free constraint, Kazim's Learner State + Adaptive Policy layering, and an expanded safety spec. Corrected §1's framing (never a "screening tool" — PRD.md already said "not a diagnostic tool"; the tutor changes delivery, not the product). Reverted two implicitly-assumed points back to genuinely open rather than silently deciding them: D4 (conversation partner) and "tutor" scope (5 modules vs. also school subjects) — both flagged back to the owner instead.
- Files: `PROJECT.md`, `CLAUDE.md`.
- Next: get the owner's call on D4 and tutor scope; then start the `confidence_builder`-only spike (feature-flagged, adults first) in parallel with closing the listed blockers (auth/roles, missing FKs to `children`, `flag_serious_signals()` wiring, Phase 0 interviews).
- Notes/gotchas: the review's citations to "Voice Play Library", "Learning Ecosystem Blueprint", "Implementation & Team Plan", and two intern briefs aren't in this repo — couldn't independently verify those specific documents, but everything checkable against `PRD.md` (D4 open, offline-tolerant requirement, "not a diagnostic tool", "process audio/video on the device where possible") matched. Worth getting those docs into `research/` or `docs/` if they're going to keep being cited as decision history — right now this file is the only source of truth other sessions can actually read.

### 2026-09-29 (later still)
- Built: no code — researched 5 established clinical autism screening instruments (M-CHAT-R/F, SCQ, CAST, AQ-Child/AQ-Adolescent, SRS-2) at the team's request, to check whether their construct lists, age-banding practice, or norming approach should change anything about our own 12-dimension skill model or `age_band` design.
- Files: `PROJECT.md`, `CLAUDE.md`.
- Next: (a) legal/IP — do not reference these instruments' item wording, ordering, or scoring formulas as a starting point for anything, logged in the decision log; keep activities/scoring independently derived. (b) two candidate future skill dimensions logged for later, not urgent: restricted/repetitive behavior & rigidity (distinct from `sensory_regulation`), attention-switching/cognitive flexibility (distinct from `impulse_control`/`distractibility`). (c) sanity-check activity content across the full 5–12 age range — AQ/SRS-2 reword items per age band rather than rescale a single item; worth a lighter version of the same check on our own activities.
- Notes/gotchas: no change needed to baseline-referencing (rule #3) or the single continuous `age_band` approach — the two instruments whose age range most overlaps ours (SCQ: 4+, CAST: 4–11) don't age-band within that range either, and the reason instruments like AQ/SRS-2 do split (differing population norms per age) doesn't apply to a baseline-referenced design in the first place.

### 2026-09-29 (later)
- Built: no code — ran 4 parallel deep-research passes (autism/ADHD special-interest evidence, general interest-personalization theory, LLM-generated child content safety precedent, measurement-validity of reskinned cognitive tasks) after the owner asked to record each child's interests/strengths and use an LLM to generate JSON that customizes the games and dialogue activities per child. Added §12 "Interest-based personalization" reclassifying the idea with that research and **correcting an assumption made earlier in this same design pass** ("mechanics fixed, theme purely cosmetic = automatically score-neutral") — dedicated research found stimulus salience/preference can independently move reaction time and accuracy in autism and ADHD specifically, even with every timing/trial parameter held constant. Revised the architecture from "LLM generates a theme per child" to "LLM matches/fills a small curated, pre-validated template library" and added concrete validity safeguards (fixed target/non-target role assignment, per-template piloting, theme pinned during score-trending, theme-change-as-baseline-reset).
- Files: `PROJECT.md`, `CLAUDE.md`.
- Next: author the first template library (~15–20 themes) and the `child_interests` table + tutor-agent tool to populate it; pilot at least two templates against each other on the same task before trusting cross-theme score comparability, per the validity constraints above.
- Notes/gotchas: this is the second time in one design pass that a "should be safe by construction" assumption didn't survive actually researching it (first was "needs a human" vs. "needs a rubric" two turns ago) — worth remembering as a pattern for this project specifically: check evidence before treating an engineering-clean split (mechanics vs. content, human vs. agent) as a safety guarantee.

### 2026-09-29
- Built: no code — ran deep research (parallel agents) on evidence-based interventions per skill dimension after the owner clarified the product is actually a tutoring application (AI agent-based tutor, profile from week-1 play, games/API as tools). Corrected an initial framing mistake once the owner pushed back ("we are replacing the human with an agent, that's the whole point"): "blocked on content design"/"blocked on Phase 3" in `docs/activity-signal-map.md` meant the deterministic scoring extractor needed a pre-authored rubric, not that a human had to be in the interaction. Added §12 "Tutor-agent delivery model" reclassifying every item as agent-buildable-now / needs-pilot-validation / stays-human, and logged the decision that rule #8 (human-in-the-loop for referrals/plan overrides) stays as-is under this direction.
- Files: `PROJECT.md`, `CLAUDE.md`.
- Next: pick one module (confidence_builder is the strongest evidence fit — Bandura self-efficacy + Mueller & Dweck effort-praise) and design the actual agent architecture (tools, system prompt, profile-as-context) as a follow-up, once the owner wants to resume prototyping. `docs/activity-signal-map.md`'s "blocked on content design"/"blocked on Phase 3" wording should get updated too so it stops re-triggering the same misreading for the next person who reads it.
- Notes/gotchas: rule #8 is unchanged and was explicitly confirmed, not assumed — watch that it doesn't quietly erode as the tutor-agent design gets built out (e.g. an agent that "drafts a referral for review" is a different, larger scope change than what was confirmed here).

### 2026-09-28 (Track C, #16)
- Built: `media_objects` table (`app/models/media.py` — real FKs to `children.id`, `activity_runs.id`, `consents.id`; `kind` CHECK-constrained to audio/video) and `POST /media/upload-url`. Checks, in order: child exists (404) → `activity_run_id` actually belongs to a session for *this* child, not just that it exists (404 — otherwise a client could attach media to another child's activity run by guessing its id) → the child's current active consent (`revoked_at IS NULL`, same lookup `POST /children/{id}/consent` already uses) has the `audio`/`video` flag matching `kind` (403 if not — rule #6, checked server-side, never trusted from the client). Presigned PUT URL is generated with boto3 against MinIO (`app/storage.py`) — signing is local/HMAC, no network call, so it's computed *before* the DB insert rather than after (a signing failure can't leave an orphan row with no usable URL).
- Also fixed a real gap this issue exposed: nothing provisioned the MinIO bucket the app is configured to use (`docker-compose.yml` only starts the MinIO *server*). Tried a `minio/mc` one-shot bootstrap container first (the standard pattern) - neither `minio/mc` nor `quay.io/minio/mc` pull in this environment (same Docker Hub distribution problem the 2026-09-24 build log entry already hit for `minio/minio` itself, apparently now hitting `mc` too). Went with `ensure_bucket_exists()` in `app/storage.py` instead, called from `app/main.py`'s FastAPI `lifespan` on every startup (idempotent - swallows `BucketAlreadyOwnedByYou`/`BucketAlreadyExists`, re-raises anything else) - no extra container needed.
- Verified end-to-end, not just via mocks: fresh Postgres *and* fresh MinIO volumes, `alembic upgrade head` → `downgrade -1` → `upgrade head`, then a real `uvicorn` process, a real `POST /media/upload-url` call, an actual `PUT` of bytes to the returned presigned URL (200), and `list_objects_v2` confirming the object landed in MinIO under the exact `storage_key`. 152 tests pass (6 new); ruff/black/mypy clean.
- Files: `backend/app/models/media.py`, `backend/app/api/media.py`, `backend/app/schemas/media.py`, `backend/app/storage.py`, `backend/app/main.py`, `backend/app/models/__init__.py`, `backend/pyproject.toml` (added `boto3`), `backend/alembic/versions/35d78e387717_create_media_objects_table.py`, `backend/tests/test_media_api.py`, `docker-compose.yml` (net no-op — added then removed the `mc` service once it proved unpullable).
- Next: this was the last of the 6 originally-scoped Track C issues (#11-#16). Remaining open cross-track gaps this track's build log has flagged along the way, for whoever picks them up: no module→activity catalog (#14), nothing auto-triggers plan regeneration when week 1 completes (#14), nothing calls `flag_serious_signals()` yet (#15).
- Notes/gotchas: `Consent`→`Child` has no cascade delete (`children.guardian_id` FK has none either) - deleting a `Guardian`/`Child` in a script or test needs to delete `Child` before `Guardian` explicitly; found this the manual way while cleaning up the end-to-end verification's own test data.

### 2026-09-28 (Track C, #15)
- Built: `safety_flags` table (`app/models/safety.py` — status CHECK-constrained to open/reviewed/referred/dismissed; `child_id` has a real FK to `children.id` now that Track A's identity tables are on `main`, unlike sessions/activity_runs/signal_events/skill_scores which predate it and still don't) and serious-signal rule definitions (`app/safety/rules.py`, `service.py`). Rules reuse Track B's `plan_engine.rules.Profile` directly (latest skill score per dimension) rather than re-deriving it — same shape, no reason to duplicate it. Threshold is deliberately much stricter than plan_engine's "low" (score < 15 vs < 40, same confidence ≥ 0.5 gate): plan_engine's threshold is expected to fire often (it drives normal module selection), a safety signal needs to be rare. PLACEHOLDER pending Phase 0 clinical input, same caveat PROJECT.md already puts on plan_engine's thresholds. `flag_serious_signals()` is idempotent per rule — won't open a duplicate flag while one's already `open` for the same child+rule, but does re-flag if a prior flag was resolved (dismissed/reviewed) and the condition still holds. Rule #8/FR-27: firing a rule only ever inserts a row for a human to look at later — nothing here contacts anyone or changes a score/plan.
- Files: `backend/app/models/safety.py`, `backend/app/safety/rules.py`, `backend/app/safety/service.py`, `backend/app/models/__init__.py`, `backend/alembic/versions/313935531bb7_create_safety_flags_table.py`, `backend/tests/test_safety_model.py`, `backend/tests/test_safety_rules.py`, `backend/tests/test_safety_service.py`.
- Next: #16 media upload (depends on Track A's `consents` table, which is on `main` now — unblocked).
- Notes/gotchas: **nothing calls `flag_serious_signals()` anywhere yet** — no endpoint owns this per the API v0 table (there's no `/safety` route listed), and the natural trigger point (after every score recompute? after every session? a scheduled sweep?) is a cross-track/product call, not something to guess at here. Same class of gap as #14's plan-generation trigger. Also: only skill-score-based rules exist for now; session-level signals (extreme quit rates, mood) would need a defined mood vocabulary and a decision about what counts as "extreme" — deliberately not invented here, same reasoning as #14's missing module→activity catalog.

### 2026-09-28 (Track C, #14)
- Built: `GET /children/{id}/today`. While `current_day_index()` (#13) is not `None`, returns that day's scheduled activities (`phase: "week1"`). Once week 1 is complete, looks up the active plan (`plan_engine.service.current_plan`, from Track B) and returns `phase: "plan"` with the `plan_id`. 404s (not a 500 or a misleadingly-empty 200) if week 1 is done but no active plan exists yet.
- Files: `backend/app/api/today.py`, `backend/app/schemas/today.py`, `backend/app/main.py`, `backend/tests/test_today_api.py`.
- Next: #15 safety flags, #16 media upload (both unblocked, independent of this).
- Notes/gotchas — two real gaps this issue surfaced but does not fix, both flagged rather than papered over:
  1. **No module → activity catalog exists.** PRD FR-18 ("each module a set of activities tagged by skill and difficulty") isn't built by any track yet — so once `phase: "plan"`, `activities` is always `[]`. This needs a product/content decision (which activities belong to which module), not an engineering guess, before anyone can fill it in.
  2. **Nothing auto-generates a plan when week 1 finishes.** `regenerate_plan()` (Track B) exists but nothing calls it automatically — today a plan only exists if `PUT /plan` (therapist override) was used. Until something wires "week1 complete -> recompute scores -> regenerate plan", every child will hit the 404 branch here the moment they finish day 7. Same underlying gap Track B's own 2026-09-24 build log entry already flagged from the other side (scores -> plan wiring); this is the missing "week1 done -> trigger it" half.
- Depends on #13 (branched from `track-c/week1-schedule-gate`, not `main`) — PR is stacked and should be reviewed/merged after #36.

### 2026-09-28 (Track C, #13)
- Built: the 7-day week-1 schedule (`app/week1/schedule.py`, matching PRD §6.2's table exactly — day 7 repeats `stars_not_clouds`/`speak_this_line` per FR-9) and gate logic (`app/week1/gate.py`): `current_day_index` (next unfinished day, or `None` once week 1 is done), `is_week1_complete`, and `try_complete_day` (marks a day done once every scheduled activity has a terminal — completed/skipped/**or quit**, rule #5 — run against it). Wired `try_complete_day` into `PATCH /activity-runs/{id}` (#12) so a day actually gets marked complete as its activities finish, rather than leaving `week1_progress` a table nothing ever writes to. No calendar/date logic anywhere — completion is purely "which days have all their activities logged", so a missed day never costs the child anything (FR-7).
- Files: `backend/app/week1/schedule.py`, `backend/app/week1/gate.py`, `backend/app/api/activity_runs.py`, `backend/tests/test_week1_schedule.py`, `backend/tests/test_week1_gate.py`, `backend/tests/test_activity_runs_api.py` (added an end-to-end gate-wiring test).
- Next: #14 `GET /children/{id}/today` (depends on this — will call `current_day_index`/`activities_for_day` for week-1, fall back to the active plan once `is_week1_complete`), #15 safety flags (unblocked), #16 media upload (depends on Track A's `consents` table).
- Notes/gotchas: `try_complete_day` is idempotent (`ON CONFLICT DO NOTHING` against the `week1_progress` PK) and safe to call on every activity-run status change, not just the one that happens to finish the day — simpler than trying to detect "was this the last one" and it self-heals if a call site is ever missed. No day-ordering is enforced on `POST /activity-runs` itself (out of #12's scope); `try_complete_day` only checks "are this day's activities done", not "was the previous day done first".

### 2026-09-28 (Track C, #12)
- Built: `POST /sessions`, `PATCH /sessions/{id}` (ends session, records mood after), `POST /activity-runs`, `PATCH /activity-runs/{id}` (complete/skip/quit — status is a closed `Literal`, so a "failed" status 422s before it ever reaches the DB constraint from #11; rule #5). `POST /activity-runs` 404s on an unknown `session_id` instead of surfacing the FK violation as a 500. `activity` is validated against the same `REGISTERED_ACTIVITIES` set events already use. Both PATCH endpoints are first-write-wins/idempotent for a retried request with the same value; `PATCH /activity-runs/{id}` uses a conditional `UPDATE ... WHERE status = 'started'` (checked via rowcount) rather than a plain ORM read-then-write, so two concurrent PATCHes with different terminal statuses can't race past the check-then-set gap — the loser gets a clean 409 instead of silently overwriting the winner's status. Verified end-to-end: fresh-DB `alembic upgrade head`, `downgrade -3` → `upgrade head` round-trip, ruff/black/mypy clean, all 74 tests pass (57 existing + 17 new).
- Files: `backend/app/api/sessions.py`, `backend/app/api/activity_runs.py`, `backend/app/schemas/sessions.py`, `backend/app/schemas/activity_runs.py`, `backend/app/main.py`, `backend/tests/test_sessions_api.py`, `backend/tests/test_activity_runs_api.py`.
- Next: #13 week-1 schedule + gate logic, #15 safety flags (both unblocked), then #14 (`GET /today`, depends on #13) and #16 (media upload, depends on Track A's `consents` table).
- Notes/gotchas: no migration needed — #11 already created `sessions`/`activity_runs`; this issue was API-only. `child_id`/`session_id` still have no FK to a `children` table (Track A isn't merged yet), so a session can be created for any UUID — same tradeoff `signal_events` already made.

### 2026-09-28 (Track A, #1-6)
- Built: `guardians`, `children`, `schools`, `consents` tables + migration `c9dae9fdbc8f` (revises `0d07cdd64f6b`); onboarding pure functions (`age_in_years`/`age_band`, DOB/schooling/home-language/consent validation, phone normalisation, option constants); `POST /onboarding` (guardian + child + consent in one transaction) and `GET /onboarding/options`; `PATCH /children/{id}` and `POST /children/{id}/consent`. `children.schooling` is DB-CHECKed to `school`/`home_school` plus "school implies school_id" (rule #6-adjacent data integrity); every other option list (relationship, area, grade, language, gender, avatar) is a placeholder pending D7 and is validated in Pydantic against `onboarding/options.py`, not the DB, so extending them needs no migration. `POST /onboarding` looks guardians up by normalised phone before creating one, so a second sibling reuses the existing guardian instead of hitting the phone-unique constraint (existing name/relationship are never overwritten) — there's a TODO in `api/onboarding.py` that this needs OTP/phone verification before production. When `schooling == "school"`, the API accepts either an existing `school_id` or a new `school_name` (created in the same transaction); the DB CHECK still requires `school_id` to end up set. `POST /children/{id}/consent` inserts a new consent row and revokes the previous one — never overwrites history. Verified upgrade → downgrade → upgrade and `alembic check` show no drift; 85 tests pass (34 pre-existing + 51 new), including a test that `POST /onboarding` writes zero `skill_scores`/`plans` rows (rule #10).
- Files: `backend/app/models/identity.py`, `backend/app/models/__init__.py`, `backend/app/onboarding/{options,age,validation}.py`, `backend/app/schemas/{onboarding,children}.py`, `backend/app/api/{onboarding,children}.py`, `backend/app/main.py`, `backend/alembic/versions/c9dae9fdbc8f_create_identity_tables.py`, `backend/tests/{test_age,test_onboarding_validation,test_identity_model,test_onboarding_api,test_children_api}.py`.
- Next: no FK yet from `signal_events`/`skill_scores`/`sessions`/`activity_runs` to `children` — those tracks' `child_id` columns are still bare indexed UUIDs (see Track C's 2026-09-24 note); add the FKs in a follow-up migration now that `children` exists on `main`. Also still open: OTP/phone verification on `POST /onboarding` (see TODO in `api/onboarding.py`), and D7 (final onboarding field list) is still unresolved so the option lists in `onboarding/options.py` should be expected to change.
- Notes/gotchas: SQLAlchemy's `expire_on_commit=True` default bit a test — reading an ORM attribute after `db.commit()` *and* `db.close()` (as opposed to just commit) raises `DetachedInstanceError`; capture the plain value before closing the session instead of reading it off the object afterward. Also: a pure validator raising `ValueError` only becomes an HTTP 422 automatically when it runs inside a Pydantic validator; the same function called directly from a router body (as `PATCH /children/{id}` does, since a partial update needs to validate against the merged row, not just the request) needs an explicit `try/except ValueError -> HTTPException(422, ...)`.

### 2026-09-24 (Track C, #11)
- Built: `sessions`, `activity_runs`, `week1_progress` tables + migration `0d07cdd64f6b` (revises `c1236465921b`). `activity_runs.status` is DB-constrained to started/completed/skipped/quit (rule #5, no fail state). `day_index` is constrained to 1–7. `week1_progress` has one row per completed day (PK child_id + day_index), so missed calendar days add nothing (FR-7). Verified upgrade → downgrade → upgrade, and a from-scratch `upgrade head` on an empty DB; 30 tests pass.
- Files: `backend/app/models/sessions.py`, `backend/app/models/__init__.py`, `backend/alembic/versions/0d07cdd64f6b_create_session_tables.py`, `backend/tests/test_sessions_model.py`.
- Next: #12 sessions + activity-runs API, #13 week-1 schedule + gate.
- Notes/gotchas: the ORM class is `ChildSession` (table `sessions`) so it never shadows `sqlalchemy.orm.Session` in routers. `child_id` is an indexed UUID with **no FK** yet, the same as `signal_events`/`skill_scores`, because Track A's `children` table isn't on `main`; add the FK in a follow-up migration once it lands.

### 2026-09-24
- Built: repo scaffold (FastAPI skeleton, docker-compose, Alembic wiring, shared event schema, CI), pushed to GitHub; 17 tracking issues + branch protection on `main`; installed Docker Desktop + GitHub CLI locally and verified the full loop (`docker compose up -d` → `alembic upgrade head` → `pytest` → live `uvicorn` hitting `/health` and `/openapi.json`, plus MinIO health/console).
- Files: repo root (`README.md`, `CONTRIBUTING.md`, `TASKS.md`, `.github/`), `backend/app/{main,config,db}.py`, `backend/app/models/base.py`, `backend/app/schemas/events.py`, `backend/app/api/health.py`, `backend/alembic/`, `docker-compose.yml`.
- Next: Track A/B/C pick up their first issues (see `TASKS.md` / GitHub issues #1–#17).

### 2026-09-24 (later)
- Built: Track B complete for this pass — `signal_events` table, idempotent `POST /events/batch`, `skill_scores`/`plans`/`plan_modules` tables, the `stars_not_clouds` scoring extractor (impulse_control + sustained_attention, server-derived correctness, confidence scales with trial count), plan engine v0 (`rules.py`/`engine.py` matching PROJECT.md §6's example exactly), and `GET /children/{id}/profile` + `GET`/`PUT /children/{id}/plan`. Migrations verified upgrade/downgrade/upgrade against real Postgres at each step; 22 tests pass on `main`.
- Files: `backend/app/models/{events,scoring}.py`, `backend/app/api/{events,profile,plans}.py`, `backend/app/schemas/{profile,plans}.py`, `backend/app/scoring/stars_not_clouds.py`, `backend/app/plan_engine/{rules,engine}.py`, two new Alembic migrations, `backend/tests/` (11 new test files/fixtures).
- Next: Track A (identity/onboarding) and Track C (sessions/week-1/safety) are the remaining unclosed issues (#1–4, #11–16). Real gap to ticket: nothing yet wires "events land → scores recompute → engine generates a new plan" together — right now scoring and plan creation both exist as standalone pieces (extractor is a pure function nothing calls yet; `PUT /plan` only supports therapist override, not engine-generated plans). Needs an owner and an issue before Track B is *actually* done end to end, not just its listed checklist.
- Notes/gotchas: two migration/PR-process incidents this session, both recovered cleanly — (1) a PR accidentally merged into its stacked-parent branch instead of `main` (harmless, just meant one PR carried two issues' worth of changes); (2) real near-miss on two people generating an Alembic migration with `down_revision = None` at the same time (caught before it hit CI) — reinforces: always rebase onto latest `main` before `alembic revision --autogenerate`.
- Notes/gotchas: `minio/minio` was pulled entirely off Docker Hub — `docker-compose.yml` now points at `quay.io/minio/minio` instead. On a fresh Windows machine, Docker Desktop's "virtualization support not detected" error was fixed by `wsl --install --no-distribution` (elevated) + reboot, not a BIOS change.
