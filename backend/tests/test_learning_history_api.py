"""Integration tests for B03 guardian learning history."""

import uuid
from datetime import UTC, date, datetime, timedelta

import pytest
from fastapi.testclient import TestClient

from app.auth.tokens import issue_token
from app.db import SessionLocal
from app.main import app
from app.models import (
    AccessLog,
    ActivityRun,
    CareTeamGrant,
    Child,
    ChildSession,
    Consent,
    Guardian,
    PracticeAssignment,
    Recheck,
    SkillScore,
    User,
    Week1Progress,
)

pytestmark = pytest.mark.auth
client = TestClient(app)


def _headers(user_id: uuid.UUID, _role: str = "") -> dict[str, str]:
    return {"Authorization": f"Bearer {issue_token(user_id)}"}


def _create_user(db, *, role: str, phone: str, name: str, guardian_id=None) -> User:
    user = User(
        id=uuid.uuid4(),
        role=role,
        phone=phone,
        name=name,
        guardian_id=guardian_id,
        is_active=True,
    )
    db.add(user)
    db.flush()
    return user


def _create_family(
    db, *, phone_suffix: str, child_name: str, teacher_share: bool = True
) -> tuple[Guardian, User, Child]:
    phone = f"+92355{phone_suffix}"
    guardian = Guardian(
        id=uuid.uuid4(),
        name=f"Guardian {phone_suffix}",
        relationship="mother",
        phone=phone,
        locale="en",
    )
    db.add(guardian)
    db.flush()
    user = _create_user(
        db, role="guardian", phone=phone, name=guardian.name, guardian_id=guardian.id
    )
    child = Child(
        id=uuid.uuid4(),
        guardian_id=guardian.id,
        name=child_name,
        date_of_birth=date(2018, 5, 1),
        area="lahore",
        schooling="home_school",
        grade=None,
        home_languages=["urdu", "english"],
    )
    db.add(child)
    db.flush()
    db.add(
        Consent(
            id=uuid.uuid4(),
            child_id=child.id,
            guardian_id=guardian.id,
            version="1.0",
            audio=True,
            video=False,
            teacher_share=teacher_share,
        )
    )
    db.flush()
    return guardian, user, child


