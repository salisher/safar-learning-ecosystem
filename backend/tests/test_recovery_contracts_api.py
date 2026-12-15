"""B1 integration tests for session/run retries, replayed batches, rejected events, and late arrivals."""

import uuid
from datetime import UTC, datetime

import pytest
from fastapi.testclient import TestClient
from sqlalchemy import select

from app.db import SessionLocal
from app.main import app
from app.models import ActivityRun, ChildSession, Plan, SignalEvent, SkillScore
from app.week1.schedule import SCHEDULE
from tests.fixtures.auth import world

pytestmark = pytest.mark.auth
client = TestClient(app)


def _event(
    *,
    event_id: uuid.UUID,
    child_id: uuid.UUID,
    session_id: str,
    run_id: str,
    activity: str = "which_word",
    activity_version: str = "1.0.0",
    event_type: str = "response",
    payload: dict | None = None,
) -> dict:
    return {
        "event_id": str(event_id),
        "child_id": str(child_id),
        "session_id": session_id,
        "activity_run_id": run_id,
        "activity": activity,
        "activity_version": activity_version,
        "event_type": event_type,
        "ts_client": datetime.now(UTC).isoformat(),
        "payload": payload or {"target": "cat", "selected": "cat", "reaction_ms": 500},
    }


def test_session_run_start_and_finish_retries_and_conflicts() -> None:
    with world(client) as w:
        child_id = str(w.children["child_a"])
        auth = w.h("parent_a")
        session_key = f"sess-{uuid.uuid4()}"
        run_key = f"run-{uuid.uuid4()}"

        # Session start: retry returns original ID; conflicting payload returns 409.
        sess_body = {"child_id": child_id, "mood_before": 1}
        s1 = client.post(
            "/sessions", json=sess_body, headers={**auth, "Idempotency-Key": session_key}
        )
        assert s1.status_code == 201
        session_id = s1.json()["id"]

        s2 = client.post(
            "/sessions", json=sess_body, headers={**auth, "Idempotency-Key": session_key}
        )
        assert s2.status_code == 201
        assert s2.json()["id"] == session_id

        s_conflict = client.post(
            "/sessions",
            json={**sess_body, "mood_before": -1},
            headers={**auth, "Idempotency-Key": session_key},
        )
        assert s_conflict.status_code == 409

        # Run start: retry returns original ID; conflicting payload returns 409.
        run_body = {
            "session_id": session_id,
            "activity": "which_word",
            "activity_version": "1.0.0",
            "day_index": 1,
        }
        r1 = client.post(
            "/activity-runs", json=run_body, headers={**auth, "Idempotency-Key": run_key}
        )
        assert r1.status_code == 201
        run_id = r1.json()["id"]

        r2 = client.post(
            "/activity-runs", json=run_body, headers={**auth, "Idempotency-Key": run_key}
        )
        assert r2.status_code == 201
        assert r2.json()["id"] == run_id

        r_conflict = client.post(
            "/activity-runs",
            json={**run_body, "day_index": 2},
            headers={**auth, "Idempotency-Key": run_key},
        )
        assert r_conflict.status_code == 409

        # PATCH run finish: retry with same status preserves ended_at; different status returns 409.
        done1 = client.patch(f"/activity-runs/{run_id}", json={"status": "completed"}, headers=auth)
        assert done1.status_code == 200
        ended_at = done1.json()["ended_at"]
        assert ended_at is not None

        done2 = client.patch(f"/activity-runs/{run_id}", json={"status": "completed"}, headers=auth)
        assert done2.status_code == 200
        assert done2.json()["ended_at"] == ended_at

        done_conflict = client.patch(
            f"/activity-runs/{run_id}", json={"status": "quit"}, headers=auth
        )
        assert done_conflict.status_code == 409

        # PATCH session end: retry preserves original ended_at.
        end1 = client.patch(f"/sessions/{session_id}", json={"mood_after": 1}, headers=auth)
        assert end1.status_code == 200
        session_ended_at = end1.json()["ended_at"]
        assert session_ended_at is not None

        end2 = client.patch(f"/sessions/{session_id}", json={"mood_after": 1}, headers=auth)
        assert end2.status_code == 200
        assert end2.json()["ended_at"] == session_ended_at

        with SessionLocal() as db:
            sessions = db.scalars(
                select(ChildSession).where(ChildSession.child_id == w.children["child_a"])
            ).all()
            runs = db.scalars(
                select(ActivityRun).where(ActivityRun.session_id == uuid.UUID(session_id))
            ).all()
            assert [str(s.id) for s in sessions] == [session_id]
            assert [str(r.id) for r in runs] == [run_id]
            assert runs[0].status == "completed"


