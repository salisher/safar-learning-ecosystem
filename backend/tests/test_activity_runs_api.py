import uuid
from datetime import UTC, datetime

import pytest
from fastapi.testclient import TestClient

from app.db import SessionLocal
from app.main import app
from app.models import ChildSession, Plan, SignalEvent, SkillScore, Week1Progress
from app.models.sessions import WEEK1_DAYS
from app.week1.gate import completed_days, current_day_index
from app.week1.schedule import activities_for_day

client = TestClient(app)


def _create_session(child_id: uuid.UUID) -> uuid.UUID:
    db = SessionLocal()
    try:
        session = ChildSession(child_id=child_id)
        db.add(session)
        db.commit()
        db.refresh(session)
        return session.id
    finally:
        db.close()


def _delete_session(session_id: uuid.UUID) -> None:
    # Cascades to any activity_runs created against it.
    db = SessionLocal()
    try:
        session = db.get(ChildSession, session_id)
        if session is not None:
            db.delete(session)
            db.commit()
    finally:
        db.close()


def test_create_activity_run_requires_existing_session() -> None:
    response = client.post(
        "/activity-runs",
        json={
            "session_id": str(uuid.uuid4()),
            "activity": "stars_not_clouds",
            "activity_version": "1.0.0",
        },
    )
    assert response.status_code == 404


def test_create_activity_run_starts_open(child_id: uuid.UUID) -> None:
    session_id = _create_session(child_id)
    try:
        response = client.post(
            "/activity-runs",
            json={
                "session_id": str(session_id),
                "activity": "stars_not_clouds",
                "activity_version": "1.0.0",
                "day_index": 1,
            },
        )
        assert response.status_code == 201
        body = response.json()
        assert body["status"] == "started"
        assert body["ended_at"] is None
        assert body["day_index"] == 1
    finally:
        _delete_session(session_id)


def test_create_activity_run_rejects_unregistered_activity(child_id: uuid.UUID) -> None:
    session_id = _create_session(child_id)
    try:
        response = client.post(
            "/activity-runs",
            json={
                "session_id": str(session_id),
                "activity": "not_a_real_activity",
                "activity_version": "1.0.0",
            },
        )
        assert response.status_code == 422
    finally:
        _delete_session(session_id)


@pytest.mark.parametrize("day_index", [0, 8])
def test_create_activity_run_rejects_out_of_range_day_index(
    day_index: int, child_id: uuid.UUID
) -> None:
    session_id = _create_session(child_id)
    try:
        response = client.post(
            "/activity-runs",
            json={
                "session_id": str(session_id),
                "activity": "stars_not_clouds",
                "activity_version": "1.0.0",
                "day_index": day_index,
            },
        )
        assert response.status_code == 422
    finally:
        _delete_session(session_id)


@pytest.mark.parametrize("status", ["completed", "skipped", "quit"])
def test_update_activity_run_accepts_non_fail_statuses(status: str, child_id: uuid.UUID) -> None:
    session_id = _create_session(child_id)
    try:
        created = client.post(
            "/activity-runs",
            json={
                "session_id": str(session_id),
                "activity": "stars_not_clouds",
                "activity_version": "1.0.0",
            },
        )
        run_id = created.json()["id"]

        response = client.patch(f"/activity-runs/{run_id}", json={"status": status})
        assert response.status_code == 200
        assert response.json()["status"] == status
        assert response.json()["ended_at"] is not None
    finally:
        _delete_session(session_id)


def test_update_activity_run_rejects_fail_status(child_id: uuid.UUID) -> None:
    session_id = _create_session(child_id)
    try:
        created = client.post(
            "/activity-runs",
            json={
                "session_id": str(session_id),
                "activity": "stars_not_clouds",
                "activity_version": "1.0.0",
            },
        )
        run_id = created.json()["id"]

        response = client.patch(f"/activity-runs/{run_id}", json={"status": "failed"})
        assert response.status_code == 422
    finally:
        _delete_session(session_id)


def test_update_activity_run_same_status_is_idempotent(child_id: uuid.UUID) -> None:
    session_id = _create_session(child_id)
    try:
        created = client.post(
            "/activity-runs",
            json={
                "session_id": str(session_id),
                "activity": "stars_not_clouds",
                "activity_version": "1.0.0",
            },
        )
        run_id = created.json()["id"]

        first = client.patch(f"/activity-runs/{run_id}", json={"status": "completed"})
        second = client.patch(f"/activity-runs/{run_id}", json={"status": "completed"})
        assert second.status_code == 200
        assert second.json()["ended_at"] == first.json()["ended_at"]
    finally:
        _delete_session(session_id)


