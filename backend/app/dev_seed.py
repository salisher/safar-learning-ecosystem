"""Idempotent development seeder with strictly fictional data.

Usage (from `backend/`):
    python -m app.dev_seed

Refuses to run unless `ENV=development`. Safe to run repeatedly on an already-seeded
database: every record uses deterministic UUIDv5 keys so re-runs fill in missing rows
without duplicating existing ones.

Seeded fictional accounts (sign in via `POST /auth/otp/request` to get `dev_code`):
- Admin:     +923000000001
- Therapist: +923000000002 (has care-team access to the completed Week-1 child)
- Teacher:   +923000000003
- Guardian:  +923000000010 (three fictional children: Day 1, Day 2 w/ re-offer, Plan)
"""

from __future__ import annotations

import uuid
from dataclasses import dataclass
from datetime import UTC, date, datetime, timedelta

from sqlalchemy import select
from sqlalchemy.dialects.postgresql import insert as pg_insert
from sqlalchemy.orm import Session

from app.api.onboarding import CONSENT_VERSION
from app.config import settings
from app.db import SessionLocal
from app.models import (
    ActivityRun,
    CareTeamGrant,
    Child,
    ChildSession,
    Consent,
    Guardian,
    Plan,
    School,
    SignalEvent,
    User,
)
from app.scoring.pipeline import recompute_and_replan
from app.week1.gate import try_complete_day
from app.week1.schedule import SCHEDULE

SEED_NAMESPACE = uuid.UUID("7f3b5f0a-2f89-4c9c-a3bb-0d1c0c5a4b41")

ADMIN_PHONE = "+923000000001"
THERAPIST_PHONE = "+923000000002"
TEACHER_PHONE = "+923000000003"
GUARDIAN_PHONE = "+923000000010"

ACTIVITY_VERSIONS: dict[str, str] = {
    "stars_not_clouds": "2.0.0",
    "watch_the_pond": "2.0.0",
    "read_and_answer": "2.0.0",
    "how_does_she_feel": "2.0.0",
    "oops_try_again": "1.1.0",
    "follow_instructions": "1.1.0",
    "story_and_questions": "1.1.0",
}


def seed_uuid(label: str) -> uuid.UUID:
    return uuid.uuid5(SEED_NAMESPACE, label)


@dataclass(frozen=True)
class SeedSummary:
    admin_phone: str
    therapist_phone: str
    teacher_phone: str
    guardian_phone: str
    school_id: uuid.UUID
    day1_child_id: uuid.UUID
    mid_week1_child_id: uuid.UUID
    plan_child_id: uuid.UUID


def _activity_version(activity: str) -> str:
    return ACTIVITY_VERSIONS.get(activity, "1.0.0")


def _dob_for_age(years: int, today: date) -> date:
    # Jan 15 keeps every seeded child inside its intended 5-12 age band year-round.
    return date(today.year - years, 1, 15)


def _ensure_user(
    db: Session,
    *,
    label: str,
    role: str,
    phone: str,
    name: str,
    guardian_id: uuid.UUID | None = None,
) -> User:
    existing = db.scalar(select(User).where(User.phone == phone))
    if existing is not None:
        if guardian_id is not None and existing.guardian_id is None:
            existing.guardian_id = guardian_id
        return existing
    user = User(
        id=seed_uuid(label),
        role=role,
        phone=phone,
        name=name,
        guardian_id=guardian_id,
    )
    db.add(user)
    db.flush()
    return user


def _ensure_guardian(db: Session) -> Guardian:
    existing = db.scalar(select(Guardian).where(Guardian.phone == GUARDIAN_PHONE))
    if existing is not None:
        return existing
    guardian = Guardian(
        id=seed_uuid("guardian:demo"),
        name="Demo Guardian",
        relationship="mother",
        phone=GUARDIAN_PHONE,
        locale="en",
    )
    db.add(guardian)
    db.flush()
    return guardian


def _ensure_school(db: Session) -> School:
    school_id = seed_uuid("school:safar-demo")
    existing = db.get(School, school_id)
    if existing is not None:
        return existing
    school = School(id=school_id, name="Safar Demo School", area="karachi")
    db.add(school)
    db.flush()
    return school


