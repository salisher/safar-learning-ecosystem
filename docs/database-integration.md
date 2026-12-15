# Dec 14 database integration

Alembic revision `b6e4c0fa2d19` joined the completed Dashboard Milestone with the existing local integration. The subsequent `c81f42d039a6` revision adds speech attempts for [Speak This Line](speech-workflow.md).

```text
8b3c9e1d4a72 ─┬─ b04a71c2e9d6 ────────────────────────────────┬─ a14c87bb8250 ───────┐
              └─ c4e2a7f91b03 → d7a9f2e41c6b → e9b4c1a83f20 ─┴─ f2c8d9e15a44       │
                                                                   → a3d7e9c21b55 ──┴─ b6e4c0fa2d19
```

The local branch adds `admin_actions`. The teammate branch adds `staff_audit_events`, `activity_content_versions`, and assignment change history. Both audit tables retain their historical rows. Staff account details and Access history read both ledgers. New staff actions are written to `admin_actions`.

## Verify an upgrade

Before upgrading a development database, confirm the target with `alembic current`. Use the PostgreSQL server’s major version of `pg_dump` to create a custom-format backup outside Git. Restore it with `pg_restore` into a fresh disposable database. Compare row counts and content against the source before using the restored copy to test the upgrade.

For a fresh database or a disposable copy on either branch, point `DATABASE_URL` at that database and run the following from `backend/`.

```powershell
.\.venv\Scripts\alembic.exe current
.\.venv\Scripts\alembic.exe heads
.\.venv\Scripts\alembic.exe upgrade head
.\.venv\Scripts\alembic.exe current
.\.venv\Scripts\alembic.exe check
```

Expect `c81f42d039a6` as the only head and no new upgrade operations. Compare the pre-existing rows after the test upgrade, including both staff audit histories when present. The [Admin workflow](admin-workflow.md#isolated-tests-and-migration-cycle) covers the downgrade and re-upgrade cycle on disposable data.

The first Dec 14 integration verified upgrades to `a14c87bb8250` from a fresh database, the restored B04 backup, and the teammate revision. The restored copy and the development database each matched the original digests for 3,204 rows across 26 tables after that upgrade.

The completed milestone upgrade to `b6e4c0fa2d19` preserved the original digests for 3,223 rows across 29 tables on a restored development backup. Alembic reported no schema drift on the restored copy or on the upgraded development database.
