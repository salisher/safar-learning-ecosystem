"""B5 tests: cross-child authorization, care-team role matrix, request IDs, and PII-free sync logs."""

import logging
import uuid
from datetime import UTC, datetime

import pytest
from fastapi.testclient import TestClient

from app.db import SessionLocal
from app.main import app
from app.models import AccessLog, Child, Guardian
from tests.fixtures.auth import world

pytestmark = pytest.mark.auth
client = TestClient(app)


def _sample_event(
    *,
    child_id: str,
    session_id: str,
    run_id: str,
    activity: str = "which_word",
) -> dict:
    return {
        "event_id": str(uuid.uuid4()),
        "child_id": child_id,
        "session_id": session_id,
        "activity_run_id": run_id,
        "activity": activity,
        "activity_version": "1.0.0",
        "event_type": "response",
        "ts_client": datetime.now(UTC).isoformat(),
        "payload": {"target": "cat", "selected": "cat", "reaction_ms": 500},
    }


def test_cross_child_guardian_denied_everywhere_and_audited() -> None:
    with world(client) as w:
        child_a = str(w.children["child_a"])
        owner = w.h("parent_a")
        other = w.h("parent_b")

        sess_id = client.post("/sessions", json={"child_id": child_a}, headers=owner).json()["id"]
        run_id = client.post(
            "/activity-runs",
            json={
                "session_id": sess_id,
                "activity": "which_word",
                "activity_version": "1.0.0",
                "day_index": 1,
            },
            headers=owner,
        ).json()["id"]

        denied_calls = [
            ("GET", f"/children/{child_a}/today", None),
            ("GET", f"/children/{child_a}/week1-progress", None),
            ("GET", f"/children/{child_a}/profile", None),
            ("GET", f"/children/{child_a}/plan", None),
            ("PATCH", f"/children/{child_a}", {"name": "Tampered"}),
            (
                "POST",
                f"/children/{child_a}/consent",
                {"version": "1.0", "audio": False, "video": False, "teacher_share": False},
            ),
            ("GET", f"/children/{child_a}/care-team", None),
            (
                "POST",
                f"/children/{child_a}/care-team",
                {"phone": w.phones["teacher"], "role": "teacher"},
            ),
            ("GET", f"/children/{child_a}/access-log", None),
            ("POST", "/sessions", {"child_id": child_a}),
            (
                "POST",
                "/activity-runs",
                {
                    "session_id": sess_id,
                    "activity": "which_word",
                    "activity_version": "1.0.0",
                    "day_index": 1,
                },
            ),
            ("GET", f"/children/{child_a}/support-signals", None),
            ("GET", f"/children/{child_a}/notices", None),
        ]

        for method, path, body in denied_calls:
            resp = client.request(method, path, json=body, headers=other)
            assert (
                resp.status_code == 403
            ), f"expected 403 for {method} {path}, got {resp.status_code}"
            assert resp.headers.get("X-Request-ID")

        # Cross-child batch event is rejected with reason="no_access".
        batch = client.post(
            "/events/batch",
            json={"events": [_sample_event(child_id=child_a, session_id=sess_id, run_id=run_id)]},
            headers=other,
        )
        assert batch.status_code == 200
        assert batch.json()["accepted"] == 0
        assert batch.json()["rejected"] == 1
        assert batch.json()["rejected_events"][0]["reason"] == "no_access"

        # Unauthenticated requests receive 401.
        assert client.get(f"/children/{child_a}/today").status_code == 401

        with SessionLocal() as db:
            denied_logs = (
                db.query(AccessLog)
                .filter_by(
                    child_id=w.children["child_a"], user_id=w.users["parent_b"], granted=False
                )
                .count()
            )
            assert denied_logs >= len(denied_calls)