def _ensure_child_with_consent(
    db: Session,
    *,
    label: str,
    guardian_id: uuid.UUID,
    name: str,
    date_of_birth: date,
    schooling: str,
    school_id: uuid.UUID | None,
    grade: str | None,
    home_languages: list[str],
    avatar: str,
) -> Child:
    child_id = seed_uuid(f"child:{label}")
    child = db.get(Child, child_id)
    if child is None:
        child = Child(
            id=child_id,
            guardian_id=guardian_id,
            name=name,
            date_of_birth=date_of_birth,
            gender="prefer_not_to_say",
            area="karachi",
            schooling=schooling,
            school_id=school_id,
            grade=grade,
            home_languages=home_languages,
            avatar=avatar,
        )
        db.add(child)
        db.flush()

    consent_id = seed_uuid(f"consent:{label}")
    if db.get(Consent, consent_id) is None:
        db.add(
            Consent(
                id=consent_id,
                child_id=child.id,
                guardian_id=guardian_id,
                version=CONSENT_VERSION,
                audio=True,
                video=False,
                teacher_share=schooling == "school",
            )
        )
        db.flush()
    return child


def _ensure_session(
    db: Session,
    *,
    label: str,
    child_id: uuid.UUID,
    started_at: datetime,
    mood_before: int,
    mood_after: int,
) -> ChildSession:
    session_id = seed_uuid(f"session:{label}")
    existing = db.get(ChildSession, session_id)
    if existing is not None:
        return existing
    session = ChildSession(
        id=session_id,
        child_id=child_id,
        started_at=started_at,
        ended_at=started_at + timedelta(minutes=12),
        device_info={"seeded": True},
        mood_before=mood_before,
        mood_after=mood_after,
    )
    db.add(session)
    db.flush()
    return session


def _ensure_run(
    db: Session,
    *,
    label: str,
    session_id: uuid.UUID,
    activity: str,
    day_index: int,
    status: str,
    started_at: datetime,
) -> ActivityRun:
    run_id = seed_uuid(f"run:{label}")
    existing = db.get(ActivityRun, run_id)
    if existing is not None:
        return existing
    run = ActivityRun(
        id=run_id,
        session_id=session_id,
        activity=activity,
        activity_version=_activity_version(activity),
        day_index=day_index,
        status=status,
        started_at=started_at,
        ended_at=started_at + timedelta(minutes=3),
    )
    db.add(run)
    db.flush()
    return run


def _insert_events_idempotent(db: Session, rows: list[dict]) -> None:
    if not rows:
        return
    stmt = pg_insert(SignalEvent).values(rows).on_conflict_do_nothing(index_elements=["event_id"])
    db.execute(stmt)


def _stars_events(
    *,
    label: str,
    child_id: uuid.UUID,
    session_id: uuid.UUID,
    run_id: uuid.UUID,
    base_ts: datetime,
    go_hits: int,
    nogo_commissions: int,
) -> list[dict]:
    """Build 80 v2 stars_not_clouds events (60 go, 20 nogo) with deterministic IDs."""
    rows: list[dict] = []
    for i in range(60):
        responded = i < go_hits
        rows.append(
            {
                "event_id": seed_uuid(f"event:{label}:go:{i}"),
                "child_id": child_id,
                "session_id": session_id,
                "activity_run_id": run_id,
                "activity": "stars_not_clouds",
                "activity_version": "2.0.0",
                "event_type": "response",
                "ts_client": base_ts + timedelta(seconds=i * 2),
                "payload": {
                    "trial_type": "go",
                    "responded": responded,
                    "reaction_ms": 480 + (i % 7) * 25 if responded else None,
                },
                "source": "game",
            }
        )
    for i in range(20):
        responded = i < nogo_commissions
        rows.append(
            {
                "event_id": seed_uuid(f"event:{label}:nogo:{i}"),
                "child_id": child_id,
                "session_id": session_id,
                "activity_run_id": run_id,
                "activity": "stars_not_clouds",
                "activity_version": "2.0.0",
                "event_type": "response",
                "ts_client": base_ts + timedelta(seconds=(60 + i) * 2),
                "payload": {
                    "trial_type": "nogo",
                    "responded": responded,
                    "reaction_ms": 410 + (i % 5) * 20 if responded else None,
                },
                "source": "game",
            }
        )
    return rows


def _pond_events(
    *,
    label: str,
    child_id: uuid.UUID,
    session_id: uuid.UUID,
    run_id: uuid.UUID,
    base_ts: datetime,
) -> list[dict]:
    """Build 60 v2 watch_the_pond events (15 target, 45 nontarget, 10% distractor)."""
    rows: list[dict] = []
    for i in range(60):
        is_target = i % 4 == 0
        distractor = i % 10 == 3
        responded = is_target and not (distractor and i % 20 == 3)
        rows.append(
            {
                "event_id": seed_uuid(f"event:{label}:pond:{i}"),
                "child_id": child_id,
                "session_id": session_id,
                "activity_run_id": run_id,
                "activity": "watch_the_pond",
                "activity_version": "2.0.0",
                "event_type": "response",
                "ts_client": base_ts + timedelta(seconds=i * 2),
                "payload": {
                    "trial_type": "target" if is_target else "nontarget",
                    "responded": responded,
                    "reaction_ms": 540 + (i % 6) * 30 if responded else None,
                    "time_bucket": 0 if i < 30 else 1,
                    "distractor": distractor,
                },
                "source": "game",
            }
        )
    return rows


