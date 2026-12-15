"""B3 shared consistency suite: Today, guardian progress, practice plans, and rechecks."""

import uuid
from datetime import UTC, datetime, timedelta

import pytest
from fastapi.testclient import TestClient
from sqlalchemy import select

from app.db import SessionLocal
from app.main import app
from app.models import Plan, SkillScore, Week1Progress
from app.plan_engine.catalog import activities_for_modules
from app.rechecks.service import RECHECK_ACTIVITIES, schedule_if_due
from app.week1.schedule import SCHEDULE
from tests.fixtures.auth import world

pytestmark = pytest.mark.auth
client = TestClient(app)

STARS_ORDER = ["go", "go", "go", "nogo"] * 20


def _activity_version(activity: str) -> str:
    if activity in ("stars_not_clouds", "watch_the_pond", "read_and_answer", "how_does_she_feel"):
        return "2.0.0"
    if activity in ("oops_try_again", "follow_instructions", "story_and_questions"):
        return "1.1.0"
    return "1.0.0"


def _post_stars_events(
    *,
    headers: dict[str, str],
    child_id: str,
    session_id: str,
    run_id: str,
    count: int = 20,
    start_index: int = 0,
    go_hit: bool = True,
    nogo_commission: bool = False,
) -> None:
    now = datetime.now(UTC)
    events = []
    for i in range(start_index, start_index + count):
        is_go = STARS_ORDER[i % len(STARS_ORDER)] == "go"
        responded = go_hit if is_go else nogo_commission
        events.append(
            {
                "event_id": str(uuid.uuid5(uuid.UUID(run_id), f"stars_not_clouds:response:{i}")),
                "child_id": child_id,
                "session_id": session_id,
                "activity_run_id": run_id,
                "activity": "stars_not_clouds",
                "activity_version": "2.0.0",
                "event_type": "response",
                "ts_client": (now + timedelta(seconds=i)).isoformat(),
                "payload": {
                    "trial_type": "go" if is_go else "nogo",
                    "responded": responded,
                    "reaction_ms": 480 if responded else None,
                },
            }
        )
    resp = client.post("/events/batch", json={"events": events}, headers=headers)
    assert resp.status_code == 200
    assert resp.json()["accepted"] == count


def _complete_day(
    *,
    headers: dict[str, str],
    child_id: str,
    day: int,
    skip_activities: set[str] | None = None,
) -> tuple[str, dict[str, str]]:
    skip = skip_activities or set()
    session_id = client.post("/sessions", json={"child_id": child_id}, headers=headers).json()["id"]
    run_ids: dict[str, str] = {}
    for activity in SCHEDULE[day]:
        body: dict[str, object] = {
            "session_id": session_id,
            "activity": activity,
            "activity_version": _activity_version(activity),
            "day_index": day,
        }
        if activity == "stars_not_clouds":
            body["trial_order"] = STARS_ORDER
        run_id = client.post("/activity-runs", json=body, headers=headers).json()["id"]
        run_ids[activity] = run_id
        if activity == "stars_not_clouds" and activity not in skip:
            _post_stars_events(
                headers=headers,
                child_id=child_id,
                session_id=session_id,
                run_id=run_id,
                count=40,
                nogo_commission=True,
            )
        status = "skipped" if activity in skip else "completed"
        done = client.patch(f"/activity-runs/{run_id}", json={"status": status}, headers=headers)
        assert done.status_code == 200
    assert client.patch(f"/sessions/{session_id}", json={}, headers=headers).status_code == 200
    return session_id, run_ids