def test_role_and_care_team_permission_matrix() -> None:
    with world(client) as w:
        child_a = str(w.children["child_a"])
        guardian = w.h("parent_a")
        teacher = w.h("teacher")
        therapist = w.h("therapist")
        admin = w.h("admin")

        # Without grants: teacher and therapist cannot view child_a.
        assert client.get(f"/children/{child_a}/today", headers=teacher).status_code == 403
        assert client.get(f"/children/{child_a}/today", headers=therapist).status_code == 403

        # Grant teacher (child_a starts with teacher_share=True in fixture) and therapist.
        t_grant = client.post(
            f"/children/{child_a}/care-team",
            headers=guardian,
            json={"phone": w.phones["teacher"], "role": "teacher"},
        )
        assert t_grant.status_code == 201
        th_grant = client.post(
            f"/children/{child_a}/care-team",
            headers=guardian,
            json={"phone": w.phones["therapist"], "role": "therapist"},
        )
        assert th_grant.status_code == 201

        # Teacher: VIEW + PLAY allowed; MANAGE + CLINICAL denied.
        assert client.get(f"/children/{child_a}/today", headers=teacher).status_code == 200
        t_sess = client.post("/sessions", json={"child_id": child_a}, headers=teacher)
        assert t_sess.status_code == 201
        assert (
            client.patch(f"/children/{child_a}", json={"name": "Nope"}, headers=teacher).status_code
            == 403
        )
        assert client.get(f"/children/{child_a}/week1-progress", headers=teacher).status_code == 403
        assert client.get(f"/children/{child_a}/access-log", headers=teacher).status_code == 403
        assert (
            client.put(
                f"/children/{child_a}/plan",
                headers=teacher,
                json={"modules": [{"module": "focus_attention", "weight": 1.0}]},
            ).status_code
            == 403
        )

        # Turning off teacher_share immediately revokes teacher access without deleting grant.
        assert (
            client.post(
                f"/children/{child_a}/consent",
                headers=guardian,
                json={"version": "1.1", "audio": True, "video": False, "teacher_share": False},
            ).status_code
            == 200
        )
        assert client.get(f"/children/{child_a}/today", headers=teacher).status_code == 403
        assert (
            client.post("/sessions", json={"child_id": child_a}, headers=teacher).status_code == 403
        )

        # Therapist: VIEW + CLINICAL allowed; PLAY + MANAGE denied.
        assert client.get(f"/children/{child_a}/today", headers=therapist).status_code == 200
        assert (
            client.put(
                f"/children/{child_a}/plan",
                headers=therapist,
                json={
                    "modules": [{"module": "focus_attention", "weight": 1.0}],
                    "rationale": {"reason": "Practice planning review"},
                },
            ).status_code
            == 200
        )
        assert (
            client.post("/sessions", json={"child_id": child_a}, headers=therapist).status_code
            == 403
        )
        assert (
            client.patch(
                f"/children/{child_a}", json={"name": "Nope"}, headers=therapist
            ).status_code
            == 403
        )
        assert client.get(f"/children/{child_a}/access-log", headers=therapist).status_code == 403

        # Admin: VIEW + CLINICAL allowed across children; PLAY + MANAGE denied.
        assert client.get(f"/children/{child_a}/today", headers=admin).status_code == 200
        assert (
            client.put(
                f"/children/{child_a}/plan",
                headers=admin,
                json={
                    "modules": [{"module": "confidence_builder", "weight": 1.0}],
                    "rationale": {"reason": "Practice planning review"},
                },
            ).status_code
            == 200
        )
        assert (
            client.post("/sessions", json={"child_id": child_a}, headers=admin).status_code == 403
        )
        assert (
            client.patch(f"/children/{child_a}", json={"name": "Nope"}, headers=admin).status_code
            == 403
        )
        assert client.get(f"/children/{child_a}/care-team", headers=admin).status_code == 403


def test_request_ids_and_pii_free_failed_sync_diagnostics(
    caplog: pytest.LogCaptureFixture,
) -> None:
    with world(client) as w:
        child_a_uuid = w.children["child_a"]
        child_a = str(child_a_uuid)
        child_b = str(w.children["child_b"])
        owner = w.h("parent_a")

        with SessionLocal() as db:
            child_row = db.get(Child, child_a_uuid)
            assert child_row is not None
            guardian_row = db.get(Guardian, child_row.guardian_id)
            assert guardian_row is not None
            pii_tokens = {
                child_row.name,
                child_row.date_of_birth.isoformat(),
                guardian_row.name,
                guardian_row.phone,
            }

        # Safe client X-Request-ID is echoed and exposed to CORS callers; invalid
        # characters get replaced with a fresh UUID.
        custom_id = "sync-trace-2026-12-08"
        health = client.get(
            "/health",
            headers={"Origin": "http://localhost:8896", "X-Request-ID": custom_id},
        )
        assert health.status_code == 200
        assert health.headers["X-Request-ID"] == custom_id
        assert "x-request-id" in health.headers.get("access-control-expose-headers", "").lower()

        sanitized = client.get("/health", headers={"X-Request-ID": "bad\nheader with spaces"})
        assert sanitized.status_code == 200
        assert uuid.UUID(sanitized.headers["X-Request-ID"])

        # CORS preflight allows X-Request-ID.
        preflight = client.options(
            "/events/batch",
            headers={
                "Origin": "http://localhost:8896",
                "Access-Control-Request-Method": "POST",
                "Access-Control-Request-Headers": "authorization,content-type,x-request-id",
            },
        )
        assert preflight.status_code == 200
        assert "x-request-id" in preflight.headers["access-control-allow-headers"].lower()

        # Trigger a failed/mixed sync and verify safar.sync logs trace it with zero PII.
        sess_id = client.post("/sessions", json={"child_id": child_a}, headers=owner).json()["id"]
        run_id = client.post(
            "/activity-runs",
            json={
                "session_id": sess_id,
                "activity": "which_word",
                "activity_version": "1.0.0",
                "day_index": 1,
            },
            headers=owner,
        ).json()["id"]

        trace_id = "failed-sync-case-001"
        with caplog.at_level(logging.INFO, logger="safar.sync"):
            resp = client.post(
                "/events/batch",
                headers={**owner, "X-Request-ID": trace_id},
                json={
                    "events": [
                        _sample_event(child_id=child_a, session_id=sess_id, run_id=run_id),
                        _sample_event(
                            child_id=child_a, session_id=sess_id, run_id=str(uuid.uuid4())
                        ),
                        _sample_event(child_id=child_b, session_id=sess_id, run_id=run_id),
                        _sample_event(
                            child_id=child_a,
                            session_id=sess_id,
                            run_id=run_id,
                            activity="bogus_activity",
                        ),
                    ]
                },
            )
        assert resp.status_code == 200
        assert resp.headers["X-Request-ID"] == trace_id
        assert resp.json()["accepted"] == 1
        assert resp.json()["rejected"] == 3

        sync_messages = [r.getMessage() for r in caplog.records if r.name == "safar.sync"]
        assert sync_messages
        log_text = "\n".join(sync_messages)
        assert f"request_id={trace_id}" in log_text
        assert "accepted=1" in log_text
        assert "rejected=3" in log_text
        assert "invalid_run_context" in log_text
        assert "no_access" in log_text
        assert "unregistered_activity" in log_text
        for secret in pii_tokens:
            assert secret not in log_text, f"PII leaked into sync log: {secret!r}"
