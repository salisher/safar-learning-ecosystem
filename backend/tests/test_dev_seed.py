from collections.abc import Iterator

import pytest
from fastapi.testclient import TestClient
from sqlalchemy import func, select

from app import dev_seed
from app.config import settings
from app.db import SessionLocal
from app.main import app
from app.models import AccessLog, Child, Guardian, Plan, School, SignalEvent, SkillScore, User

client = TestClient(app)


@pytest.fixture
def _cleanup_seeded_data() -> Iterator[None]:
    """Remove only rows created by app.dev_seed so tests leave the DB clean."""
    yield
    db = SessionLocal()
    try:
        seeded_phones = (
            dev_seed.ADMIN_PHONE,
            dev_seed.THERAPIST_PHONE,
            dev_seed.TEACHER_PHONE,
            dev_seed.GUARDIAN_PHONE,
        )
        seeded_user_ids = [
            uid for (uid,) in db.query(User.id).filter(User.phone.in_(seeded_phones)).all()
        ]
        if seeded_user_ids:
            db.query(AccessLog).filter(AccessLog.user_id.in_(seeded_user_ids)).delete()
        for label in ("day1", "mid-week1", "plan"):
            child_id = dev_seed.seed_uuid(f"child:{label}")
            db.query(AccessLog).filter(AccessLog.child_id == child_id).delete()
            db.query(Child).filter_by(id=child_id).delete()
        db.flush()
        for phone in seeded_phones:
            db.query(User).filter_by(phone=phone).delete()
        db.query(Guardian).filter_by(phone=dev_seed.GUARDIAN_PHONE).delete()
        school_id = dev_seed.seed_uuid("school:safar-demo")
        if db.query(Child).filter_by(school_id=school_id).count() == 0:
            db.query(School).filter_by(id=school_id).delete()
        db.commit()
    finally:
        db.close()


def test_dev_seed_populates_week1_and_plan_states(_cleanup_seeded_data: None) -> None:
    db = SessionLocal()
    try:
        summary = dev_seed.seed(db)
    finally:
        db.close()

    # Day 1 child: fresh Week 1 Day 1, zero completed days.
    day1_today = client.get(f"/children/{summary.day1_child_id}/today")
    assert day1_today.status_code == 200
    assert day1_today.json()["phase"] == "week1"
    assert day1_today.json()["day_index"] == 1
    assert day1_today.json()["reoffer"] == []

    day1_progress = client.get(f"/children/{summary.day1_child_id}/week1-progress")
    assert day1_progress.status_code == 200
    assert day1_progress.json()["completed_day_indices"] == []

    # Mid-Week 1 child: Day 1 completed with `which_word` skipped -> Day 2 with re-offer.
    mid_today = client.get(f"/children/{summary.mid_week1_child_id}/today")
    assert mid_today.status_code == 200
    assert mid_today.json()["phase"] == "week1"
    assert mid_today.json()["day_index"] == 2
    assert mid_today.json()["reoffer"] == ["which_word"]

    mid_progress = client.get(f"/children/{summary.mid_week1_child_id}/week1-progress")
    assert mid_progress.status_code == 200
    assert mid_progress.json()["completed_day_indices"] == [1]

    # Completed Week-1 child: baseline scores + active plan + phase="plan".
    plan_today = client.get(f"/children/{summary.plan_child_id}/today")
    assert plan_today.status_code == 200
    assert plan_today.json()["phase"] == "plan"
    assert plan_today.json()["plan_id"] is not None

    plan_resp = client.get(f"/children/{summary.plan_child_id}/plan")
    assert plan_resp.status_code == 200
    assert plan_resp.json()["modules"]

    profile_resp = client.get(f"/children/{summary.plan_child_id}/profile")
    assert profile_resp.status_code == 200
    dims = {row["dimension"] for row in profile_resp.json()["scores"]}
    assert {"impulse_control", "sustained_attention", "speech_perception"}.issubset(dims)


def test_dev_seed_is_idempotent(_cleanup_seeded_data: None) -> None:
    db = SessionLocal()
    try:
        first = dev_seed.seed(db)
        counts_before = (
            db.scalar(
                select(func.count()).select_from(Child).where(Child.id == first.plan_child_id)
            ),
            db.scalar(
                select(func.count())
                .select_from(SignalEvent)
                .where(SignalEvent.child_id == first.plan_child_id)
            ),
            db.scalar(
                select(func.count())
                .select_from(SkillScore)
                .where(SkillScore.child_id == first.plan_child_id)
            ),
            db.scalar(
                select(func.count()).select_from(Plan).where(Plan.child_id == first.plan_child_id)
            ),
        )
        second = dev_seed.seed(db)
        counts_after = (
            db.scalar(
                select(func.count()).select_from(Child).where(Child.id == second.plan_child_id)
            ),
            db.scalar(
                select(func.count())
                .select_from(SignalEvent)
                .where(SignalEvent.child_id == second.plan_child_id)
            ),
            db.scalar(
                select(func.count())
                .select_from(SkillScore)
                .where(SkillScore.child_id == second.plan_child_id)
            ),
            db.scalar(
                select(func.count()).select_from(Plan).where(Plan.child_id == second.plan_child_id)
            ),
        )
    finally:
        db.close()

    assert first == second
    assert counts_before == counts_after


def test_dev_seed_refuses_non_development_env(monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.setattr(settings, "env", "production")
    db = SessionLocal()
    try:
        with pytest.raises(RuntimeError, match="ENV='production'"):
            dev_seed.seed(db)
    finally:
        db.close()
