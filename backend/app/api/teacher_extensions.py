from collections import defaultdict
from datetime import UTC, date, datetime
from uuid import UUID

from fastapi import APIRouter, Depends, HTTPException, Query, Request
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.auth.access import Access, Principal, authorize_child, check_child_access, lock_child
from app.auth.deps import current_principal
from app.db import get_db
from app.models import (
    ActivityRun,
    CareTeamGrant,
    Child,
    PracticeAssignment,
    PracticeAssignmentEvent,
    TeacherClass,
)
from app.practice_assignments import active_teacher_grants
from app.schemas.teacher_extensions import (
    AssignmentCancelIn,
    AssignmentEventAction,
    AssignmentHistoryEventOut,
    AssignmentRescheduleIn,
    CoverageFollowUpOut,
    GameCoverageOut,
    PracticeCoverageOut,
    TeacherAssignmentBucket,
    TeacherAssignmentItemOut,
    TeacherAssignmentStatus,
)

router = APIRouter(tags=["teacher extensions"])


def _require_teacher(principal: Principal) -> UUID:
    if principal.role != "teacher" or principal.user_id is None:
        raise HTTPException(status_code=403, detail="not available for this role")
    return principal.user_id


def _verify_owned_class(db: Session, class_id: UUID | None, teacher_id: UUID) -> None:
    if class_id is None:
        return
    cls = db.get(TeacherClass, class_id)
    if cls is None or cls.teacher_id != teacher_id:
        raise HTTPException(status_code=404, detail="class not found")


def _completed_map(db: Session, assignment_ids: list[UUID]) -> dict[UUID, datetime]:
    if not assignment_ids:
        return {}
    rows = db.execute(
        select(ActivityRun.assignment_id, ActivityRun.ended_at)
        .where(
            ActivityRun.assignment_id.in_(assignment_ids),
            ActivityRun.status == "completed",
            ActivityRun.ended_at.is_not(None),
        )
        .order_by(ActivityRun.ended_at.asc(), ActivityRun.id.asc())
    ).all()
    completed: dict[UUID, datetime] = {}
    for assignment_id, ended_at in rows:
        if assignment_id is not None and ended_at is not None and assignment_id not in completed:
            completed[assignment_id] = ended_at
    return completed


def _history_map(
    db: Session, assignment_ids: list[UUID]
) -> dict[UUID, list[AssignmentHistoryEventOut]]:
    if not assignment_ids:
        return {}
    rows = db.scalars(
        select(PracticeAssignmentEvent)
        .where(PracticeAssignmentEvent.assignment_id.in_(assignment_ids))
        .order_by(PracticeAssignmentEvent.created_at.desc(), PracticeAssignmentEvent.id.desc())
    ).all()
    grouped: dict[UUID, list[AssignmentHistoryEventOut]] = defaultdict(list)
    for row in rows:
        action: AssignmentEventAction = (
            "rescheduled" if row.action == "rescheduled" else "cancelled"
        )
        grouped[row.assignment_id].append(
            AssignmentHistoryEventOut(
                id=row.id,
                action=action,
                previous_due_date=row.previous_due_date,
                new_due_date=row.new_due_date,
                reason=row.reason,
                created_at=row.created_at,
            )
        )
    return grouped


def _build_item(
    *,
    assignment: PracticeAssignment,
    child_id: UUID,
    child_name: str,
    class_name: str | None,
    completed_at: datetime | None,
    history: list[AssignmentHistoryEventOut],
    today: date,
) -> TeacherAssignmentItemOut:
    status: TeacherAssignmentStatus
    unavailable_reason: str | None = None
    if assignment.cancelled_at is not None:
        status = "cancelled"
        unavailable_reason = "This assignment was cancelled and cannot be changed."
    elif completed_at is not None:
        status = "completed"
        unavailable_reason = "Completed assignments cannot be changed."
    else:
        status = "assigned"

    is_past_due = (
        status == "assigned" and assignment.due_date is not None and assignment.due_date < today
    )
    return TeacherAssignmentItemOut(
        id=assignment.id,
        child_id=child_id,
        child_name=child_name,
        class_id=assignment.class_id,
        class_name=class_name,
        activity=assignment.activity,
        activity_version=assignment.activity_version,
        content_version=assignment.content_version,
        due_date=assignment.due_date,
        status=status,
        is_past_due=is_past_due,
        completed_at=completed_at,
        cancelled_at=assignment.cancelled_at,
        created_at=assignment.created_at,
        updated_at=assignment.updated_at,
        can_modify=status == "assigned",
        unavailable_reason=unavailable_reason,
        history=history,
    )


