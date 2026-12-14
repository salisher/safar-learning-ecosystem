from datetime import UTC, date, datetime
from uuid import UUID

from fastapi import APIRouter, Depends, HTTPException, Request, Response
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.auth.access import Access, Principal, authorize_child, check_child_access, lock_child
from app.auth.deps import current_principal
from app.catalog import get_manifest
from app.db import get_db
from app.models import (
    ActivityRun,
    CareTeamGrant,
    Child,
    PracticeAssignment,
    PracticeAssignmentEvent,
    TeacherClass,
    TeacherClassMember,
)
from app.onboarding.age import age_band
from app.practice_assignments import active_teacher_grants, assignments_for
from app.schemas.assignments import AssignmentOut
from app.schemas.classes import (
    ClassAssignmentBatchOut,
    ClassAssignmentIn,
    ClassAssignmentItemOut,
    ClassCreateIn,
    ClassDetailOut,
    ClassMemberIn,
    ClassMemberOut,
    ClassSummaryOut,
)
from app.start_requests import IdempotencyKey
from app.week1.recovery import RESUMABLE_VERSIONS

router = APIRouter(tags=["classes"])


def _require_teacher(principal: Principal) -> UUID:
    if principal.role != "teacher" or principal.user_id is None:
        raise HTTPException(status_code=403, detail="not available for this role")
    return principal.user_id


def _owned_class(db: Session, class_id: UUID, teacher_id: UUID) -> TeacherClass:
    cls = db.get(TeacherClass, class_id)
    if cls is None or cls.teacher_id != teacher_id:
        raise HTTPException(status_code=404, detail="class not found")
    return cls


def _active_grant_for(db: Session, child_id: UUID, teacher_id: UUID) -> CareTeamGrant | None:
    return db.scalar(
        select(CareTeamGrant)
        .where(CareTeamGrant.id.in_(active_teacher_grants(db, child_id, teacher_id)))
        .order_by(CareTeamGrant.granted_at.desc())
        .limit(1)
    )


def _member_out(
    db: Session,
    member: TeacherClassMember,
    principal: Principal,
    teacher_id: UUID,
    request: Request,
) -> ClassMemberOut:
    member_id, child_id = member.id, member.child_id
    allowed = check_child_access(db, principal, child_id, Access.VIEW, request)
    if not allowed:
        return ClassMemberOut(
            id=member_id,
            access_available=False,
            unavailable_reason="access_unavailable",
        )
    child = db.get(Child, child_id)
    if child is None:
        return ClassMemberOut(
            id=member_id,
            access_available=False,
            unavailable_reason="access_unavailable",
        )
    return ClassMemberOut(
        id=member_id,
        access_available=True,
        child_id=child.id,
        child_name=child.name,
        age_band=age_band(child.date_of_birth, datetime.now(UTC).date()),
        avatar=child.avatar,
        assignments=assignments_for(db, child.id, teacher_id=teacher_id),
    )


@router.get("/classes", response_model=list[ClassSummaryOut])
def list_classes(
    request: Request,
    principal: Principal = Depends(current_principal),
    db: Session = Depends(get_db),
) -> list[ClassSummaryOut]:
    teacher_id = _require_teacher(principal)
    classes = db.scalars(
        select(TeacherClass)
        .where(TeacherClass.teacher_id == teacher_id)
        .order_by(TeacherClass.created_at.desc(), TeacherClass.id)
    ).all()
    summaries: list[ClassSummaryOut] = []
    for cls in classes:
        member_child_ids = db.scalars(
            select(TeacherClassMember.child_id).where(TeacherClassMember.class_id == cls.id)
        ).all()
        eligible = 0
        unavailable = 0
        for child_id in member_child_ids:
            if check_child_access(db, principal, child_id, Access.VIEW, request):
                eligible += 1
            else:
                unavailable += 1
        summaries.append(
            ClassSummaryOut(
                id=cls.id,
                name=cls.name,
                created_at=cls.created_at,
                eligible_count=eligible,
                unavailable_count=unavailable,
            )
        )
    return summaries


