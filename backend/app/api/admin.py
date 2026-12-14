import re
from datetime import UTC, datetime
from typing import cast
from uuid import UUID

from fastapi import APIRouter, Depends, HTTPException, Query
from sqlalchemy import and_, func, or_, select, update
from sqlalchemy.orm import Session, aliased
from sqlalchemy.sql.elements import ColumnElement

from app.auth import refresh
from app.auth.access import Principal
from app.auth.admin import lock_admin_accounts
from app.auth.deps import require_roles
from app.db import get_db
from app.models import AdminAction, OtpCode, User
from app.models.auth import STAFF_ROLES
from app.schemas.admin import (
    ReviewWorkspaceOut,
    StaffDeactivateIn,
    StaffDetailOut,
    StaffPage,
    StaffRole,
    StaffStatus,
    StaffSummary,
    UserDirectoryItem,
    UserDirectoryPage,
)
from app.schemas.auth import StaffAuditOut
from app.staff_history import lifecycle

router = APIRouter(tags=["admin"])
admin_only = require_roles("admin")


history = lifecycle.c
actor = aliased(User)
accounts = (
    select(User, history.at, history.admin_id, history.reason, actor.name)
    .outerjoin(lifecycle, and_(history.target_id == User.id, history.action == "staff_deactivated"))
    .outerjoin(actor, actor.id == history.admin_id)
)


def _account(
    principal: Principal,
    user: User,
    at: datetime | None,
    admin_id: UUID | None,
    reason: str | None,
    actor_name: str | None,
) -> UserDirectoryItem:
    return UserDirectoryItem(
        id=user.id,
        name=user.name,
        phone=user.phone,
        role=cast(StaffRole, user.role),
        is_active=user.is_active,
        created_at=user.created_at,
        deactivated_at=at,
        can_deactivate=user.is_active and user.id != principal.user_id,
        deactivated_by=admin_id,
        deactivation_reason=reason,
        deactivated_reason=reason,
        deactivated_by_name=actor_name,
    )


def _detail(db: Session, staff_id: UUID, principal: Principal) -> UserDirectoryItem:
    row = db.execute(accounts.where(User.id == staff_id, User.role.in_(STAFF_ROLES))).one_or_none()
    if row is None:
        raise HTTPException(status_code=404, detail="staff account not found")
    return _account(principal, *row)


@router.get("/users/{user_id}/audit", dependencies=[Depends(admin_only)])
def staff_audit(
    user_id: UUID, limit: int = Query(default=50, ge=1, le=100), db: Session = Depends(get_db)
) -> list[StaffAuditOut]:
    if not db.scalar(select(User.id).where(User.id == user_id, User.role.in_(STAFF_ROLES))):
        raise HTTPException(status_code=404, detail="staff account not found")
    rows = db.execute(
        select(lifecycle, User.name)
        .outerjoin(User, User.id == history.admin_id)
        .where(history.target_id == user_id)
        .order_by(history.at.desc(), history.id)
        .limit(limit)
    ).mappings()
    return [
        StaffAuditOut(
            id=r["id"],
            target_user_id=user_id,
            actor_user_id=r["admin_id"],
            actor_name=r["name"],
            action="created" if r["action"] == "staff_created" else "deactivated",
            reason=r["reason"],
            created_at=r["at"],
            previous_status=r["previous_status"],
            new_status=r["new_status"],
        )
        for r in rows
    ]


@router.get("/users")
def users(
    principal: Principal = Depends(admin_only),
    db: Session = Depends(get_db),
    role: StaffRole | None = None,
    is_active: bool | None = None,
    offset: int = Query(default=0, ge=0),
    limit: int = Query(default=20, ge=1, le=100),
) -> UserDirectoryPage:
    status: StaffStatus | None = (
        None if is_active is None else ("active" if is_active else "deactivated")
    )
    return _directory(principal, db, "", role, status, offset, limit, active_first=True)


@router.get("/admin/staff")
def staff_directory(
    principal: Principal = Depends(admin_only),
    db: Session = Depends(get_db),
    search: str = Query(default="", max_length=200),
    role: StaffRole | None = None,
    status: StaffStatus | None = None,
    offset: int = Query(default=0, ge=0),
    limit: int = Query(default=25, ge=1, le=100),
) -> StaffPage:
    page = _directory(principal, db, search, role, status, offset, limit)
    return StaffPage.model_validate(page.model_dump())


def _directory(
    principal: Principal,
    db: Session,
    search: str,
    role: StaffRole | None,
    status: StaffStatus | None,
    offset: int,
    limit: int,
    *,
    active_first: bool = False,
) -> UserDirectoryPage:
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
        accounts.where(*filters)
        .order_by(
            *([User.is_active.desc()] if active_first else []), User.created_at.desc(), User.id
        )
        .offset(offset)
        .limit(limit)
    )
    return UserDirectoryPage(
        items=[_account(principal, *row) for row in rows],
        has_more=offset + limit < total,
        total=total,
        offset=offset,
        limit=limit,
    )


@router.get("/admin/staff/summary", dependencies=[Depends(admin_only)])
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


@router.get("/admin/staff/{staff_id}")
def staff_detail(
    staff_id: UUID, principal: Principal = Depends(admin_only), db: Session = Depends(get_db)
) -> StaffDetailOut:
    return _detail(db, staff_id, principal)


@router.post("/admin/staff/{staff_id}/deactivate")
def deactivate_staff(
    staff_id: UUID,
    body: StaffDeactivateIn,
    principal: Principal = Depends(admin_only),
    db: Session = Depends(get_db),
) -> StaffDetailOut:
    return _deactivate(staff_id, body, principal, db)


@router.post("/users/{staff_id}/deactivate")
def deactivate_user(
    staff_id: UUID,
    body: StaffDeactivateIn,
    principal: Principal = Depends(admin_only),
    db: Session = Depends(get_db),
) -> UserDirectoryItem:
    return _deactivate(staff_id, body, principal, db, legacy=True)


def _deactivate(
    staff_id: UUID,
    body: StaffDeactivateIn,
    principal: Principal,
    db: Session,
    *,
    legacy: bool = False,
) -> UserDirectoryItem:
    target = lock_admin_accounts(db, principal, staff_id).get(staff_id)
    if legacy and target and target.role not in STAFF_ROLES:
        raise HTTPException(status_code=422, detail="only staff accounts can be deactivated here")
    if target is None or target.role not in STAFF_ROLES:
        raise HTTPException(status_code=404, detail="staff account not found")
    if legacy and not target.is_active:
        raise HTTPException(status_code=409, detail="staff account is already deactivated")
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
        db.execute(
            update(OtpCode)
            .where(OtpCode.phone == target.phone, OtpCode.used_at.is_(None))
            .values(used_at=datetime.now(UTC))
        )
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


@router.get("/admin/reviews/queues", dependencies=[Depends(admin_only)])
def review_workspace() -> ReviewWorkspaceOut:
    # The owner has not specified which child fields may appear in the F04 workspace.
    return ReviewWorkspaceOut(queues=[])
