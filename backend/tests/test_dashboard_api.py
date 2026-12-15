from datetime import UTC, datetime, timedelta
from uuid import UUID, uuid5

import pytest
from fastapi.testclient import TestClient

from app.db import SessionLocal
from app.main import app
from app.models import Recheck, SkillScore
from app.scoring.service import recompute_scores
from tests.fixtures.auth import World, world

pytestmark = pytest.mark.auth
client = TestClient(app)


def _grant(w: World, child: str, role: str) -> str:
    response = client.post(
        f"/children/{child}/care-team",
        headers=w.h("parent_a"),
        json={"phone": w.phones[role], "role": role},
    )
    assert response.status_code == 201
    return str(response.json()["id"])


def test_assigned_practice_links_completed_trials_without_week1_or_recheck_credit() -> None:
    with world(client) as w:
        child = str(w.children["child_a"])
        other = str(w.children["child_b"])
        _grant(w, child, "teacher")
        route = f"/children/{child}/assignments"
        body = {"activity": "which_word", "due_date": "2027-01-01"}
        assert client.post(route, headers=w.h("parent_a"), json=body).status_code == 403
        assert (
            client.post(
                f"/children/{other}/assignments", headers=w.h("teacher"), json=body
            ).status_code
            == 403
        )
        choices = client.get("/practice-games", headers=w.h("teacher")).json()
        assert {item["activity"] for item in choices} == {
            "stars_not_clouds",
            "watch_the_pond",
            "which_word",
            "copy_the_pattern",
        }
        assert (
            client.post(
                route, headers=w.h("teacher"), json={"activity": "level_choice"}
            ).status_code
            == 422
        )
        response = client.post(route, headers=w.h("teacher"), json=body)
        assert response.status_code == 201
        assignment = response.json()
        assert assignment["status"] == "assigned"
        parent = w.h("parent_a")
        path = f"/children/{child}"
        today = client.get(path + "/today", headers=parent).json()
        assert today["assignments"] == [assignment]
        assert today["day_index"] == 1

        session = client.post("/sessions", headers=parent, json={"child_id": child}).json()["id"]
        payload = {
            "session_id": session,
            "activity": "which_word",
            "activity_version": "1.0.0",
            "assignment_id": assignment["id"],
        }
        assert (
            client.post(
                "/activity-runs", headers=parent, json={**payload, "day_index": 1}
            ).status_code
            == 422
        )
        assert (
            client.post("/activity-runs", headers=w.h("teacher"), json=payload).status_code == 403
        )
        assert (
            client.post(
                "/activity-runs", headers=parent, json={**payload, "activity": "watch_the_pond"}
            ).status_code
            == 422
        )
        other_session = client.post(
            "/sessions", headers=w.h("parent_b"), json={"child_id": other}
        ).json()["id"]
        assert (
            client.post(
                "/activity-runs",
                headers=w.h("parent_b"),
                json={**payload, "session_id": other_session},
            ).status_code
            == 403
        )

        for status in ("skipped", "quit"):
            run = client.post("/activity-runs", headers=parent, json=payload).json()["id"]
            assert (
                client.patch(
                    f"/activity-runs/{run}", headers=parent, json={"status": status}
                ).status_code
                == 200
            )
            assert client.get(route, headers=w.h("teacher")).json()[0]["status"] == "assigned"

        start = client.post("/activity-runs", headers=parent, json=payload)
        assert start.status_code == 201
        run = start.json()["id"]
        assert start.json()["content_version"] == assignment["content_version"]
        finish = {"status": "completed"}
        assert client.patch(f"/activity-runs/{run}", headers=parent, json=finish).status_code == 409
        events = [
            {
                "event_id": str(uuid5(UUID(run), f"which_word:response:{index}")),
                "child_id": child,
                "session_id": session,
                "activity_run_id": run,
                "activity": "which_word",
                "activity_version": "1.0.0",
                "event_type": "response",
                "ts_client": datetime.now(UTC).isoformat(),
                "payload": {"target": "cat", "selected": "cat", "reaction_ms": 450},
            }
            for index in range(20)
        ]
        synced = client.post("/events/batch", headers=parent, json={"events": events})
        assert synced.json()["accepted"] == 20
        resume = client.get(f"/activity-runs/{run}/assigned-response-ids", headers=parent)
        assert set(resume.json()) == {event["event_id"] for event in events}
        completed = client.patch(f"/activity-runs/{run}", headers=parent, json=finish)
        assert completed.status_code == 200
        assert (
            client.patch(f"/activity-runs/{run}", headers=parent, json=finish).json()["ended_at"]
            == completed.json()["ended_at"]
        )
        assert client.get(route, headers=w.h("teacher")).json()[0]["status"] == "completed"
        assert client.get(path + "/today", headers=parent).json()["finished_activities"] == []
        assert (
            client.get(path + "/week1-progress", headers=parent).json()["completed_day_indices"]
            == []
        )
        assert (
            client.get(path + "/recent-activities", headers=parent).json()[0]["activity"]
            == "which_word"
        )
        with SessionLocal() as db:
            assert recompute_scores(db, w.children["child_a"], is_baseline=True) == []