def test_interrupted_nonconsecutive_late_sync_override_and_recheck_consistency() -> None:
    with world(client) as w:
        child_uuid = w.children["child_a"]
        child_id = str(child_uuid)
        guardian = w.h("parent_a")
        therapist = w.h("therapist")

        # Grant therapist clinical access to child_a so we can verify plan override preservation.
        grant = client.post(
            f"/children/{child_id}/care-team",
            headers=guardian,
            json={"phone": w.phones["therapist"], "role": "therapist"},
        )
        assert grant.status_code == 201

        # 1. Interrupted / incomplete Day 1: sensory_setup done, stars_not_clouds left open.
        sess1 = client.post("/sessions", json={"child_id": child_id}, headers=guardian).json()["id"]
        sensory_run = client.post(
            "/activity-runs",
            headers=guardian,
            json={
                "session_id": sess1,
                "activity": "sensory_setup",
                "activity_version": "1.0.0",
                "day_index": 1,
            },
        ).json()["id"]
        assert (
            client.patch(
                f"/activity-runs/{sensory_run}", json={"status": "completed"}, headers=guardian
            ).status_code
            == 200
        )
        stars_run = client.post(
            "/activity-runs",
            headers=guardian,
            json={
                "session_id": sess1,
                "activity": "stars_not_clouds",
                "activity_version": "2.0.0",
                "day_index": 1,
                "trial_order": STARS_ORDER,
            },
        ).json()["id"]
        _post_stars_events(
            headers=guardian,
            child_id=child_id,
            session_id=sess1,
            run_id=stars_run,
            count=10,
            nogo_commission=True,
        )

        progress = client.get(f"/children/{child_id}/week1-progress", headers=guardian).json()
        today = client.get(f"/children/{child_id}/today", headers=guardian).json()
        assert progress["completed_day_indices"] == []
        assert today["phase"] == "week1"
        assert today["day_index"] == 1
        assert today["finished_activities"] == ["sensory_setup"]
        assert today["resumable_run"]["run_id"] == stars_run
        assert client.get(f"/children/{child_id}/plan", headers=guardian).status_code == 404

        # Finish Day 1 with which_word skipped so Day 2 surfaces it in reoffer.
        assert (
            client.patch(
                f"/activity-runs/{stars_run}", json={"status": "completed"}, headers=guardian
            ).status_code
            == 200
        )
        word_run = client.post(
            "/activity-runs",
            headers=guardian,
            json={
                "session_id": sess1,
                "activity": "which_word",
                "activity_version": "1.0.0",
                "day_index": 1,
            },
        ).json()["id"]
        assert (
            client.patch(
                f"/activity-runs/{word_run}", json={"status": "skipped"}, headers=guardian
            ).status_code
            == 200
        )
        assert client.patch(f"/sessions/{sess1}", json={}, headers=guardian).status_code == 200

        # 2. Nonconsecutive completion: complete Days 3 and 7 (leaving Day 2 unfinished).
        _complete_day(headers=guardian, child_id=child_id, day=3)
        _complete_day(headers=guardian, child_id=child_id, day=7)

        # Backdate Day 7 by 45 days: recheck must NOT open while Week 1 is incomplete!
        with SessionLocal() as db:
            day7_row = db.get(Week1Progress, (child_uuid, 7))
            assert day7_row is not None
            day7_row.completed_at = datetime.now(UTC) - timedelta(days=45)
            db.commit()
            assert schedule_if_due(db, child_uuid, datetime.now(UTC)) is None

        progress = client.get(f"/children/{child_id}/week1-progress", headers=guardian).json()
        today = client.get(f"/children/{child_id}/today", headers=guardian).json()
        assert progress["completed_day_indices"] == [1, 3, 7]
        assert today["phase"] == "week1"
        assert today["day_index"] == 2
        assert today["reoffer"] == ["which_word"]
        assert client.get(f"/children/{child_id}/plan", headers=guardian).status_code == 404

        # 3. Complete remaining Week-1 days (2, 4, 5, 6) -> baseline scores + active plan v1.
        for day in (2, 4, 5, 6):
            _complete_day(headers=guardian, child_id=child_id, day=day)

        progress = client.get(f"/children/{child_id}/week1-progress", headers=guardian).json()
        assert progress["completed_day_indices"] == [1, 2, 3, 4, 5, 6, 7]
        plan_v1 = client.get(f"/children/{child_id}/plan", headers=guardian).json()
        assert plan_v1["version"] == 1
        assert plan_v1["status"] == "active"

        # Therapist overrides plan -> v2 active, v1 superseded.
        override = client.put(
            f"/children/{child_id}/plan",
            headers=therapist,
            json={
                "modules": [
                    {"module": "focus_attention", "weight": 0.6},
                    {"module": "confidence_builder", "weight": 0.4},
                ],
                "rationale": {"note": "Clinical adjustment"},
            },
        )
        assert override.status_code == 200
        plan_v2 = override.json()
        assert plan_v2["version"] == 2
        assert plan_v2["created_by"] == "therapist"

        # Late sync of Week-1 Day 1 stars events arrives after completion + therapist override.
        _post_stars_events(
            headers=guardian,
            child_id=child_id,
            session_id=sess1,
            run_id=stars_run,
            count=5,
            start_index=10,
        )

        # Baseline scores and therapist override v2 must remain untouched.
        today_plan = client.get(f"/children/{child_id}/today", headers=guardian).json()
        assert today_plan["phase"] == "plan"
        assert today_plan["plan_id"] == plan_v2["id"]
        assert today_plan["activities"] == activities_for_modules(
            {"focus_attention": 0.6, "confidence_builder": 0.4}
        )
        with SessionLocal() as db:
            baselines_before = [
                (s.id, s.dimension, s.score, s.is_baseline)
                for s in db.scalars(
                    select(SkillScore)
                    .where(SkillScore.child_id == child_uuid, SkillScore.is_baseline.is_(True))
                    .order_by(SkillScore.dimension)
                ).all()
            ]
            assert baselines_before
            plans_mid = [
                (p.version, p.status, p.created_by)
                for p in db.scalars(
                    select(Plan).where(Plan.child_id == child_uuid).order_by(Plan.version)
                ).all()
            ]
            assert plans_mid == [(1, "superseded", "engine"), (2, "active", "therapist")]

        # 4. Recheck boundary: 41 days after latest Week-1 day -> not due; 43 days -> due!
        anchor_time = datetime.now(UTC) - timedelta(days=43)
        with SessionLocal() as db:
            for day in range(1, 8):
                row = db.get(Week1Progress, (child_uuid, day))
                assert row is not None
                row.completed_at = anchor_time - timedelta(days=7 - day)
            db.commit()
            assert schedule_if_due(db, child_uuid, anchor_time + timedelta(days=41)) is None
            opened = schedule_if_due(db, child_uuid, datetime.now(UTC))
            assert opened is not None
            db.commit()

        # Partially finish 2 recheck activities -> Today agrees on finished vs remaining.
        recheck_sess = client.post(
            "/sessions", json={"child_id": child_id}, headers=guardian
        ).json()["id"]
        for activity in RECHECK_ACTIVITIES[:2]:
            run_id = client.post(
                "/activity-runs",
                headers=guardian,
                json={
                    "session_id": recheck_sess,
                    "activity": activity,
                    "activity_version": _activity_version(activity),
                },
            ).json()["id"]
            if activity == "stars_not_clouds":
                _post_stars_events(
                    headers=guardian,
                    child_id=child_id,
                    session_id=recheck_sess,
                    run_id=run_id,
                    count=40,
                    nogo_commission=False,
                )
            assert (
                client.patch(
                    f"/activity-runs/{run_id}", json={"status": "completed"}, headers=guardian
                ).status_code
                == 200
            )

        mid_recheck = client.get(f"/children/{child_id}/today", headers=guardian).json()
        assert mid_recheck["phase"] == "recheck"
        assert mid_recheck["recheck_sequence"] == 1
        assert mid_recheck["finished_activities"] == list(RECHECK_ACTIVITIES[:2])
        assert mid_recheck["activities"] == list(RECHECK_ACTIVITIES[2:])

        # Finish remaining recheck activities -> baseline preserved, plan v3 active, Today -> plan.
        for activity in RECHECK_ACTIVITIES[2:]:
            run_id = client.post(
                "/activity-runs",
                headers=guardian,
                json={
                    "session_id": recheck_sess,
                    "activity": activity,
                    "activity_version": _activity_version(activity),
                },
            ).json()["id"]
            assert (
                client.patch(
                    f"/activity-runs/{run_id}", json={"status": "completed"}, headers=guardian
                ).status_code
                == 200
            )

        after_recheck = client.get(f"/children/{child_id}/today", headers=guardian).json()
        assert after_recheck["phase"] == "plan"
        plan_v3 = client.get(f"/children/{child_id}/plan", headers=guardian).json()
        assert plan_v3["version"] == 3
        assert after_recheck["plan_id"] == plan_v3["id"]

        with SessionLocal() as db:
            baselines_after = [
                (s.id, s.dimension, s.score, s.is_baseline)
                for s in db.scalars(
                    select(SkillScore)
                    .where(SkillScore.child_id == child_uuid, SkillScore.is_baseline.is_(True))
                    .order_by(SkillScore.dimension)
                ).all()
            ]
            assert baselines_after == baselines_before
            non_baselines = db.scalars(
                select(SkillScore).where(
                    SkillScore.child_id == child_uuid, SkillScore.is_baseline.is_(False)
                )
            ).all()
            assert non_baselines
            plans_final = [
                (p.version, p.status, p.created_by)
                for p in db.scalars(
                    select(Plan).where(Plan.child_id == child_uuid).order_by(Plan.version)
                ).all()
            ]
            assert plans_final == [
                (1, "superseded", "engine"),
                (2, "superseded", "therapist"),
                (3, "active", "engine"),
            ]