def _fetch_teacher_rows(
    db: Session,
    *,
    teacher_id: UUID,
    class_id: UUID | None = None,
    activity: str | None = None,
) -> list[tuple[PracticeAssignment, CareTeamGrant, Child, str | None]]:
    stmt = (
        select(PracticeAssignment, CareTeamGrant, Child, TeacherClass.name)
        .join(CareTeamGrant, CareTeamGrant.id == PracticeAssignment.grant_id)
        .join(Child, Child.id == CareTeamGrant.child_id)
        .outerjoin(TeacherClass, TeacherClass.id == PracticeAssignment.class_id)
        .where(
            CareTeamGrant.user_id == teacher_id,
            CareTeamGrant.role == "teacher",
            CareTeamGrant.revoked_at.is_(None),
        )
        .order_by(PracticeAssignment.created_at.desc(), PracticeAssignment.id.desc())
    )
    if class_id is not None:
        stmt = stmt.where(PracticeAssignment.class_id == class_id)
    if activity is not None:
        stmt = stmt.where(PracticeAssignment.activity == activity)
    return list(db.execute(stmt).all())  # type: ignore[arg-type]


def _authorized_child_ids(
    db: Session,
    principal: Principal,
    request: Request,
    child_ids: set[UUID],
) -> set[UUID]:
    allowed: set[UUID] = set()
    for cid in child_ids:
        if check_child_access(db, principal, cid, Access.VIEW, request):
            allowed.add(cid)
    return allowed


@router.get("/teacher/assignments", response_model=list[TeacherAssignmentItemOut])
def list_teacher_assignments(
    request: Request,
    bucket: TeacherAssignmentBucket = Query(default="all"),
    date_from: date | None = None,
    date_to: date | None = None,
    class_id: UUID | None = Query(default=None),
    activity: str | None = Query(default=None),
    principal: Principal = Depends(current_principal),
    db: Session = Depends(get_db),
) -> list[TeacherAssignmentItemOut]:
    """TE01: Teacher-only assignment calendar & follow-ups across authorized learners."""
    teacher_id = _require_teacher(principal)
    if date_from and date_to and date_from > date_to:
        raise HTTPException(status_code=422, detail="date_from cannot be after date_to")
    _verify_owned_class(db, class_id, teacher_id)

    raw_rows = _fetch_teacher_rows(db, teacher_id=teacher_id, class_id=class_id, activity=activity)
    if not raw_rows:
        return []

    allowed_children = _authorized_child_ids(
        db, principal, request, {grant.child_id for _, grant, _, _ in raw_rows}
    )
    # Re-fetch rows after check_child_access commits audit logs so ORM objects stay clean.
    raw_rows = _fetch_teacher_rows(db, teacher_id=teacher_id, class_id=class_id, activity=activity)
    visible_rows = [row for row in raw_rows if row[1].child_id in allowed_children]
    if not visible_rows:
        return []

    assignment_ids = [assignment.id for assignment, _, _, _ in visible_rows]
    completed = _completed_map(db, assignment_ids)
    histories = _history_map(db, assignment_ids)
    today = datetime.now(UTC).date()

    items: list[TeacherAssignmentItemOut] = []
    for assignment, grant, child, class_name in visible_rows:
        effective_date = assignment.due_date or assignment.created_at.date()
        if (date_from and effective_date < date_from) or (date_to and effective_date > date_to):
            continue
        item = _build_item(
            assignment=assignment,
            child_id=grant.child_id,
            child_name=child.name,
            class_name=class_name,
            completed_at=completed.get(assignment.id),
            history=histories.get(assignment.id, []),
            today=today,
        )
        if bucket == "all" and item.status == "cancelled":
            continue
        if bucket == "upcoming" and (item.status != "assigned" or item.is_past_due):
            continue
        if bucket == "past_due" and not item.is_past_due:
            continue
        if bucket == "completed" and item.status != "completed":
            continue
        if bucket == "cancelled" and item.status != "cancelled":
            continue
        items.append(item)

    if bucket in ("upcoming", "past_due"):
        items.sort(
            key=lambda x: (
                x.due_date is None,
                x.due_date or date.max,
                -x.created_at.timestamp(),
            )
        )
    return items