def _which_word_events(
    *,
    label: str,
    child_id: uuid.UUID,
    session_id: uuid.UUID,
    run_id: uuid.UUID,
    base_ts: datetime,
) -> list[dict]:
    """Build 20 v1 which_word response events with deterministic IDs."""
    pairs = (
        ("cat", "bat"),
        ("coat", "goat"),
        ("bear", "pear"),
        ("chair", "hair"),
        ("light", "kite"),
    )
    rows: list[dict] = []
    for i in range(20):
        first, second = pairs[i % len(pairs)]
        target = first if i % 2 == 0 else second
        selected = target if i % 5 != 4 else (second if target == first else first)
        rows.append(
            {
                "event_id": seed_uuid(f"event:{label}:word:{i}"),
                "child_id": child_id,
                "session_id": session_id,
                "activity_run_id": run_id,
                "activity": "which_word",
                "activity_version": "1.0.0",
                "event_type": "response",
                "ts_client": base_ts + timedelta(seconds=i * 3),
                "payload": {
                    "target": target,
                    "selected": selected,
                    "reaction_ms": 620 + (i % 5) * 40,
                },
                "source": "game",
            }
        )
    return rows


def _seed_mid_week1_child(db: Session, child: Child, now: datetime) -> None:
    """Complete Day 1 with `which_word` skipped so Day 2 surfaces it as a re-offer."""
    day1_ts = now - timedelta(days=1)
    session = _ensure_session(
        db,
        label="mid-week1:day1",
        child_id=child.id,
        started_at=day1_ts,
        mood_before=1,
        mood_after=1,
    )
    _ensure_run(
        db,
        label="mid-week1:day1:sensory_setup",
        session_id=session.id,
        activity="sensory_setup",
        day_index=1,
        status="completed",
        started_at=day1_ts,
    )
    stars_run = _ensure_run(
        db,
        label="mid-week1:day1:stars_not_clouds",
        session_id=session.id,
        activity="stars_not_clouds",
        day_index=1,
        status="completed",
        started_at=day1_ts + timedelta(minutes=2),
    )
    _insert_events_idempotent(
        db,
        _stars_events(
            label="mid-week1:day1:stars",
            child_id=child.id,
            session_id=session.id,
            run_id=stars_run.id,
            base_ts=day1_ts + timedelta(minutes=2),
            go_hits=54,
            nogo_commissions=3,
        ),
    )
    _ensure_run(
        db,
        label="mid-week1:day1:which_word",
        session_id=session.id,
        activity="which_word",
        day_index=1,
        status="skipped",
        started_at=day1_ts + timedelta(minutes=6),
    )
    try_complete_day(db, child.id, 1)


def _seed_plan_child(
    db: Session,
    child: Child,
    *,
    therapist: User,
    guardian_user: User,
    now: datetime,
) -> None:
    """Complete Days 1-7 with sample trial events, baseline scores, and an active plan."""
    for day_index, activities in SCHEDULE.items():
        day_ts = now - timedelta(days=8 - day_index)
        session = _ensure_session(
            db,
            label=f"plan:day{day_index}",
            child_id=child.id,
            started_at=day_ts,
            mood_before=0,
            mood_after=1,
        )
        for offset, activity in enumerate(activities):
            run_ts = day_ts + timedelta(minutes=offset * 3)
            run = _ensure_run(
                db,
                label=f"plan:day{day_index}:{activity}",
                session_id=session.id,
                activity=activity,
                day_index=day_index,
                status="completed",
                started_at=run_ts,
            )
            if activity == "stars_not_clouds":
                # Lower impulse accuracy so the rules engine reliably assigns focus_attention.
                _insert_events_idempotent(
                    db,
                    _stars_events(
                        label=f"plan:day{day_index}:stars",
                        child_id=child.id,
                        session_id=session.id,
                        run_id=run.id,
                        base_ts=run_ts,
                        go_hits=44,
                        nogo_commissions=11,
                    ),
                )
            elif activity == "watch_the_pond":
                _insert_events_idempotent(
                    db,
                    _pond_events(
                        label=f"plan:day{day_index}:pond",
                        child_id=child.id,
                        session_id=session.id,
                        run_id=run.id,
                        base_ts=run_ts,
                    ),
                )
            elif activity == "which_word":
                _insert_events_idempotent(
                    db,
                    _which_word_events(
                        label=f"plan:day{day_index}:word",
                        child_id=child.id,
                        session_id=session.id,
                        run_id=run.id,
                        base_ts=run_ts,
                    ),
                )
        try_complete_day(db, child.id, day_index)

    grant_id = seed_uuid("grant:plan:therapist")
    if db.get(CareTeamGrant, grant_id) is None:
        db.add(
            CareTeamGrant(
                id=grant_id,
                child_id=child.id,
                user_id=therapist.id,
                role="therapist",
                granted_by=guardian_user.id,
            )
        )
        db.flush()

    existing_plan = db.scalar(
        select(Plan).where(Plan.child_id == child.id, Plan.status == "active")
    )
    if existing_plan is None:
        recompute_and_replan(db, child.id, is_baseline=True)