def test_update_activity_run_conflicting_transition_returns_409(child_id: uuid.UUID) -> None:
    session_id = _create_session(child_id)
    try:
        created = client.post(
            "/activity-runs",
            json={
                "session_id": str(session_id),
                "activity": "stars_not_clouds",
                "activity_version": "1.0.0",
            },
        )
        run_id = created.json()["id"]

        client.patch(f"/activity-runs/{run_id}", json={"status": "completed"})
        response = client.patch(f"/activity-runs/{run_id}", json={"status": "skipped"})
        assert response.status_code == 409
    finally:
        _delete_session(session_id)


def test_update_activity_run_not_found_returns_404() -> None:
    response = client.patch(f"/activity-runs/{uuid.uuid4()}", json={"status": "completed"})
    assert response.status_code == 404


def test_completing_days_activities_advances_the_week1_gate(child_id: uuid.UUID) -> None:
    # End-to-end wiring check: PATCH /activity-runs/{id} is what actually feeds the
    # week1_progress table (app/week1/gate.py), not just a status field in isolation.
    session_id = _create_session(child_id)
    try:
        assert current_day_index_for(child_id) == 1

        activities = activities_for_day(1)
        for i, activity in enumerate(activities):
            created = client.post(
                "/activity-runs",
                json={
                    "session_id": str(session_id),
                    "activity": activity,
                    "activity_version": "1.0.0",
                    "day_index": 1,
                },
            )
            run_id = created.json()["id"]
            # Rule #5: a skip still finishes the day, same as a completion.
            status = "skipped" if i == 0 else "completed"
            response = client.patch(f"/activity-runs/{run_id}", json={"status": status})
            assert response.status_code == 200

        assert current_day_index_for(child_id) == 2
    finally:
        _delete_session(session_id)


def current_day_index_for(child_id: uuid.UUID) -> int | None:
    db = SessionLocal()
    try:
        return current_day_index(db, child_id)
    finally:
        db.close()


def test_finishing_day_seven_triggers_scoring_and_a_generated_plan(child_id: uuid.UUID) -> None:
    _assert_week1_completion(child_id, tuple(range(1, WEEK1_DAYS + 1)))


def test_finishing_day_six_after_day_seven_triggers_scoring_and_a_plan(
    child_id: uuid.UUID,
) -> None:
    _assert_week1_completion(child_id, (1, 2, 3, 4, 5, 7, 6))


def _start_week1_run(session_id: uuid.UUID, day: int, activity: str) -> str:
    created = client.post(
        "/activity-runs",
        json={
            "session_id": str(session_id),
            "activity": activity,
            "activity_version": "1.0.0",
            "day_index": day,
        },
    )
    assert created.status_code == 201
    return created.json()["id"]


def _stars_trial_batch(
    child_id: uuid.UUID, session_id: uuid.UUID, run_id: str, *, target: str = "star"
) -> dict:
    return {
        "events": [
            {
                "event_id": str(uuid.uuid4()),
                "child_id": str(child_id),
                "session_id": str(session_id),
                "activity_run_id": run_id,
                "activity": "stars_not_clouds",
                "activity_version": "1.0.0",
                "event_type": "tap",
                "ts_client": datetime.now(UTC).isoformat(),
                "payload": {"target": target, "correct": target == "star", "reaction_ms": 400},
            }
            for _ in range(5)
        ]
    }


