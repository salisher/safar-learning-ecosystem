"""TE01 & TE02 tests: teacher assignment calendar/follow-ups and class practice coverage."""

from datetime import UTC, datetime, timedelta
from uuid import UUID, uuid5

import pytest
from fastapi.testclient import TestClient

from app.main import app
from tests.fixtures.auth import World, world

pytestmark = pytest.mark.auth
client = TestClient(app)


def _grant_teacher(w: World, guardian_key: str, child_key: str) -> str:
    child_id = str(w.children[child_key])
    res = client.post(
        f"/children/{child_id}/care-team",
        headers=w.h(guardian_key),
        json={"phone": w.phones["teacher"], "role": "teacher"},
    )
    assert res.status_code == 201
    return str(res.json()["id"])


def _complete_copy_pattern_assignment(
    w: World,
    *,
    guardian_key: str,
    child_id: str,
    assignment_id: str,
) -> str:
    parent = w.h(guardian_key)
    session_id = client.post("/sessions", headers=parent, json={"child_id": child_id}).json()["id"]
    run_res = client.post(
        "/activity-runs",
        headers=parent,
        json={
            "session_id": session_id,
            "activity": "copy_the_pattern",
            "activity_version": "1.0.0",
            "assignment_id": assignment_id,
        },
    )
    assert run_res.status_code == 201
    run_id = str(run_res.json()["id"])
    events = [
        {
            "event_id": str(uuid5(UUID(run_id), f"copy_the_pattern:response:{idx}")),
            "child_id": child_id,
            "session_id": session_id,
            "activity_run_id": run_id,
            "activity": "copy_the_pattern",
            "activity_version": "1.0.0",
            "event_type": "response",
            "ts_client": datetime.now(UTC).isoformat(),
            "payload": {"sequence_length": 2 + (idx // 2), "correct_order": True},
        }
        for idx in range(10)
    ]
    synced = client.post("/events/batch", headers=parent, json={"events": events})
    assert synced.status_code == 200
    assert synced.json()["accepted"] == 10
    done = client.patch(f"/activity-runs/{run_id}", headers=parent, json={"status": "completed"})
    assert done.status_code == 200
    return run_id


def test_te01_reschedule_cancel_history_and_revocation_guard() -> None:
    with world(client) as w:
        child_a = str(w.children["child_a"])
        teacher = w.h("teacher")
        parent_a = w.h("parent_a")
        grant_a = _grant_teacher(w, "parent_a", "child_a")

        today = datetime.now(UTC).date()
        past_due = (today - timedelta(days=2)).isoformat()
        upcoming = (today + timedelta(days=3)).isoformat()
        rescheduled_date = (today + timedelta(days=10)).isoformat()

        a_past = client.post(
            f"/children/{child_a}/assignments",
            headers=teacher,
            json={"activity": "copy_the_pattern", "due_date": past_due},
        ).json()
        a_upcoming = client.post(
            f"/children/{child_a}/assignments",
            headers=teacher,
            json={"activity": "which_word", "due_date": upcoming},
        ).json()
        a_done = client.post(
            f"/children/{child_a}/assignments",
            headers=teacher,
            json={"activity": "copy_the_pattern", "due_date": upcoming},
        ).json()

        # Complete one assignment to confirm completed runs stay immutable & intact.
        _complete_copy_pattern_assignment(
            w, guardian_key="parent_a", child_id=child_a, assignment_id=a_done["id"]
        )

        dates = client.get(
            f"/teacher/assignments?date_from={past_due}&date_to={past_due}", headers=teacher
        )
        assert [item["id"] for item in dates.json()] == [a_past["id"]]
        assert (
            client.get(
                f"/teacher/assignments?date_from={upcoming}&date_to={past_due}", headers=teacher
            ).status_code
            == 422
        )
        # Upcoming & past_due buckets filter accurately.
        past_list = client.get("/teacher/assignments?bucket=past_due", headers=teacher)
        assert past_list.status_code == 200
        assert [row["id"] for row in past_list.json()] == [a_past["id"]]
        assert past_list.json()[0]["is_past_due"] is True
        assert past_list.json()[0]["can_modify"] is True

        up_list = client.get("/teacher/assignments?bucket=upcoming", headers=teacher)
        assert up_list.status_code == 200
        assert [row["id"] for row in up_list.json()] == [a_upcoming["id"]]

        # Completed assignment cannot be rescheduled or cancelled (409).
        assert (
            client.patch(
                f"/teacher/assignments/{a_done['id']}",
                headers=teacher,
                json={"due_date": rescheduled_date},
            ).status_code
            == 409
        )
        assert (
            client.post(f"/teacher/assignments/{a_done['id']}/cancel", headers=teacher).status_code
            == 409
        )

        # Reschedule the past-due pending assignment and verify on child's Today screen.
        resched = client.patch(
            f"/teacher/assignments/{a_past['id']}",
            headers=teacher,
            json={"due_date": rescheduled_date, "reason": "Moved after school holiday"},
        )
        assert resched.status_code == 200
        resched_body = resched.json()
        assert resched_body["due_date"] == rescheduled_date
        assert resched_body["is_past_due"] is False
        assert len(resched_body["history"]) == 1
        assert resched_body["history"][0]["action"] == "rescheduled"
        assert resched_body["history"][0]["previous_due_date"] == past_due
        assert resched_body["history"][0]["new_due_date"] == rescheduled_date
        assert resched_body["history"][0]["reason"] == "Moved after school holiday"

        today_a = client.get(f"/children/{child_a}/today", headers=parent_a).json()
        matching_today = [a for a in today_a["assignments"] if a["id"] == a_past["id"]]
        assert len(matching_today) == 1
        assert matching_today[0]["due_date"] == rescheduled_date

        # Cancel the other pending assignment and confirm it leaves active lists & Today.
        cancelled = client.post(
            f"/teacher/assignments/{a_upcoming['id']}/cancel",
            headers=teacher,
            json={"reason": "Switched to in-class activity"},
        )
        assert cancelled.status_code == 200
        assert cancelled.json()["status"] == "cancelled"
        assert cancelled.json()["can_modify"] is False
        assert cancelled.json()["history"][0]["action"] == "cancelled"

        # Active list (`all`), guardian Today, and guardian learning history exclude cancelled item.
        active_ids = {
            row["id"] for row in client.get("/teacher/assignments", headers=teacher).json()
        }
        assert a_upcoming["id"] not in active_ids
        assert a_past["id"] in active_ids
        assert a_done["id"] in active_ids

        today_after = client.get(f"/children/{child_a}/today", headers=parent_a).json()
        assert all(a["id"] != a_upcoming["id"] for a in today_after["assignments"])

        history_after = client.get(f"/children/{child_a}/learning-history", headers=parent_a).json()
        assert all(
            item["id"] != f"assignment:{a_upcoming['id']}" for item in history_after["items"]
        )

        # Cancelled assignment appears in `cancelled` bucket with history intact.
        cancelled_bucket = client.get("/teacher/assignments?bucket=cancelled", headers=teacher)
        assert [row["id"] for row in cancelled_bucket.json()] == [a_upcoming["id"]]
        assert cancelled_bucket.json()[0]["history"][0]["reason"] == "Switched to in-class activity"

        # Starting a run against a cancelled assignment is refused (403).
        session_id = client.post("/sessions", headers=parent_a, json={"child_id": child_a}).json()[
            "id"
        ]
        start_cancelled = client.post(
            "/activity-runs",
            headers=parent_a,
            json={
                "session_id": session_id,
                "activity": "which_word",
                "activity_version": "1.0.0",
                "assignment_id": a_upcoming["id"],
            },
        )
        assert start_cancelled.status_code == 403

        # Week 1 progress stays untouched.
        w1 = client.get(f"/children/{child_a}/week1-progress", headers=parent_a).json()
        assert w1["completed_day_indices"] == []

        # Non-teacher roles are denied (403); unauthenticated is 401.
        for role_key in ("parent_a", "therapist", "admin"):
            assert client.get("/teacher/assignments", headers=w.h(role_key)).status_code == 403
            assert (
                client.patch(
                    f"/teacher/assignments/{a_past['id']}",
                    headers=w.h(role_key),
                    json={"due_date": upcoming},
                ).status_code
                == 403
            )
            assert (
                client.post(
                    f"/teacher/assignments/{a_past['id']}/cancel", headers=w.h(role_key)
                ).status_code
                == 403
            )
        assert client.get("/teacher/assignments").status_code == 401

        # Turning off teacher_share consent blocks changes and hides child from calendar.
        consent_off = client.post(
            f"/children/{child_a}/consent",
            headers=parent_a,
            json={
                "version": "1.0",
                "audio": False,
                "video": False,
                "teacher_share": False,
            },
        )
        assert consent_off.status_code == 200
        assert (
            client.patch(
                f"/teacher/assignments/{a_past['id']}",
                headers=teacher,
                json={"due_date": upcoming},
            ).status_code
            == 403
        )
        assert client.get("/teacher/assignments", headers=teacher).json() == []

        # Re-enable consent, then revoke the grant: revocation permanently blocks changes.
        assert (
            client.post(
                f"/children/{child_a}/consent",
                headers=parent_a,
                json={
                    "version": "1.0",
                    "audio": False,
                    "video": False,
                    "teacher_share": True,
                },
            ).status_code
            == 200
        )
        assert (
            client.delete(f"/children/{child_a}/care-team/{grant_a}", headers=parent_a).status_code
            == 200
        )
        assert (
            client.patch(
                f"/teacher/assignments/{a_past['id']}",
                headers=teacher,
                json={"due_date": upcoming},
            ).status_code
            == 403
        )
        assert (
            client.post(f"/teacher/assignments/{a_past['id']}/cancel", headers=teacher).status_code
            == 403
        )
        assert client.get("/teacher/assignments", headers=teacher).json() == []


def test_te02_class_practice_coverage_counts_replay_and_revocation() -> None:
    with world(client) as w:
        child_a = str(w.children["child_a"])
        child_b = str(w.children["child_b"])
        teacher = w.h("teacher")

        _grant_teacher(w, "parent_a", "child_a")
        grant_b = _grant_teacher(w, "parent_b", "child_b")

        cls = client.post("/classes", headers=teacher, json={"name": "Grade 3 Morning"}).json()
        class_id = cls["id"]
        assert (
            client.post(
                f"/classes/{class_id}/members", headers=teacher, json={"child_id": child_a}
            ).status_code
            == 201
        )
        assert (
            client.post(
                f"/classes/{class_id}/members", headers=teacher, json={"child_id": child_b}
            ).status_code
            == 201
        )

        today = datetime.now(UTC).date()
        due_soon = (today + timedelta(days=2)).isoformat()
        due_past = (today - timedelta(days=1)).isoformat()

        # Assign 2 Copy the Pattern tasks in the class + 1 Which Word task in the class = 3 total.
        batch_1 = client.post(
            f"/classes/{class_id}/assignments",
            headers=teacher,
            json={
                "activity": "copy_the_pattern",
                "child_ids": [child_a, child_b],
                "due_date": due_soon,
            },
        )
        assert batch_1.status_code == 201
        by_child = {
            row["child_id"]: row["assignment"]["id"] for row in batch_1.json()["assignments"]
        }

        batch_2 = client.post(
            f"/classes/{class_id}/assignments",
            headers=teacher,
            json={"activity": "which_word", "child_ids": [child_a], "due_date": due_past},
        )
        assert batch_2.status_code == 201
        pending_id = batch_2.json()["assignments"][0]["assignment"]["id"]

        # Complete 2 of 3 eligible assignments, and replay completion PATCH on one.
        run_a = _complete_copy_pattern_assignment(
            w, guardian_key="parent_a", child_id=child_a, assignment_id=by_child[child_a]
        )
        _complete_copy_pattern_assignment(
            w, guardian_key="parent_b", child_id=child_b, assignment_id=by_child[child_b]
        )
        replay = client.patch(
            f"/activity-runs/{run_a}", headers=w.h("parent_a"), json={"status": "completed"}
        )
        assert replay.status_code == 200

        # Coverage shows exactly 2 of 3 completed, 1 pending (past due), zero scores/rankings.
        cov_res = client.get(f"/teacher/practice-coverage?class_id={class_id}", headers=teacher)
        assert cov_res.status_code == 200
        cov = cov_res.json()
        assert cov["assigned_total"] == 3
        assert cov["completed_total"] == 2
        assert cov["pending_total"] == 1
        assert cov["past_due_total"] == 1
        assert len(cov["follow_ups"]) == 1
        assert cov["follow_ups"][0]["assignment_id"] == pending_id
        assert cov["follow_ups"][0]["is_past_due"] is True
        # Ensure zero scores or ranking fields exist in the payload.
        assert "score" not in cov_res.text.lower()
        assert "rank" not in cov_res.text.lower()

        # Filter by game (`copy_the_pattern`) shows 2 of 2.
        by_game = client.get(
            f"/teacher/practice-coverage?class_id={class_id}&activity=copy_the_pattern",
            headers=teacher,
        ).json()
        assert by_game["assigned_total"] == 2
        assert by_game["completed_total"] == 2
        assert by_game["pending_total"] == 0

        # Inverted date range returns 422.
        assert (
            client.get(
                f"/teacher/practice-coverage?date_from={due_soon}&date_to={due_past}",
                headers=teacher,
            ).status_code
            == 422
        )

        # Revoking child_b's grant updates eligible totals immediately on refresh (1 of 2).
        assert (
            client.delete(
                f"/children/{child_b}/care-team/{grant_b}", headers=w.h("parent_b")
            ).status_code
            == 200
        )
        refreshed = client.get(
            f"/teacher/practice-coverage?class_id={class_id}", headers=teacher
        ).json()
        assert refreshed["assigned_total"] == 2
        assert refreshed["completed_total"] == 1
        assert refreshed["pending_total"] == 1
        assert all(item["child_id"] != child_b for item in refreshed["follow_ups"])

        # Non-teacher roles are denied (403); unauthenticated is 401.
        for role_key in ("parent_a", "therapist", "admin"):
            assert (
                client.get("/teacher/practice-coverage", headers=w.h(role_key)).status_code == 403
            )
        assert client.get("/teacher/practice-coverage").status_code == 401


def test_concurrent_cancel_rejects_late_completion() -> None:
    from concurrent.futures import ThreadPoolExecutor

    with world(client) as w:
        _grant_teacher(w, "parent_a", "child_a")
        child = str(w.children["child_a"])
        teacher, parent = w.h("teacher"), w.h("parent_a")
        assignment = client.post(
            f"/children/{child}/assignments", headers=teacher, json={"activity": "copy_the_pattern"}
        ).json()["id"]
        session = client.post("/sessions", headers=parent, json={"child_id": child}).json()["id"]
        run = client.post(
            "/activity-runs",
            headers=parent,
            json={
                "session_id": session,
                "activity": "copy_the_pattern",
                "activity_version": "1.0.0",
                "assignment_id": assignment,
            },
        ).json()["id"]

        def cancel(_: int) -> int:
            return client.post(
                f"/teacher/assignments/{assignment}/cancel",
                headers=teacher,
                json={"reason": "Change"},
            ).status_code

        with ThreadPoolExecutor(max_workers=2) as pool:
            assert sorted(pool.map(cancel, range(2))) == [200, 409]
        cancelled = client.get("/teacher/assignments?bucket=cancelled", headers=teacher).json()
        assert len(cancelled) == 1 and len(cancelled[0]["history"]) == 1
        assert (
            client.patch(
                f"/activity-runs/{run}", headers=parent, json={"status": "completed"}
            ).status_code
            == 403
        )
        assert (
            client.get("/teacher/practice-coverage", headers=teacher).json()["assigned_total"] == 0
        )
