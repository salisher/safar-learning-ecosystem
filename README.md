# Safar — Learning Ecosystem

Product context: [`PRD.md`](PRD.md). Build context, architecture and current status: [`PROJECT.md`](PROJECT.md) (mirrored as [`CLAUDE.md`](CLAUDE.md) for AI coding assistants). Intern handover guide: [`docs/HANDOVER.md`](docs/HANDOVER.md). Flutter app details: [`app/README.md`](app/README.md).

Working on this with teammates in parallel? Read [`CONTRIBUTING.md`](CONTRIBUTING.md) first — it covers branching, migration conventions, and shared contracts.

## Prerequisites

- **Docker** (Docker Desktop on Windows/macOS, Engine on Linux)
- **Python 3.12+**
- **Flutter 3.44+ / Dart 3.13.7+** (for the Flutter app and contract smoke checks)

> **Windows notes:**
> - If Docker Desktop reports *"virtualization support not detected"* on first launch, WSL2 is usually not enabled yet. Open PowerShell **as Administrator**, run `wsl --install --no-distribution`, and restart. If it still fails, confirm CPU Virtualization is enabled in BIOS/UEFI.
> - If Git reports *"detected dubious ownership"* in this checkout, run:
>   `git config --global --add safe.directory D:/path/to/safar-learning-ecosystem`

## 1. Environment & Docker services

On Windows, start Docker Desktop and run this from the repository root:

```powershell
.\scripts\dev.ps1
```

The launcher uses the local Compose services, prepares the backend environment, applies migrations, loads the fictional accounts, and opens Flutter in Chrome. The debug login page lists the seeded roles under **Development accounts**. Choose a role to fill in its phone number, then send the OTP as usual.

Use `-BackendOnly` to run only the API, `-SkipSeed` to skip loading accounts, or `-ApiPort` and `-WebPort` to work around occupied ports. The launcher uses the local Compose endpoints for its own processes and keeps your `.env` files intact.

Copy the example env file at the repository root (the backend automatically loads repo-root `.env` and `backend/.env`; shell environment variables override both):

```powershell
# PowerShell
Copy-Item .env.example .env

# macOS / Linux
cp .env.example .env
```

Start PostgreSQL 16 and local S3/MinIO storage:

```bash
# Default ports: PostgreSQL on localhost:5432, MinIO on 9000 / 9001
docker compose up -d
```

If port `5432` is already taken on your machine or you want the local MinIO-compatible image (`pgsty/silo`), use the local override file instead (PostgreSQL on `127.0.0.1:5433`, S3 on `127.0.0.1:9000` / `9001`):

```bash
docker compose -f docker-compose.yml -f docker-compose.local.yml up -d
```

When using `docker-compose.local.yml`, uncomment the port-`5433` `DATABASE_URL` line in `.env`:

```env
DATABASE_URL=postgresql+psycopg://learning:learning@127.0.0.1:5433/learning_ecosystem
```

## 2. Backend setup, migrations & fictional dev seed

```powershell
# PowerShell (from repo root)
Set-Location backend
python -m venv .venv
.venv\Scripts\Activate.ps1
pip install -e ".[dev]"
alembic upgrade head
python -m app.dev_seed
uvicorn app.main:app --reload
```

```bash
# macOS / Linux (from repo root)
cd backend
python3 -m venv .venv
source .venv/bin/activate
pip install -e ".[dev]"
alembic upgrade head
python -m app.dev_seed
uvicorn app.main:app --reload
```

Verify the running API:
- `GET http://127.0.0.1:8000/health` → `{"status":"ok"}`
- `GET http://127.0.0.1:8000/openapi.json` → OpenAPI schema (interactive docs at `http://127.0.0.1:8000/docs`)

### Seeded fictional accounts (`python -m app.dev_seed`)

The seeder is **idempotent** and refuses to run unless `ENV=development`. In development, `POST /auth/otp/request` returns the OTP as `dev_code` (no SMS provider required):

| Role | Fictional Phone | What it provides |
|---|---|---|
| Admin | `+923000000001` | Staff, access history, content publishing and gated reviews |
| Therapist | `+923000000002` | Granted care-team access to `Demo Bilal` |
| Teacher | `+923000000003` | Shared learners, classes, assignment calendar and practice coverage |
| Guardian | `+923000000010` | Three fictional children: `Demo Ayaan` (Week 1 Day 1), `Demo Zoya` (Day 2 with `which_word` re-offer), `Demo Bilal` (Week 1 complete with baseline scores and active practice plan) |

Use a separate database for migration cycles and tests. The [Admin workflow guide](docs/admin-workflow.md#isolated-tests-and-migration-cycle) lists PowerShell commands for the [integrated migrations](docs/database-integration.md) and disposable PostgreSQL databases.

## 3. Automated checks & tests

CI (`.github/workflows/ci.yml`) runs three jobs on every push to `main` and every pull request: **backend**, **flutter**, and **contract-smoke**.

### Backend checks (from `backend/` with `.venv` active)

Set `DATABASE_URL` to a migrated disposable database before running pytest.

```bash
ruff check .
black --check .
mypy app
alembic check
pytest
```

### Flutter checks (from `app/`)

```bash
flutter pub get
dart format --set-exit-if-changed lib test integration_test test_e2e
flutter analyze --no-fatal-infos
flutter test
```

### Representative Flutter/API contract smoke check

With PostgreSQL, MinIO, and `uvicorn app.main:app --host 127.0.0.1 --port 8000` running (migrations applied):

```bash
cd app
flutter test test_e2e --dart-define=E2E_API_BASE_URL=http://127.0.0.1:8000
```

This runs `app/test_e2e/foundations_backend_test.dart` against the live FastAPI server and PostgreSQL, verifying OTP login, concurrent refresh-token rotation, child + sibling onboarding, offline SQLite queue sync, idempotent duplicate replay, rejected-event parking, and logout token revocation.

## Repo layout

See [`PROJECT.md`](PROJECT.md) §5 for the full layout and [`docs/HANDOVER.md`](docs/HANDOVER.md) §6 for the directory tour.
