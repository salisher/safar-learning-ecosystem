# Admin staff lifecycle

The dashboard shows live counts for total staff, active staff, teachers, therapists and deactivated staff. The Staff directory supports name or phone search, role and status filters, paging and refresh. Select **Account details** to see the creation date and any deactivation date, administrator ID and reason.

1. Sign in with the fictional admin `+923000000001`. The debug app shows the development OTP when the API uses `ENV=development`.
2. Open **Staff directory**, then **Create staff account**. Enter a fictional name, a unique Pakistani mobile number and the **Teacher** role. Save, search for the new account and filter by **Teacher** and **Active**.
3. Use a separate browser profile to sign in as the new teacher. Open **Classes** to confirm the teacher session works. Keep this browser profile open.
4. Return to the admin profile and open the teacher’s **Account details**. Choose **Deactivate**, enter a reason and confirm. The directory and details show the new status. An administrator can deactivate other active staff. The server protects the acting administrator and the last active administrator.
5. Refresh the teacher dashboard or select **Refresh**. The following protected request is refused and the client returns to sign-in. The original access and refresh tokens receive HTTP 401. A disabled account cannot verify an OTP.
6. Sign in separately as the fictional teacher `+923000000003`, therapist `+923000000002`, and guardian `+923000000010`. Each sees their role dashboard. An authenticated request to the admin API with any of these roles receives HTTP 403.
7. Open **Review workspace** from the admin dashboard. The empty state remains until the product owner approves which safety and support queues can appear and which fields, actions, statuses and history each queue may expose.

Accounts created in steps 2–5 should be in an isolated development database. The test API and local test databases can share the PostgreSQL instance.

## Account and access history

Open **Account details → Audit trail** to see the acting administrator, local date and time, status change and reason. Accounts created outside the API can lack a creation event. The client shows the available history without attributing a synthetic action to an administrator.

Open **Access history** to filter by action, staff UUID, child UUID or date. Choose **Apply filters** after entering IDs. Select a result to see details. **Load more** continues through the same ordered result. A deactivation invalidates outstanding codes as well as refresh and access tokens. The previous phone cannot sign in again while inactive.

## Content review

Use an isolated test API for this walkthrough. Open **Content review → New draft version**, select a supported game, and enter an unused version such as `2026.12.72`. Confirm that it stays out of the child catalog. Check the [review checklist](content-review-checklist.md) and the language and asset indicators. Enter an approval note, then publish and confirm. Verify the new version in the catalog and retrieve the previous manifest by version. Publishing affects future practice. Existing assignments, active games and their offline retries stay on the original version.

## Review permissions

The server advertises an empty queue list. Product-owner sign-off must specify each queue, permitted fields, status changes, notes, child references and visible history. Only after approval should maintainers match the displayed fields and actions to that decision and add the corresponding `safety_flags` or `support_signals` key. Existing review APIs retain their access controls and audit behavior. Widget tests exercise both workflows with fictional queue responses.

See also [teacher workflows](teacher-workflow.md) and [integrated migration checks](database-integration.md).

## Run the project on Windows

From the repository root, start services, then start the API. The checked-in local Compose override publishes PostgreSQL on `127.0.0.1:5433`. Set the host in your existing `DATABASE_URL` accordingly. Use the existing credentials and keep that setting in your local configuration.

```powershell
docker compose -f docker-compose.yml -f docker-compose.local.yml up -d
Set-Location backend
.\.venv\Scripts\alembic.exe current
.\.venv\Scripts\alembic.exe upgrade head
.\.venv\Scripts\alembic.exe check
.\.venv\Scripts\python.exe -m uvicorn app.main:app --host 127.0.0.1 --port 8000 --reload
```

In a second PowerShell session at the repository root:

```powershell
Set-Location app
flutter pub get
flutter gen-l10n
flutter run -d chrome --web-port 8755 --dart-define=API_BASE_URL=http://127.0.0.1:8000
```

## Isolated tests and migration cycle

Create a fresh database with the local Compose PostgreSQL user. The following commands derive the connection from the backend configuration and replace the database name and host. Keep the variable scoped to the test terminal. The full backend suite expects an unseeded database.

```powershell
docker compose -f docker-compose.yml -f docker-compose.local.yml exec -T postgres createdb -U learning safar_b04_test
Set-Location backend
$env:DATABASE_URL = & .\.venv\Scripts\python.exe -c "from app.config import settings; from sqlalchemy.engine import make_url; print(make_url(settings.database_url).set(host='127.0.0.1', database='safar_b04_test').render_as_string(hide_password=False))"
.\.venv\Scripts\alembic.exe heads
.\.venv\Scripts\alembic.exe upgrade 8b3c9e1d4a72
.\.venv\Scripts\alembic.exe upgrade head
.\.venv\Scripts\alembic.exe check
.\.venv\Scripts\alembic.exe downgrade 8b3c9e1d4a72
.\.venv\Scripts\alembic.exe upgrade head
.\.venv\Scripts\alembic.exe check
.\.venv\Scripts\ruff.exe check .
.\.venv\Scripts\black.exe --check .
.\.venv\Scripts\mypy.exe app
.\.venv\Scripts\pytest.exe
Remove-Item Env:DATABASE_URL
```

The Dashboard Milestone merge revision is `b6e4c0fa2d19`. See [database integration](database-integration.md) for the current head. Revision `b04a71c2e9d6` adds the administrative action ledger and a staff role/status index. Downgrading to the common ancestor removes the later tables and indexes, including both staff ledgers. Use a disposable database for downgrades and apply the verified forward migration to the local development database.

For a live test, create a separate database the same way with a new name, set `DATABASE_URL` to it in the API terminal, migrate to head and run `.\.venv\Scripts\python.exe -m app.dev_seed`. Start that API on port `8804`. Use the corresponding `API_BASE_URL` for browser testing and the following commands from `app` for Flutter verification:

```powershell
flutter pub get
flutter gen-l10n
dart format --set-exit-if-changed lib test integration_test test_e2e
flutter analyze --no-fatal-infos
flutter test
flutter build web
flutter test test_e2e --dart-define=E2E_API_BASE_URL=http://127.0.0.1:8804
```