@pytest.mark.parametrize("revoke", [True, False])
def test_off_or_revoked_teacher_sharing_stops_assignment_and_queue_writes(revoke: bool) -> None:
    with world(client) as w:
        child = str(w.children["child_a"])
        path = f"/children/{child}"
        tenant = w.h("parent_a")
        teacher = w.h("teacher")
        grant_id = _grant(w, child, "teacher")
        assert client.get(path + "/care-team", headers=teacher).status_code == 403
        assert client.get(path + "/care-team", headers=tenant).json()[0]["access_active"] is True
        assignment = client.post(
            path + "/assignments", headers=teacher, json={"activity": "which_word"}
        ).json()
        session = client.post("/sessions", headers=tenant, json={"child_id": child}).json()["id"]
        payload = {
            "session_id": session,
            "activity": "which_word",
            "activity_version": "1.0.0",
            "assignment_id": assignment["id"],
        }
        run = client.post("/activity-runs", headers=tenant, json=payload).json()["id"]
        if revoke:
            assert client.delete(path + f"/care-team/{grant_id}", headers=tenant).status_code == 200
        else:
            assert (
                client.post(
                    path + "/consent",
                    headers=tenant,
                    json={
                        "version": "1.0",
                        "audio": False,
                        "video": False,
                        "teacher_share": False,
                    },
                ).status_code
                == 200
            )
        assert client.get("/me/children", headers=teacher).json() == []
        assert client.get(path + "/care-team", headers=tenant).json()[0]["access_active"] is False
        assert client.get(path + "/assignments", headers=teacher).status_code == 403
        assert (
            client.post(
                path + "/assignments", headers=teacher, json={"activity": "which_word"}
            ).status_code
            == 403
        )
        assert client.get(path + "/today", headers=tenant).json()["assignments"] == []
        assert client.post("/activity-runs", headers=tenant, json=payload).status_code == 403
        assert (
            client.patch(
                f"/activity-runs/{run}", headers=tenant, json={"status": "quit"}
            ).status_code
            == 403
        )
        assert (
            client.get(
                f"/activity-runs/{run}/assigned-response-ids",
                headers=tenant,
            ).status_code
            == 403
        )
        event = {
            "event_id": str(uuid5(UUID(run), "which_word:response:0")),
            "child_id": child,
            "session_id": session,
            "activity_run_id": run,
            "activity": "which_word",
            "activity_version": "1.0.0",
            "event_type": "response",
            "ts_client": datetime.now(UTC).isoformat(),
            "payload": {},
        }
        result = client.post("/events/batch", headers=tenant, json={"events": [event]}).json()
        assert result["accepted"] == 0
        assert result["rejected_events"][0]["reason"] == "no_access"