def _lock_teacher_assignment(
    db: Session,
    *,
    assignment_id: UUID,
    principal: Principal,
    teacher_id: UUID,
    request: Request,
) -> tuple[PracticeAssignment, UUID, str, str | None]:
    row = db.execute(
        select(PracticeAssignment, CareTeamGrant)
        .join(CareTeamGrant, CareTeamGrant.id == PracticeAssignment.grant_id)
        .where(
            PracticeAssignment.id == assignment_id,
            CareTeamGrant.user_id == teacher_id,
            CareTeamGrant.role == "teacher",
        )
    ).first()
    if row is None:
        raise HTTPException(status_code=404, detail="assignment not found")

    _assignment, grant = row
    child_id = grant.child_id
    grant_revoked = grant.revoked_at is not None

    if grant_revoked:
        raise HTTPException(
            status_code=403,
            detail="Teacher access to this child has been revoked.",
        )

    # authorize_child verifies live grant + teacher_share consent and writes access_log.
    authorize_child(db, principal, child_id, Access.PLAY, request, roles=("teacher",))

    # Synchronize with run completion, grant changes and consent changes. The
    # audit commit released prior locks, so check the original grant again.
    lock_child(db, child_id)
    locked = db.scalar(
        select(PracticeAssignment)
        .where(
            PracticeAssignment.id == assignment_id,
            PracticeAssignment.grant_id.in_(active_teacher_grants(db, child_id, teacher_id)),
        )
        .with_for_update()
        .execution_options(populate_existing=True)
    )
    if locked is None:
        raise HTTPException(status_code=403, detail="Teacher access is no longer active.")

    child = db.get(Child, child_id)
    child_name = child.name if child is not None else ""
    class_name: str | None = None
    if locked.class_id is not None:
        cls = db.get(TeacherClass, locked.class_id)
        class_name = cls.name if cls is not None else None
    return locked, child_id, child_name, class_name


@router.patch(
    "/teacher/assignments/{assignment_id}",
    response_model=TeacherAssignmentItemOut,
)
def reschedule_teacher_assignment(
    assignment_id: UUID,
    body: AssignmentRescheduleIn,
    request: Request,
    principal: Principal = Depends(current_principal),
    db: Session = Depends(get_db),
) -> TeacherAssignmentItemOut:
    """TE01: Reschedule an active pending assignment's due date and preserve change history."""
    teacher_id = _require_teacher(principal)
    assignment, child_id, child_name, class_name = _lock_teacher_assignment(
        db,
        assignment_id=assignment_id,
        principal=principal,
        teacher_id=teacher_id,
        request=request,
    )

    completed = _completed_map(db, [assignment.id])
    if assignment.id in completed:
        raise HTTPException(status_code=409, detail="Completed assignments cannot be rescheduled.")
    if assignment.cancelled_at is not None:
        raise HTTPException(status_code=409, detail="Cancelled assignments cannot be rescheduled.")

    previous_due = assignment.due_date
    now = datetime.now(UTC)
    assignment.due_date = body.due_date
    assignment.updated_at = now
    db.add(
        PracticeAssignmentEvent(
            assignment_id=assignment.id,
            actor_user_id=teacher_id,
            created_at=now,
            action="rescheduled",
            previous_due_date=previous_due,
            new_due_date=body.due_date,
            reason=body.reason,
        )
    )
    db.flush()
    histories = _history_map(db, [assignment.id])
    result = _build_item(
        assignment=assignment,
        child_id=child_id,
        child_name=child_name,
        class_name=class_name,
        completed_at=None,
        history=histories.get(assignment.id, []),
        today=now.date(),
    )
    db.commit()
    return result


@router.post(
    "/teacher/assignments/{assignment_id}/cancel",
    response_model=TeacherAssignmentItemOut,
)
def cancel_teacher_assignment(
    assignment_id: UUID,
    request: Request,
    body: AssignmentCancelIn | None = None,
    principal: Principal = Depends(current_principal),
    db: Session = Depends(get_db),
) -> TeacherAssignmentItemOut:
    """TE01: Cancel a pending assignment while preserving history and leaving Week 1 intact."""
    teacher_id = _require_teacher(principal)
    assignment, child_id, child_name, class_name = _lock_teacher_assignment(
        db,
        assignment_id=assignment_id,
        principal=principal,
        teacher_id=teacher_id,
        request=request,
    )

    completed = _completed_map(db, [assignment.id])
    if assignment.id in completed:
        raise HTTPException(status_code=409, detail="Completed assignments cannot be cancelled.")
    if assignment.cancelled_at is not None:
        raise HTTPException(status_code=409, detail="This assignment is already cancelled.")

    now = datetime.now(UTC)
    previous_due = assignment.due_date
    assignment.cancelled_at = now
    assignment.cancelled_by = teacher_id
    assignment.updated_at = now
    db.add(
        PracticeAssignmentEvent(
            assignment_id=assignment.id,
            actor_user_id=teacher_id,
            created_at=now,
            action="cancelled",
            previous_due_date=previous_due,
            new_due_date=None,
            reason=body.reason if body is not None else None,
        )
    )
    db.flush()
    histories = _history_map(db, [assignment.id])
    result = _build_item(
        assignment=assignment,
        child_id=child_id,
        child_name=child_name,
        class_name=class_name,
        completed_at=None,
        history=histories.get(assignment.id, []),
        today=now.date(),
    )
    db.commit()
    return result