def _assert_week1_completion(child_id: uuid.UUID, day_order: tuple[int, ...]) -> None:
    session_id = _create_session(child_id)
    completion = {"status": "completed"}
    final_day = day_order[-1]
    try:
        for day in day_order:
            if day == final_day:
                with SessionLocal() as db:
                    assert completed_days(db, child_id) == set(day_order[:-1])
                    assert db.query(SkillScore).filter_by(child_id=child_id).count() == 0

                today = client.get(f"/children/{child_id}/today")
                assert today.status_code == 200
                assert today.json()["phase"] == "week1"
                assert today.json()["day_index"] == final_day
                assert today.json()["plan_id"] is None
                assert client.get(f"/children/{child_id}/plan").status_code == 404

            for activity in activities_for_day(day):
                run_id = _start_week1_run(session_id, day, activity)

                if activity == "stars_not_clouds":
                    # An activity run alone has no trial events to score.
                    batch = client.post(
                        "/events/batch",
                        json=_stars_trial_batch(child_id, session_id, run_id),
                    )
                    assert batch.status_code == 200
                    assert batch.json()["accepted"] == 5

                patch_path = f"/activity-runs/{run_id}"
                response = client.patch(patch_path, json=completion)
                assert response.status_code == 200

        ended_at = response.json()["ended_at"]
        assert ended_at is not None
        assert current_day_index_for(child_id) is None  # week 1 fully complete

        today = client.get(f"/children/{child_id}/today")
        assert today.status_code == 200
        assert today.json()["phase"] == "plan"

        with SessionLocal() as db:
            completed_at = db.get(Week1Progress, (child_id, final_day)).completed_at
            [plan] = db.query(Plan).filter_by(child_id=child_id).all()
            assert plan.version == 1
            assert plan.created_by == "engine"
            plan_id = plan.id
            scores = db.query(SkillScore).filter_by(child_id=child_id).all()
            assert scores
            assert all(score.is_baseline for score in scores)
            score_ids = {score.id for score in scores}

        plan_response = client.get(f"/children/{child_id}/plan")
        assert plan_response.status_code == 200
        assert plan_response.json()["id"] == str(plan_id)

        assert today.json()["plan_id"] == str(plan_id)

        replay = client.patch(patch_path, json=completion)
        assert replay.status_code == 200
        assert replay.json()["ended_at"] == ended_at

        with SessionLocal() as db:
            progress = db.get(Week1Progress, (child_id, final_day))
            assert progress.completed_at == completed_at
            plans = db.query(Plan).filter_by(child_id=child_id).all()
            assert [plan.id for plan in plans] == [plan_id]
            scores = db.query(SkillScore).filter_by(child_id=child_id).all()
            assert {score.id for score in scores} == score_ids
    finally:
        _delete_session(session_id)


def test_late_week1_trial_events_are_stored_without_recomputing_baseline_or_plan(
    child_id: uuid.UUID,
) -> None:
    def baseline_and_plan() -> tuple[dict[uuid.UUID, tuple[float, float]], tuple[uuid.UUID, int]]:
        with SessionLocal() as db:
            baseline = {
                score.id: (score.score, score.confidence)
                for score in db.query(SkillScore).filter_by(child_id=child_id, is_baseline=True)
            }
            plan = db.query(Plan).filter_by(child_id=child_id, status="active").one()
            return baseline, (plan.id, plan.version)

    session_id = _create_session(child_id)
    try:
        late_batch = None
        for day in range(1, WEEK1_DAYS + 1):
            for activity in activities_for_day(day):
                run_id = _start_week1_run(session_id, day, activity)
                if activity == "stars_not_clouds":
                    if day == 1:
                        # Supply on-time evidence so finishing Week 1 saves a baseline.
                        response = client.post(
                            "/events/batch", json=_stars_trial_batch(child_id, session_id, run_id)
                        )
                        assert response.status_code == 200
                        assert response.json()["accepted"] == 5
                    else:
                        # Cloud taps are scoreable and would lower the score on a recompute.
                        late_run_id = uuid.UUID(run_id)
                        late_batch = _stars_trial_batch(
                            child_id, session_id, run_id, target="cloud"
                        )

                response = client.patch(f"/activity-runs/{run_id}", json={"status": "completed"})
                assert response.status_code == 200

        assert late_batch is not None
        assert current_day_index_for(child_id) is None
        baseline, plan = baseline_and_plan()
        [(score, _confidence)] = baseline.values()
        assert score == 100.0
        assert plan[1] == 1

        event_ids = sorted(event["event_id"] for event in late_batch["events"])
        with SessionLocal() as db:
            assert db.query(SignalEvent).filter_by(activity_run_id=late_run_id).count() == 0

        for accepted, duplicates in ((len(event_ids), 0), (0, len(event_ids))):
            response = client.post("/events/batch", json=late_batch)
            assert response.status_code == 200
            assert response.json() == {
                "accepted": accepted,
                "duplicates": duplicates,
                "rejected": 0,
                "rejected_events": [],
            }
            with SessionLocal() as db:
                stored_ids = sorted(
                    str(event.event_id)
                    for event in db.query(SignalEvent).filter_by(activity_run_id=late_run_id)
                )
            assert stored_ids == event_ids
            assert baseline_and_plan() == (baseline, plan)
    finally:
        _delete_session(session_id)