def test_therapist_review_reason_history_and_role_boundaries() -> None:
    with world(client) as w:
        child = w.children["child_a"]
        other = w.children["child_b"]
        path = f"/children/{child}"
        grant = _grant(w, str(child), "therapist")
        staff = w.h("therapist")
        review = path + "/practice-review"
        override = path + "/plan"
        body = {"modules": [{"module": "focus_attention", "weight": 1.0}]}
        assert client.get(review, headers=w.h("parent_a")).status_code == 403
        assert client.get(f"/children/{other}/practice-review", headers=staff).status_code == 403
        assert client.get(review, headers=staff).json()["latest_recheck_at"] is None
        assert client.put(override, headers=staff, json=body).status_code == 422
        body["rationale"] = {"reason": "Practice pausing and taking turns"}
        assert client.put(f"/children/{other}/plan", headers=staff, json=body).status_code == 403
        assert client.put(override, headers=w.h("parent_a"), json=body).status_code == 403
        assert client.put(override, headers=staff, json=body).status_code == 200
        assert client.put(override, headers=staff, json=body).status_code == 200
        now = datetime.now(UTC)
        with SessionLocal() as db:
            recheck = Recheck(
                child_id=child, sequence=1, due_at=now - timedelta(days=1), completed_at=now
            )
            db.add(recheck)
            db.flush()
            db.add_all(
                [
                    SkillScore(
                        child_id=child,
                        dimension="sustained_attention",
                        score=20,
                        confidence=0.65,
                        is_baseline=True,
                        evidence={"internal": "hidden"},
                    ),
                    SkillScore(
                        child_id=child,
                        dimension="sustained_attention",
                        score=70,
                        confidence=0.65,
                        is_baseline=False,
                        recheck_id=recheck.id,
                    ),
                ]
            )
            db.commit()
        summary = client.get(review, headers=staff).json()
        assert summary["baseline"] == [{"dimension": "sustained_attention", "score": 20.0}]
        assert summary["latest_recheck"] == [{"dimension": "sustained_attention", "score": 70.0}]
        assert [item["status"] for item in summary["plan_history"]] == ["active", "superseded"]
        assert summary["plan_history"][0]["reason"] == "Practice pausing and taking turns"
        assert (
            client.delete(path + f"/care-team/{grant}", headers=w.h("parent_a")).status_code == 200
        )
        assert client.get(review, headers=staff).status_code == 403
        assert client.put(override, headers=staff, json=body).status_code == 403


def test_restore_care_team_grant_regrants_while_preserving_audit_history() -> None:
    with world(client) as w:
        child = str(w.children["child_a"])
        guardian = w.h("parent_a")
        teacher = w.h("teacher")

        grant_id = _grant(w, child, "teacher")
        assert (
            client.delete(f"/children/{child}/care-team/{grant_id}", headers=guardian).status_code
            == 200
        )
        assert client.get(f"/children/{child}/assignments", headers=teacher).status_code == 403

        # Non-guardian cannot restore a grant.
        assert (
            client.post(
                f"/children/{child}/care-team/{grant_id}/restore", headers=teacher
            ).status_code
            == 403
        )
        assert (
            client.post(
                f"/children/{child}/care-team/{grant_id}/restore", headers=w.h("parent_b")
            ).status_code
            == 403
        )

        # Guardian restores access cleanly -> creates a fresh active grant while preserving revoked row.
        restored = client.post(f"/children/{child}/care-team/{grant_id}/restore", headers=guardian)
        assert restored.status_code == 201
        restored_id = restored.json()["id"]
        assert restored_id != grant_id
        assert restored.json()["revoked_at"] is None
        assert client.get(f"/children/{child}/assignments", headers=teacher).status_code == 200

        # Idempotent if clicked again while active.
        again = client.post(f"/children/{child}/care-team/{grant_id}/restore", headers=guardian)
        assert again.status_code == 201
        assert again.json()["id"] == restored_id

        # Turning teacher_share off blocks restoring a revoked teacher grant with 409.
        assert (
            client.delete(
                f"/children/{child}/care-team/{restored_id}", headers=guardian
            ).status_code
            == 200
        )
        consent_off = client.post(
            f"/children/{child}/consent",
            headers=guardian,
            json={"version": "1.0", "audio": True, "video": False, "teacher_share": False},
        )
        assert consent_off.status_code == 200
        blocked = client.post(
            f"/children/{child}/care-team/{restored_id}/restore", headers=guardian
        )
        assert blocked.status_code == 409
