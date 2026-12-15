from uuid import UUID

from sqlalchemy import Select, false, select
from sqlalchemy.orm import Session

from app.auth.access import teacher_share_allowed
from app.models import ActivityRun, CareTeamGrant, PracticeAssignment, User
from app.schemas.assignments import AssignmentOut


def active_teacher_grants(
    db: Session, child_id: UUID, teacher_id: UUID | None = None
) -> Select[UUID]:
    query = (
        select(CareTeamGrant.id)
        .join(User, User.id == CareTeamGrant.user_id)
        .where(
            CareTeamGrant.child_id == child_id,
            CareTeamGrant.role == "teacher",
            CareTeamGrant.revoked_at.is_(None),
            User.role == "teacher",
            User.is_active,
        )
    )
    if not teacher_share_allowed(db, child_id):
        return query.where(false())
    if teacher_id is not None:
        return query.where(CareTeamGrant.user_id == teacher_id)
    return query


def live_assignment(db: Session, child_id: UUID, assignment_id: UUID) -> PracticeAssignment | None:
    return db.scalar(
        select(PracticeAssignment).where(
            PracticeAssignment.id == assignment_id,
            PracticeAssignment.cancelled_at.is_(None),
            PracticeAssignment.grant_id.in_(active_teacher_grants(db, child_id)),
        )
    )


def assignments_for(db: Session, child_id: UUID, *, teacher_id: UUID | None) -> list[AssignmentOut]:
    rows = db.execute(
        select(PracticeAssignment, ActivityRun.ended_at)
        .outerjoin(
            ActivityRun,
            (ActivityRun.assignment_id == PracticeAssignment.id)
            & (ActivityRun.status == "completed"),
        )
        .where(
            PracticeAssignment.cancelled_at.is_(None),
            PracticeAssignment.grant_id.in_(active_teacher_grants(db, child_id, teacher_id)),
        )
        .order_by(PracticeAssignment.created_at.desc(), PracticeAssignment.id)
    )
    return [
        AssignmentOut(
            id=item.id,
            activity=item.activity,
            activity_version=item.activity_version,
            content_version=item.content_version,
            due_date=item.due_date,
            status="assigned" if ended is None else "completed",
            completed_at=ended,
        )
        for item, ended in rows
    ]