@router.get("/teacher/practice-coverage", response_model=PracticeCoverageOut)
def get_practice_coverage(
    request: Request,
    class_id: UUID | None = Query(default=None),
    activity: str | None = Query(default=None),
    date_from: date | None = Query(default=None),
    date_to: date | None = Query(default=None),
    principal: Principal = Depends(current_principal),
    db: Session = Depends(get_db),
) -> PracticeCoverageOut:
    """TE02: Task-completion coverage summary across authorized learners (no scores or rankings)."""
    teacher_id = _require_teacher(principal)
    if date_from is not None and date_to is not None and date_from > date_to:
        raise HTTPException(status_code=422, detail="date_from cannot be after date_to")
    _verify_owned_class(db, class_id, teacher_id)

    raw_rows = _fetch_teacher_rows(db, teacher_id=teacher_id, class_id=class_id, activity=activity)
    if not raw_rows:
        return PracticeCoverageOut(
            assigned_total=0,
            completed_total=0,
            pending_total=0,
            past_due_total=0,
            by_game=[],
            follow_ups=[],
        )

    allowed_children = _authorized_child_ids(
        db, principal, request, {grant.child_id for _, grant, _, _ in raw_rows}
    )
    raw_rows = _fetch_teacher_rows(db, teacher_id=teacher_id, class_id=class_id, activity=activity)

    # Only non-cancelled assignments for currently authorized learners count toward coverage.
    eligible_rows: list[tuple[PracticeAssignment, CareTeamGrant, Child, str | None]] = []
    for row in raw_rows:
        assignment, grant, _, _ = row
        if assignment.cancelled_at is not None:
            continue
        if grant.child_id not in allowed_children:
            continue
        effective_date = assignment.due_date or assignment.created_at.date()
        if date_from is not None and effective_date < date_from:
            continue
        if date_to is not None and effective_date > date_to:
            continue
        eligible_rows.append(row)

    if not eligible_rows:
        return PracticeCoverageOut(
            assigned_total=0,
            completed_total=0,
            pending_total=0,
            past_due_total=0,
            by_game=[],
            follow_ups=[],
        )

    assignment_ids = [assignment.id for assignment, _, _, _ in eligible_rows]
    completed = _completed_map(db, assignment_ids)
    today = datetime.now(UTC).date()

    assigned_total = 0
    completed_total = 0
    pending_total = 0
    past_due_total = 0
    per_game: dict[str, list[int]] = defaultdict(lambda: [0, 0, 0])
    follow_ups: list[CoverageFollowUpOut] = []

    for assignment, grant, child, class_name in eligible_rows:
        assigned_total += 1
        counts = per_game[assignment.activity]
        counts[0] += 1
        if assignment.id in completed:
            completed_total += 1
            counts[1] += 1
        else:
            pending_total += 1
            counts[2] += 1
            is_past_due = assignment.due_date is not None and assignment.due_date < today
            if is_past_due:
                past_due_total += 1
            follow_ups.append(
                CoverageFollowUpOut(
                    assignment_id=assignment.id,
                    child_id=grant.child_id,
                    child_name=child.name,
                    class_id=assignment.class_id,
                    class_name=class_name,
                    activity=assignment.activity,
                    due_date=assignment.due_date,
                    is_past_due=is_past_due,
                    created_at=assignment.created_at,
                )
            )

    by_game = [
        GameCoverageOut(
            activity=act,
            assigned_count=counts[0],
            completed_count=counts[1],
            pending_count=counts[2],
        )
        for act, counts in sorted(per_game.items())
    ]
    follow_ups.sort(
        key=lambda f: (
            not f.is_past_due,
            f.due_date is None,
            f.due_date or date.max,
            -f.created_at.timestamp(),
        )
    )
    return PracticeCoverageOut(
        assigned_total=assigned_total,
        completed_total=completed_total,
        pending_total=pending_total,
        past_due_total=past_due_total,
        by_game=by_game,
        follow_ups=follow_ups,
    )