@router.post("/classes", response_model=ClassSummaryOut, status_code=201)
def create_class(
    body: ClassCreateIn,
    principal: Principal = Depends(current_principal),
    db: Session = Depends(get_db),
) -> ClassSummaryOut:
    teacher_id = _require_teacher(principal)
    cls = TeacherClass(teacher_id=teacher_id, name=body.name)
    db.add(cls)
    db.commit()
    db.refresh(cls)
    return ClassSummaryOut(
        id=cls.id,
        name=cls.name,
        created_at=cls.created_at,
        eligible_count=0,
        unavailable_count=0,
    )


@router.get("/classes/{class_id}", response_model=ClassDetailOut)
def get_class_detail(
    class_id: UUID,
    request: Request,
    principal: Principal = Depends(current_principal),
    db: Session = Depends(get_db),
) -> ClassDetailOut:
    teacher_id = _require_teacher(principal)
    cls = _owned_class(db, class_id, teacher_id)
    members = db.scalars(
        select(TeacherClassMember)
        .where(TeacherClassMember.class_id == cls.id)
        .order_by(TeacherClassMember.added_at, TeacherClassMember.id)
    ).all()
    return ClassDetailOut(
        id=cls.id,
        name=cls.name,
        created_at=cls.created_at,
        members=[_member_out(db, m, principal, teacher_id, request) for m in members],
    )


@router.post("/classes/{class_id}/members", response_model=ClassMemberOut, status_code=201)
def add_class_member(
    class_id: UUID,
    body: ClassMemberIn,
    request: Request,
    principal: Principal = Depends(current_principal),
    db: Session = Depends(get_db),
) -> ClassMemberOut:
    teacher_id = _require_teacher(principal)
    cls = _owned_class(db, class_id, teacher_id)
    authorize_child(db, principal, body.child_id, Access.PLAY, request, roles=("teacher",))
    if _active_grant_for(db, body.child_id, teacher_id) is None:
        raise HTTPException(status_code=403, detail="teacher sharing is unavailable")
    existing = db.scalar(
        select(TeacherClassMember).where(
            TeacherClassMember.class_id == cls.id,
            TeacherClassMember.child_id == body.child_id,
        )
    )
    if existing is None:
        existing = TeacherClassMember(class_id=cls.id, child_id=body.child_id)
        db.add(existing)
        db.commit()
        db.refresh(existing)
    return _member_out(db, existing, principal, teacher_id, request)


@router.delete("/classes/{class_id}/members/{member_id}", status_code=204)
def remove_class_member(
    class_id: UUID,
    member_id: UUID,
    principal: Principal = Depends(current_principal),
    db: Session = Depends(get_db),
) -> Response:
    teacher_id = _require_teacher(principal)
    cls = _owned_class(db, class_id, teacher_id)
    member = db.get(TeacherClassMember, member_id)
    if member is None or member.class_id != cls.id:
        raise HTTPException(status_code=404, detail="class member not found")
    db.delete(member)
    db.commit()
    return Response(status_code=204)