def seed(db: Session, *, allow_non_dev: bool = False) -> SeedSummary:
    """Populate deterministic fictional dev data. Refuses to run outside development."""
    if not allow_non_dev and not settings.is_development:
        raise RuntimeError(
            f"Refusing to seed fictional dev data when ENV={settings.env!r}; "
            "set ENV=development to run app.dev_seed."
        )

    now = datetime.now(UTC)
    today = now.date()

    _ensure_user(db, label="user:admin", role="admin", phone=ADMIN_PHONE, name="Demo Admin")
    therapist = _ensure_user(
        db,
        label="user:therapist",
        role="therapist",
        phone=THERAPIST_PHONE,
        name="Demo Therapist",
    )
    _ensure_user(
        db,
        label="user:teacher",
        role="teacher",
        phone=TEACHER_PHONE,
        name="Demo Teacher",
    )

    school = _ensure_school(db)
    guardian = _ensure_guardian(db)
    guardian_user = _ensure_user(
        db,
        label="user:guardian",
        role="guardian",
        phone=GUARDIAN_PHONE,
        name=guardian.name,
        guardian_id=guardian.id,
    )

    day1_child = _ensure_child_with_consent(
        db,
        label="day1",
        guardian_id=guardian.id,
        name="Demo Ayaan",
        date_of_birth=_dob_for_age(6, today),
        schooling="home_school",
        school_id=None,
        grade=None,
        home_languages=["urdu", "english"],
        avatar="fox",
    )
    mid_week1_child = _ensure_child_with_consent(
        db,
        label="mid-week1",
        guardian_id=guardian.id,
        name="Demo Zoya",
        date_of_birth=_dob_for_age(9, today),
        schooling="school",
        school_id=school.id,
        grade="3",
        home_languages=["urdu"],
        avatar="owl",
    )
    plan_child = _ensure_child_with_consent(
        db,
        label="plan",
        guardian_id=guardian.id,
        name="Demo Bilal",
        date_of_birth=_dob_for_age(11, today),
        schooling="school",
        school_id=school.id,
        grade="5",
        home_languages=["urdu", "english"],
        avatar="star",
    )

    _seed_mid_week1_child(db, mid_week1_child, now)
    _seed_plan_child(
        db,
        plan_child,
        therapist=therapist,
        guardian_user=guardian_user,
        now=now,
    )
    db.commit()

    return SeedSummary(
        admin_phone=ADMIN_PHONE,
        therapist_phone=THERAPIST_PHONE,
        teacher_phone=TEACHER_PHONE,
        guardian_phone=GUARDIAN_PHONE,
        school_id=school.id,
        day1_child_id=day1_child.id,
        mid_week1_child_id=mid_week1_child.id,
        plan_child_id=plan_child.id,
    )


def main() -> int:
    db = SessionLocal()
    try:
        summary = seed(db)
    finally:
        db.close()

    print("Seeded fictional Safar development data (OTP dev_code enabled in development):")
    print(f"  Admin phone:     {summary.admin_phone}")
    print(f"  Therapist phone: {summary.therapist_phone}")
    print(f"  Teacher phone:   {summary.teacher_phone}")
    print(f"  Guardian phone:  {summary.guardian_phone}")
    print(f"  Day 1 child:     {summary.day1_child_id}")
    print(f"  Mid-Week1 child: {summary.mid_week1_child_id}")
    print(f"  Plan child:      {summary.plan_child_id}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