def test_mixed_batch_replays_intra_batch_duplicates_and_rejections_zero_duplicate_rows() -> None:
    with world(client) as w:
        child_a = w.children["child_a"]
        child_b = w.children["child_b"]
        auth = w.h("parent_a")

        session_id = client.post("/sessions", json={"child_id": str(child_a)}, headers=auth).json()[
            "id"
        ]
        run_id = client.post(
            "/activity-runs",
            json={
                "session_id": session_id,
                "activity": "which_word",
                "activity_version": "1.0.0",
                "day_index": 1,
            },
            headers=auth,
        ).json()["id"]

        e1_id = uuid.uuid5(uuid.UUID(run_id), "which_word:response:0")
        e2_id = uuid.uuid5(uuid.UUID(run_id), "which_word:response:1")
        e3_id = uuid.uuid5(uuid.UUID(run_id), "which_word:response:2")
        bad_activity_id = uuid.uuid4()
        no_access_id = uuid.uuid4()
        bad_context_id = uuid.uuid4()

        e1 = _event(event_id=e1_id, child_id=child_a, session_id=session_id, run_id=run_id)
        e2 = _event(event_id=e2_id, child_id=child_a, session_id=session_id, run_id=run_id)
        e3 = _event(event_id=e3_id, child_id=child_a, session_id=session_id, run_id=run_id)
        bad_activity = _event(
            event_id=bad_activity_id,
            child_id=child_a,
            session_id=session_id,
            run_id=run_id,
            activity="unknown_game",
        )
        no_access = _event(
            event_id=no_access_id,
            child_id=child_b,
            session_id=session_id,
            run_id=run_id,
        )
        bad_context = _event(
            event_id=bad_context_id,
            child_id=child_a,
            session_id=session_id,
            run_id=str(uuid.uuid4()),
        )

        # Single batch mixes valid events, an intra-batch duplicate of e1, and all 3 reject reasons.
        first = client.post(
            "/events/batch",
            json={"events": [e1, e2, e1, bad_activity, no_access, bad_context]},
            headers=auth,
        )
        assert first.status_code == 200
        assert first.json() == {
            "accepted": 2,
            "duplicates": 1,
            "rejected": 3,
            "rejected_events": [
                {"event_id": str(bad_activity_id), "reason": "unregistered_activity"},
                {"event_id": str(no_access_id), "reason": "no_access"},
                {"event_id": str(bad_context_id), "reason": "invalid_run_context"},
            ],
        }

        # Partial overlap batch: e1 & e2 duplicate, e3 accepted.
        overlap = client.post("/events/batch", json={"events": [e1, e2, e3]}, headers=auth)
        assert overlap.status_code == 200
        assert overlap.json() == {
            "accepted": 1,
            "duplicates": 2,
            "rejected": 0,
            "rejected_events": [],
        }

        # Full replay: zero inserts, all duplicates.
        replay = client.post("/events/batch", json={"events": [e1, e2, e3]}, headers=auth)
        assert replay.status_code == 200
        assert replay.json() == {
            "accepted": 0,
            "duplicates": 3,
            "rejected": 0,
            "rejected_events": [],
        }

        with SessionLocal() as db:
            stored_ids = db.scalars(
                select(SignalEvent.event_id).where(SignalEvent.child_id == child_a)
            ).all()
            assert len(stored_ids) == 3
            assert set(stored_ids) == {e1_id, e2_id, e3_id}


