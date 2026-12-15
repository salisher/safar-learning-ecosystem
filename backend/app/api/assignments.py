from uuid import UUID

from fastapi import APIRouter, Depends, HTTPException, Request
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.auth.access import Access, Principal, authorize_child, lock_child
from app.auth.deps import current_principal
from app.catalog import get_manifest, list_current_manifests
from app.db import get_db
from app.models import ActivityRun, CareTeamGrant, ChildSession, PracticeAssignment
from app.practice_assignments import active_teacher_grants, assignments_for
from app.schemas.assignments import AssignmentIn, AssignmentOut, RecentActivityOut
from app.schemas.catalog import ActivityManifestOut
from app.week1.recovery import RESUMABLE_VERSIONS

router = APIRouter(tags=["practice assignments"])


def _assignment_role(principal: Principal, *allowed: str) -> None:
    if principal.role not in allowed:
        raise HTTPException(status_code=403, detail="not available for this role")


@router.get("/practice-games", response_model=list[ActivityManifestOut])
def practice_games(
    principal: Principal = Depends(current_principal),
    db: Session = Depends(get_db),
) -> list[ActivityManifestOut]:
    _assignment_role(principal, "teacher")
    return [
        manifest
        for manifest in list_current_manifests(db=db)
        if RESUMABLE_VERSIONS.get(manifest.activity) == manifest.activity_version
    ]


@router.get("/children/{child_id}/assignments", response_model=list[AssignmentOut])
def list_assignments(
    child_id: UUID,
    request: Request,
    principal: Principal = Depends(current_principal),
    db: Session = Depends(get_db),
) -> list[AssignmentOut]:
    authorize_child(db, principal, child_id, Access.VIEW, request, roles=("guardian", "teacher"))
    teacher_id = principal.user_id if principal.role == "teacher" else None
    return assignments_for(db, child_id, teacher_id=teacher_id)


@router.post("/children/{child_id}/assignments", response_model=AssignmentOut, status_code=201)
def assign_game(
    child_id: UUID,
    body: AssignmentIn,
    request: Request,
    principal: Principal = Depends(current_principal),
    db: Session = Depends(get_db),
) -> AssignmentOut:
    authorize_child(db, principal, child_id, Access.PLAY, request, roles=("teacher",))
    lock_child(db, child_id)
    grant = db.scalar(
        select(CareTeamGrant)
        .where(
            CareTeamGrant.id.in_(active_teacher_grants(db, child_id, principal.user_id)),
        )
        .order_by(CareTeamGrant.granted_at.desc())
        .limit(1)
    )
    if grant is None:
        raise HTTPException(status_code=403, detail="teacher sharing is unavailable")
    manifest = get_manifest(body.activity, db=db)
    if manifest is None or RESUMABLE_VERSIONS.get(body.activity) != manifest.activity_version:
        raise HTTPException(
            status_code=422, detail="activity is not available for assigned practice"
        )
    assignment = PracticeAssignment(
        grant_id=grant.id,
        activity=manifest.activity,
        activity_version=manifest.activity_version,
        content_version=manifest.content_version,
        due_date=body.due_date,
    )
    db.add(assignment)
    db.flush()
    result = AssignmentOut(
        id=assignment.id,
        activity=assignment.activity,
        activity_version=assignment.activity_version,
        content_version=assignment.content_version,
        due_date=assignment.due_date,
        status="assigned",
        completed_at=None,
    )
    db.commit()
    return result


@router.get("/children/{child_id}/recent-activities", response_model=list[RecentActivityOut])
def recent_activities(
    child_id: UUID,
    request: Request,
    principal: Principal = Depends(current_principal),
    db: Session = Depends(get_db),
) -> list[RecentActivityOut]:
    authorize_child(db, principal, child_id, Access.MANAGE, request)
    rows = db.execute(
        select(ActivityRun.activity, ActivityRun.ended_at)
        .join(ChildSession, ChildSession.id == ActivityRun.session_id)
        .where(
            ChildSession.child_id == child_id,
            ActivityRun.status == "completed",
            ActivityRun.ended_at.is_not(None),
        )
        .order_by(ActivityRun.ended_at.desc(), ActivityRun.id)
        .limit(10)
    )
    return [
        RecentActivityOut(activity=activity, completed_at=ended)
        for activity, ended in rows
        if ended is not None
    ]