@router.post(
    "/classes/{class_id}/assignments",
    response_model=ClassAssignmentBatchOut,
    status_code=201,
    responses={409: {"description": "Idempotency-Key conflict"}},
)
def assign_game_to_class(
    class_id: UUID,
    body: ClassAssignmentIn,
    request: Request,
    principal: Principal = Depends(current_principal),
    db: Session = Depends(get_db),
    idempotency_key: IdempotencyKey = None,
) -> ClassAssignmentBatchOut:
    teacher_id = _require_teacher(principal)
    cls = _owned_class(db, class_id, teacher_id)

    manifest = get_manifest(body.activity, db=db)
    if manifest is None or RESUMABLE_VERSIONS.get(body.activity) != manifest.activity_version:
        raise HTTPException(
            status_code=422, detail="activity is not available for assigned practice"
        )

    roster_child_ids = set(
        db.scalars(
            select(TeacherClassMember.child_id).where(TeacherClassMember.class_id == cls.id)
        ).all()
    )
    if any(cid not in roster_child_ids for cid in body.child_ids):
        raise HTTPException(status_code=422, detail="selected learner is not in this class")

    # Check active per-child access and teacher-sharing consent for every selected learner.
    for child_id in sorted(body.child_ids):
        authorize_child(db, principal, child_id, Access.PLAY, request, roles=("teacher",))

    # Serialize per-child grant checks in deterministic UUID order to avoid races/deadlocks.
    grants: dict[UUID, CareTeamGrant] = {}
    for child_id in sorted(body.child_ids):
        lock_child(db, child_id)
        grant = _active_grant_for(db, child_id, teacher_id)
        if grant is None:
            raise HTTPException(status_code=403, detail="teacher sharing is unavailable")
        grants[child_id] = grant

    if idempotency_key is not None:
        existing_rows = db.execute(
            select(PracticeAssignment, CareTeamGrant.child_id, ActivityRun.ended_at)
            .join(CareTeamGrant, CareTeamGrant.id == PracticeAssignment.grant_id)
            .outerjoin(
                ActivityRun,
                (ActivityRun.assignment_id == PracticeAssignment.id)
                & (ActivityRun.status == "completed"),
            )
            .where(
                PracticeAssignment.class_id == cls.id,
                PracticeAssignment.batch_key == idempotency_key,
            )
            .order_by(PracticeAssignment.created_at, PracticeAssignment.id)
        ).all()
        if existing_rows:
            existing_children = {cid for _, cid, _ in existing_rows}
            existing_activities = {item.activity for item, _, _ in existing_rows}
            # Calendar changes do not change the original idempotency payload.
            # Preserve an originally empty due date, even after multiple edits.
            event = PracticeAssignmentEvent
            changes = db.execute(
                select(event.assignment_id, event.previous_due_date)
                .where(event.assignment_id.in_([item.id for item, _, _ in existing_rows]))
                .order_by(event.created_at, event.id)
            )
            original: dict[UUID, date | None] = {}
            for assignment_id, previous_due in changes:
                original.setdefault(assignment_id, previous_due)
            existing_dues = {original.get(item.id, item.due_date) for item, _, _ in existing_rows}
            if any(
                item.grant_id != grants[cid].id for item, cid, _ in existing_rows if cid in grants
            ):
                raise HTTPException(
                    status_code=403, detail="original teacher grant no longer active"
                )
            if (
                existing_children != set(body.child_ids)
                or existing_activities != {manifest.activity}
                or existing_dues != {body.due_date}
            ):
                raise HTTPException(
                    status_code=409,
                    detail="Idempotency-Key already used with a different class assignment",
                )
            return ClassAssignmentBatchOut(
                class_id=cls.id,
                activity=manifest.activity,
                created_count=0,
                replayed=True,
                assignments=[
                    ClassAssignmentItemOut(
                        child_id=cid,
                        assignment=AssignmentOut(
                            id=item.id,
                            activity=item.activity,
                            activity_version=item.activity_version,
                            content_version=item.content_version,
                            due_date=item.due_date,
                            status=(
                                "cancelled"
                                if item.cancelled_at
                                else ("assigned" if ended is None else "completed")
                            ),
                            completed_at=ended,
                        ),
                    )
                    for item, cid, ended in existing_rows
                ],
            )

    created_items: list[tuple[UUID, PracticeAssignment]] = []
    for child_id in body.child_ids:
        assignment = PracticeAssignment(
            grant_id=grants[child_id].id,
            class_id=cls.id,
            batch_key=idempotency_key,
            activity=manifest.activity,
            activity_version=manifest.activity_version,
            content_version=manifest.content_version,
            due_date=body.due_date,
        )
        db.add(assignment)
        created_items.append((child_id, assignment))
    db.flush()
    items_out = [
        ClassAssignmentItemOut(
            child_id=child_id,
            assignment=AssignmentOut(
                id=assignment.id,
                activity=assignment.activity,
                activity_version=assignment.activity_version,
                content_version=assignment.content_version,
                due_date=assignment.due_date,
                status="assigned",
                completed_at=None,
            ),
        )
        for child_id, assignment in created_items
    ]
    db.commit()
    return ClassAssignmentBatchOut(
        class_id=cls.id,
        activity=manifest.activity,
        created_count=len(items_out),
        replayed=False,
        assignments=items_out,
    )