def test_late_arriving_events_after_closed_session_and_week1_completion() -> None:
    with world(client) as w:
        child_id = w.children["child_a"]
        auth = w.h("parent_a")
        day1_session_id = ""
        day1_word_run_id = ""

        # Complete all 7 Week-1 days and close each session.
        for day, activities in SCHEDULE.items():
            session_id = client.post(
                "/sessions", json={"child_id": str(child_id)}, headers=auth
            ).json()["id"]
            for activity in activities:
                version = (
                    "2.0.0"
                    if activity
                    in (
                        "stars_not_clouds",
                        "watch_the_pond",
                        "read_and_answer",
                        "how_does_she_feel",
                    )
                    else "1.0.0"
                )
                run_id = client.post(
                    "/activity-runs",
                    json={
                        "session_id": session_id,
                        "activity": activity,
                        "activity_version": version,
                        "day_index": day,
                    },
                    headers=auth,
                ).json()["id"]
                if day == 1 and activity == "which_word":
                    day1_session_id = session_id
                    day1_word_run_id = run_id
                    initial_event = _event(
                        event_id=uuid.uuid5(uuid.UUID(run_id), "which_word:response:0"),
                        child_id=child_id,
                        session_id=session_id,
                        run_id=run_id,
                    )
                    assert (
                        client.post(
                            "/events/batch", json={"events": [initial_event]}, headers=auth
                        ).json()["accepted"]
                        == 1
                    )
                finish = client.patch(
                    f"/activity-runs/{run_id}", json={"status": "completed"}, headers=auth
                )
                assert finish.status_code == 200
            assert client.patch(f"/sessions/{session_id}", json={}, headers=auth).status_code == 200

        with SessionLocal() as db:
            baseline_before = [
                (s.id, s.dimension, s.score)
                for s in db.scalars(
                    select(SkillScore)
                    .where(SkillScore.child_id == child_id)
                    .order_by(SkillScore.dimension)
                ).all()
            ]
            plans_before = [
                (p.id, p.version, p.status)
                for p in db.scalars(
                    select(Plan).where(Plan.child_id == child_id).order_by(Plan.version)
                ).all()
            ]
        assert plans_before

        # Late events arrive for Day 1's already-closed run & session after Week 1 finished.
        late_events = [
            _event(
                event_id=uuid.uuid5(uuid.UUID(day1_word_run_id), f"which_word:response:{i}"),
                child_id=child_id,
                session_id=day1_session_id,
                run_id=day1_word_run_id,
            )
            for i in (1, 2)
        ]
        late_first = client.post("/events/batch", json={"events": late_events}, headers=auth)
        assert late_first.status_code == 200
        assert late_first.json() == {
            "accepted": 2,
            "duplicates": 0,
            "rejected": 0,
            "rejected_events": [],
        }

        late_replay = client.post("/events/batch", json={"events": late_events}, headers=auth)
        assert late_replay.status_code == 200
        assert late_replay.json() == {
            "accepted": 0,
            "duplicates": 2,
            "rejected": 0,
            "rejected_events": [],
        }

        with SessionLocal() as db:
            stored = db.scalars(
                select(SignalEvent.event_id).where(
                    SignalEvent.activity_run_id == uuid.UUID(day1_word_run_id)
                )
            ).all()
            assert len(stored) == 3
            baseline_after = [
                (s.id, s.dimension, s.score)
                for s in db.scalars(
                    select(SkillScore)
                    .where(SkillScore.child_id == child_id)
                    .order_by(SkillScore.dimension)
                ).all()
            ]
            plans_after = [
                (p.id, p.version, p.status)
                for p in db.scalars(
                    select(Plan).where(Plan.child_id == child_id).order_by(Plan.version)
                ).all()
            ]
            assert baseline_after == baseline_before
            assert plans_after == plans_before
