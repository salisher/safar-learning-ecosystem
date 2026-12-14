import re
from typing import cast
from uuid import UUID

from fastapi import APIRouter, Depends, HTTPException, Query
from sqlalchemy import and_, func, or_, select
from sqlalchemy.orm import Session
from sqlalchemy.sql.elements import ColumnElement

from app.auth import refresh
from app.auth.access import Principal
from app.auth.admin import lock_admin_accounts
from app.auth.deps import require_roles
from app.db import get_db
from app.models import AdminAction, User
from app.models.auth import STAFF_ROLES
from app.schemas.admin import (
    ReviewWorkspaceOut,
    StaffDeactivateIn,
    StaffDetailOut,
    StaffOut,
    StaffPage,
    StaffRole,
    StaffStatus,
    StaffSummary,
)

router = APIRouter(prefix="/admin", tags=["admin"])
admin_only = require_roles("admin")


def _staff_fields(user: User, action: AdminAction | None, principal: Principal) -> StaffOut:
    return StaffOut(
        id=user.id,
        name=user.name,
        phone=user.phone,
        role=cast(StaffRole, user.role),
        is_active=user.is_active,
        created_at=user.created_at,
        deactivated_at=action.at if action else None,
        can_deactivate=user.is_active and user.id != principal.user_id,
    )


def _detail(db: Session, staff_id: UUID, principal: Principal) -> StaffDetailOut:
    row = db.execute(
        select(User, AdminAction)
        .outerjoin(AdminAction, _deactivation_join())
        .where(User.id == staff_id, User.role.in_(STAFF_ROLES))
    ).one_or_none()
    if row is None:
        raise HTTPException(status_code=404, detail="staff account not found")
    user, action = row
    return StaffDetailOut(
        **_staff_fields(user, action, principal).model_dump(),
        deactivated_by=action.admin_id if action else None,
        deactivation_reason=action.reason if action else None,
    )


def _deactivation_join() -> ColumnElement[bool]:
    return and_(AdminAction.target_id == User.id, AdminAction.action == "staff_deactivated")


@router.get("/staff")
def staff_directory(
    principal: Principal = Depends(admin_only),
    db: Session = Depends(get_db),
    search: str = Query(default="", max_length=200),
    role: StaffRole | None = None,
    status: StaffStatus | None = None,
    offset: int = Query(default=0, ge=0),
    limit: int = Query(default=25, ge=1, le=100),
) -> StaffPage:
    filters: list[ColumnElement[bool]] = [User.role.in_(STAFF_ROLES)]
    if role is not None:
        filters.append(User.role == role)
    if status is not None:
        filters.append(User.is_active.is_(status == "active"))
    term = search.strip()
    if term:
        phone_term = term
        if re.fullmatch(r"[+0-9()\s-]+", term) and any(ch.isdigit() for ch in term):
            phone_term = re.sub(r"[^0-9]", "", term)
            if phone_term.startswith("03"):
                phone_term = "92" + phone_term[1:]
        filters.append(
            or_(
                User.name.icontains(term, autoescape=True),
                User.phone.contains(phone_term, autoescape=True),
            )
        )
    total = db.scalar(select(func.count()).select_from(User).where(*filters)) or 0
    rows = db.execute(
        select(User, AdminAction)
        .outerjoin(AdminAction, _deactivation_join())
        .where(*filters)
        .order_by(User.created_at.desc(), User.id)
        .offset(offset)
        .limit(limit)
    )
    return StaffPage(
        items=[_staff_fields(u, a, principal) for u, a in rows],
        total=total,
        offset=offset,
        limit=limit,
    )


@router.get("/staff/summary", dependencies=[Depends(admin_only)])
def staff_summary(db: Session = Depends(get_db)) -> StaffSummary:
    total, active, teachers, therapists = db.execute(
        select(
            func.count(),
            func.count().filter(User.is_active),
            func.count().filter(User.role == "teacher"),
            func.count().filter(User.role == "therapist"),
        )
        .select_from(User)
        .where(User.role.in_(STAFF_ROLES))
    ).one()
    return StaffSummary(
        total=total,
        active=active,
        teachers=teachers,
        therapists=therapists,
        deactivated=total - active,
    )


@router.get("/staff/{staff_id}")
def staff_detail(
    staff_id: UUID, principal: Principal = Depends(admin_only), db: Session = Depends(get_db)
) -> StaffDetailOut:
    return _detail(db, staff_id, principal)


@router.post("/staff/{staff_id}/deactivate")
def deactivate_staff(
    staff_id: UUID,
    body: StaffDeactivateIn,
    principal: Principal = Depends(admin_only),
    db: Session = Depends(get_db),
) -> StaffDetailOut:
    target = lock_admin_accounts(db, principal, staff_id).get(staff_id)
    if target is None or target.role not in STAFF_ROLES:
        raise HTTPException(status_code=404, detail="staff account not found")
    if target.is_active:
        assert principal.user_id is not None
        if target.role == "admin" and not db.scalar(
            select(User.id)
            .where(User.role == "admin", User.is_active, User.id != staff_id)
            .limit(1)
        ):
            raise HTTPException(
                status_code=409, detail="cannot deactivate the last active administrator"
            )
        if target.id == principal.user_id:
            raise HTTPException(status_code=409, detail="cannot deactivate your own account")
        target.is_active = False
        refresh.revoke_all(db, target.id)
        db.add(
            AdminAction(
                admin_id=principal.user_id,
                target_id=target.id,
                action="staff_deactivated",
                previous_status="active",
                new_status="deactivated",
                reason=body.reason,
            )
        )
        db.flush()
    result = _detail(db, staff_id, principal)
    db.commit()
    return result


@router.get("/reviews/queues", dependencies=[Depends(admin_only)])
def review_workspace() -> ReviewWorkspaceOut:
    # The owner has not specified which child fields may appear in the F04 workspace.
    return ReviewWorkspaceOut(queues=[])