def test_learning_history_mixed_categories_filters_ordering_and_baseline() -> None:
    db = SessionLocal()
    created_users: list[uuid.UUID] = []
    created_children: list[uuid.UUID] = []
    created_guardians: list[uuid.UUID] = []
    try:
        suffix = uuid.uuid4().hex[:7]
        guardian, guardian_user, child = _create_family(
            db, phone_suffix=suffix, child_name="Fictional History Child"
        )
        other_guardian, other_user, other_child = _create_family(
            db, phone_suffix=uuid.uuid4().hex[:7], child_name="Fictional Sibling Other"
        )
        teacher = _create_user(
            db, role="teacher", phone=f"+92356{suffix}", name="Fictional Teacher"
        )
        therapist = _create_user(
            db, role="therapist", phone=f"+92357{suffix}", name="Fictional Therapist"
        )
        admin = _create_user(db, role="admin", phone=f"+92358{suffix}", name="Fictional Admin")
        created_users.extend([guardian_user.id, other_user.id, teacher.id, therapist.id, admin.id])
        created_children.extend([child.id, other_child.id])
        created_guardians.extend([guardian.id, other_guardian.id])

        grant = CareTeamGrant(
            id=uuid.uuid4(),
            child_id=child.id,
            user_id=teacher.id,
            role="teacher",
            granted_by=guardian_user.id,
        )
        therapist_grant = CareTeamGrant(
            id=uuid.uuid4(),
            child_id=child.id,
            user_id=therapist.id,
            role="therapist",
            granted_by=guardian_user.id,
        )
        db.add_all([grant, therapist_grant])
        db.flush()

        now = datetime.now(UTC)

        # Exact completed Week 1 days: 1 and 2
        db.add_all(
            [
                Week1Progress(
                    child_id=child.id, day_index=1, completed_at=now - timedelta(days=20)
                ),
                Week1Progress(
                    child_id=child.id, day_index=2, completed_at=now - timedelta(days=19)
                ),
            ]
        )

        # 1) Old Week 1 completed run (20 days ago — inside 30d, outside 7d)
        old_session = ChildSession(
            id=uuid.uuid4(), child_id=child.id, started_at=now - timedelta(days=20)
        )
        db.add(old_session)
        db.flush()
        db.add(
            ActivityRun(
                id=uuid.uuid4(),
                session_id=old_session.id,
                activity="stars_not_clouds",
                activity_version="2.0.0",
                day_index=1,
                status="completed",
                started_at=now - timedelta(days=20, minutes=5),
                ended_at=now - timedelta(days=20),
            )
        )

        # 2) Week 1 skipped run (10 days ago — inside 30d, outside 7d)
        mid_session = ChildSession(
            id=uuid.uuid4(), child_id=child.id, started_at=now - timedelta(days=10)
        )
        db.add(mid_session)
        db.flush()
        db.add(
            ActivityRun(
                id=uuid.uuid4(),
                session_id=mid_session.id,
                activity="which_word",
                activity_version="1.0.0",
                day_index=2,
                status="skipped",
                started_at=now - timedelta(days=10, minutes=4),
                ended_at=now - timedelta(days=10),
            )
        )

        # 3) Completed recheck run (5 days ago — inside 7d)
        recheck = Recheck(
            id=uuid.uuid4(),
            child_id=child.id,
            sequence=1,
            due_at=now - timedelta(days=6),
            created_at=now - timedelta(days=6),
            completed_at=now - timedelta(days=5),
        )
        db.add(recheck)
        db.flush()
        recheck_session = ChildSession(
            id=uuid.uuid4(), child_id=child.id, started_at=now - timedelta(days=5, hours=1)
        )
        db.add(recheck_session)
        db.flush()
        db.add(
            ActivityRun(
                id=uuid.uuid4(),
                session_id=recheck_session.id,
                activity="watch_the_pond",
                activity_version="2.0.0",
                day_index=None,
                status="completed",
                started_at=now - timedelta(days=5, minutes=15),
                ended_at=now - timedelta(days=5, minutes=10),
            )
        )

        # Baseline + recheck scores tied strictly to this child
        db.add_all(
            [
                SkillScore(
                    id=uuid.uuid4(),
                    child_id=child.id,
                    dimension="sustained_attention",
                    score=60.0,
                    confidence=0.8,
                    is_baseline=True,
                    computed_at=now - timedelta(days=20),
                ),
                SkillScore(
                    id=uuid.uuid4(),
                    child_id=child.id,
                    dimension="sustained_attention",
                    score=72.0,
                    confidence=0.85,
                    is_baseline=False,
                    recheck_id=recheck.id,
                    computed_at=now - timedelta(days=5),
                ),
            ]
        )

        # 4) Later practice run (3 days ago — inside 7d)
        later_session = ChildSession(
            id=uuid.uuid4(), child_id=child.id, started_at=now - timedelta(days=3)
        )
        db.add(later_session)
        db.flush()
        db.add(
            ActivityRun(
                id=uuid.uuid4(),
                session_id=later_session.id,
                activity="copy_the_pattern",
                activity_version="1.0.0",
                day_index=None,
                status="completed",
                started_at=now - timedelta(days=3, minutes=5),
                ended_at=now - timedelta(days=3),
            )
        )

        # 5) Completed teacher-assigned practice (2 days ago — inside 7d)
        completed_assignment = PracticeAssignment(
            id=uuid.uuid4(),
            grant_id=grant.id,
            activity="stars_not_clouds",
            activity_version="2.0.0",
            content_version="2026.12.1",
            due_date=date.today() + timedelta(days=2),
            created_at=now - timedelta(days=4),
        )
        # 6) Pending teacher-assigned practice (1 day ago — inside 7d)
        pending_assignment = PracticeAssignment(
            id=uuid.uuid4(),
            grant_id=grant.id,
            activity="copy_the_pattern",
            activity_version="1.0.0",
            content_version="2026.12.1",
            due_date=date.today() + timedelta(days=5),
            created_at=now - timedelta(days=1),
        )
        db.add_all([completed_assignment, pending_assignment])
        db.flush()
        db.add(
            ActivityRun(
                id=uuid.uuid4(),
                session_id=later_session.id,
                assignment_id=completed_assignment.id,
                activity="stars_not_clouds",
                activity_version="2.0.0",
                day_index=None,
                status="completed",
                started_at=now - timedelta(days=2, minutes=4),
                ended_at=now - timedelta(days=2),
            )
        )

        # Other child's run must never leak into this child's history
        other_session = ChildSession(
            id=uuid.uuid4(), child_id=other_child.id, started_at=now - timedelta(hours=2)
        )
        db.add(other_session)
        db.flush()
        db.add(
            ActivityRun(
                id=uuid.uuid4(),
                session_id=other_session.id,
                activity="how_does_she_feel",
                activity_version="2.0.0",
                day_index=1,
                status="completed",
                started_at=now - timedelta(hours=2),
                ended_at=now - timedelta(hours=1),
            )
        )
        db.commit()

        guardian_hdr = _headers(guardian_user.id, "guardian")

        # Full history check
        resp = client.get(f"/children/{child.id}/learning-history", headers=guardian_hdr)
        assert resp.status_code == 200, resp.text
        data = resp.json()

        assert data["child_id"] == str(child.id)
        assert data["applied_days"] is None
        assert data["has_more"] is False
        assert data["week1_completed_days"] == [1, 2]
        assert data["week1_total_days"] == 7
        assert data["next_practice"]["phase"] == "week1"
        assert data["next_practice"]["day_index"] == 3
        assert data["next_practice"]["pending_assignments"] == ["copy_the_pattern"]
        assert data["baseline_summary"]["has_baseline"] is True
        assert data["baseline_summary"]["dimensions_tracked"] == 1
        assert data["baseline_summary"]["steady_or_growing_count"] == 1
        assert data["baseline_summary"]["latest_recheck_at"] is not None

        items = data["items"]
        assert len(items) == 6
        # Strict newest-first order
        timestamps = [datetime.fromisoformat(item["occurred_at"]) for item in items]
        assert timestamps == sorted(timestamps, reverse=True)

        # Verify categories and statuses match exact expected sequence (newest -> oldest)
        summary = [(item["category"], item["status"], item["activity"]) for item in items]
        assert summary == [
            ("assigned_practice", "assigned", "copy_the_pattern"),
            ("assigned_practice", "completed", "stars_not_clouds"),
            ("later_practice", "completed", "copy_the_pattern"),
            ("recheck", "completed", "watch_the_pond"),
            ("week1", "skipped", "which_word"),
            ("week1", "completed", "stars_not_clouds"),
        ]
        assert items[3]["recheck_sequence"] == 1
        assert items[4]["day_index"] == 2
        assert items[5]["day_index"] == 1
        assert all(item["activity"] != "how_does_she_feel" for item in items)

        # 7-day filter excludes 10-day and 20-day Week 1 items while keeping exact completed days
        resp_7d = client.get(f"/children/{child.id}/learning-history?days=7", headers=guardian_hdr)
        assert resp_7d.status_code == 200
        data_7d = resp_7d.json()
        assert data_7d["applied_days"] == 7
        assert data_7d["week1_completed_days"] == [1, 2]
        assert len(data_7d["items"]) == 4

        # Bounded limit sets has_more=True
        resp_limited = client.get(
            f"/children/{child.id}/learning-history?limit=2", headers=guardian_hdr
        )
        assert resp_limited.status_code == 200
        assert len(resp_limited.json()["items"]) == 2
        assert resp_limited.json()["has_more"] is True

        # Authorization matrix: other guardian, teacher, therapist, admin are all denied (403)
        for uid, role in [
            (other_user.id, "guardian"),
            (teacher.id, "teacher"),
            (therapist.id, "therapist"),
            (admin.id, "admin"),
        ]:
            denied = client.get(
                f"/children/{child.id}/learning-history", headers=_headers(uid, role)
            )
            assert denied.status_code == 403, f"expected 403 for {role}, got {denied.status_code}"

        # Unauthenticated is rejected
        assert client.get(f"/children/{child.id}/learning-history").status_code == 401
    finally:
        db.rollback()
        if created_users:
            db.query(AccessLog).filter(AccessLog.user_id.in_(created_users)).delete()
        if created_children:
            db.query(AccessLog).filter(AccessLog.child_id.in_(created_children)).delete()
            db.query(Child).filter(Child.id.in_(created_children)).delete()
        db.flush()
        if created_users:
            db.query(User).filter(User.id.in_(created_users)).delete()
        if created_guardians:
            db.query(Guardian).filter(Guardian.id.in_(created_guardians)).delete()
        db.commit()
        db.close()
