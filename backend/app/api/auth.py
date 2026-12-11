from datetime import UTC, datetime
from typing import Literal, cast
from uuid import UUID

from fastapi import APIRouter, Depends, HTTPException, Query
from sqlalchemy import ColumnElement, func, select, update
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from app.auth import otp, refresh
from app.auth.access import Principal
from app.auth.deps import current_user, require_roles
from app.auth.tokens import issue_token
from app.config import settings
from app.db import get_db
from app.models import Guardian, OtpCode, StaffAuditEvent, User
from app.models.auth import STAFF_ROLES
from app.schemas.auth import (
    OtpRequestOut,
    OtpVerifyIn,
    PhoneIn,
    RefreshIn,
    StaffAuditOut,
    StaffDeactivateIn,
    StaffDirectoryItemOut,
    StaffDirectoryPageOut,
    StaffUserIn,
    TokenOut,
    UserOut,
)

router = APIRouter(tags=["auth"])


def _tokens(db: Session, user: User) -> TokenOut:
    """A new access + refresh pair for this user. Commits."""
    refresh_token = refresh.issue(db, user.id)
    db.commit()
    return TokenOut(
        access_token=issue_token(user.id),
        refresh_token=refresh_token,
        expires_in=settings.access_token_ttl_seconds,
        user_id=user.id,
        role=user.role,
    )


@router.post("/auth/otp/request", response_model=OtpRequestOut)
def request_otp(body: PhoneIn, db: Session = Depends(get_db)) -> OtpRequestOut:
    try:
        sender = otp.get_sms_sender()
        code = otp.request_code(db, body.phone, sender)
    except otp.TooManyRequests as exc:
        raise HTTPException(status_code=429, detail=str(exc)) from exc
    except otp.OtpError as exc:
        raise HTTPException(status_code=503, detail=str(exc)) from exc
    db.commit()
    # The response is the same whether or not the phone has an account, so this endpoint
    # can't be used to find out who is registered.
    return OtpRequestOut(sent=True, dev_code=code if settings.is_development else None)


@router.post("/auth/otp/verify", response_model=TokenOut)
def verify_otp(body: OtpVerifyIn, db: Session = Depends(get_db)) -> TokenOut:
    try:
        otp.verify_code(db, body.phone, body.code)
    except otp.OtpError as exc:
        db.commit()  # keep the attempt count
        raise HTTPException(status_code=401, detail=str(exc)) from exc

    user = db.scalar(select(User).where(User.phone == body.phone))
    if user is None:
        # Unknown phone = a parent signing up. Staff accounts only come from POST /users.
        # A guardian onboarded before login existed is linked by phone.
        guardian = db.scalar(select(Guardian).where(Guardian.phone == body.phone))
        user = User(
            role="guardian",
            phone=body.phone,
            name=guardian.name if guardian else None,
            guardian_id=guardian.id if guardian else None,
        )
        db.add(user)
    elif not user.is_active:
        db.commit()
        raise HTTPException(status_code=401, detail="account not active")
    db.flush()
    return _tokens(db, user)


@router.post("/auth/refresh", response_model=TokenOut)
def refresh_tokens(body: RefreshIn, db: Session = Depends(get_db)) -> TokenOut:
    try:
        user, new_refresh = refresh.rotate(db, body.refresh_token)
    except refresh.RefreshError as exc:
        db.rollback()
        raise HTTPException(status_code=401, detail="sign in again") from exc
    db.commit()
    return TokenOut(
        access_token=issue_token(user.id),
        refresh_token=new_refresh,
        expires_in=settings.access_token_ttl_seconds,
        user_id=user.id,
        role=user.role,
    )


@router.post("/auth/logout", status_code=204)
def logout(body: RefreshIn, db: Session = Depends(get_db)) -> None:
    """Sign this device out. The access token stays valid until it expires, so the app
    should also forget it."""
    refresh.revoke(db, body.refresh_token)
    db.commit()


@router.get("/auth/me", response_model=UserOut)
def me(user: User = Depends(current_user)) -> UserOut:
    return UserOut.model_validate(user)


def _staff_role_literal(role: str) -> Literal["teacher", "therapist", "admin"]:
    return cast(Literal["teacher", "therapist", "admin"], role)


def _staff_action_literal(action: str) -> Literal["created", "deactivated"]:
    return cast(Literal["created", "deactivated"], action)


def _latest_deactivations(
    db: Session, user_ids: list[UUID]
) -> dict[UUID, tuple[StaffAuditEvent, str | None]]:
    if not user_ids:
        return {}
    rows = db.execute(
        select(StaffAuditEvent, User.name)
        .outerjoin(User, User.id == StaffAuditEvent.actor_user_id)
        .where(
            StaffAuditEvent.target_user_id.in_(user_ids),
            StaffAuditEvent.action == "deactivated",
        )
        .order_by(StaffAuditEvent.created_at.desc(), StaffAuditEvent.id)
    ).all()
    latest: dict[UUID, tuple[StaffAuditEvent, str | None]] = {}
    for event, actor_name in rows:
        latest.setdefault(event.target_user_id, (event, actor_name))
    return latest


def _to_staff_item(
    user: User, deactivation: tuple[StaffAuditEvent, str | None] | None
) -> StaffDirectoryItemOut:
    event, actor_name = deactivation if deactivation is not None else (None, None)
    return StaffDirectoryItemOut(
        id=user.id,
        role=_staff_role_literal(user.role),
        phone=user.phone,
        name=user.name,
        is_active=user.is_active,
        created_at=user.created_at,
        deactivated_at=event.created_at if event is not None and not user.is_active else None,
        deactivated_by=event.actor_user_id if event is not None and not user.is_active else None,
        deactivated_by_name=actor_name if event is not None and not user.is_active else None,
        deactivated_reason=event.reason if event is not None and not user.is_active else None,
    )


@router.get("/users", response_model=StaffDirectoryPageOut)
def list_staff_users(
    role: Literal["teacher", "therapist", "admin"] | None = None,
    is_active: bool | None = None,
    limit: int = Query(default=20, ge=1, le=100),
    offset: int = Query(default=0, ge=0),
    _principal: Principal = Depends(require_roles("admin")),
    db: Session = Depends(get_db),
) -> StaffDirectoryPageOut:
    """Paginated admin-only directory of staff accounts (never lists guardian accounts)."""
    filters: list[ColumnElement[bool]] = [User.role.in_(STAFF_ROLES)]
    if role is not None:
        filters.append(User.role == role)
    if is_active is not None:
        filters.append(User.is_active.is_(is_active))

    total = db.scalar(select(func.count()).select_from(User).where(*filters)) or 0
    users = list(
        db.scalars(
            select(User)
            .where(*filters)
            .order_by(User.is_active.desc(), User.created_at.desc(), User.id)
            .offset(offset)
            .limit(limit)
        ).all()
    )
    deactivations = _latest_deactivations(db, [u.id for u in users if not u.is_active])
    return StaffDirectoryPageOut(
        items=[_to_staff_item(u, deactivations.get(u.id)) for u in users],
        total=total,
        limit=limit,
        offset=offset,
        has_more=offset + len(users) < total,
    )


@router.post(
    "/users",
    response_model=UserOut,
    status_code=201,
)
def create_staff_user(
    body: StaffUserIn,
    principal: Principal = Depends(require_roles("admin")),
    db: Session = Depends(get_db),
) -> UserOut:
    if db.scalar(select(User).where(User.phone == body.phone)) is not None:
        raise HTTPException(status_code=409, detail="a user with this phone already exists")
    user = User(role=body.role, phone=body.phone, name=body.name)
    db.add(user)
    try:
        db.flush()
    except IntegrityError as exc:
        db.rollback()
        raise HTTPException(
            status_code=409, detail="a user with this phone already exists"
        ) from exc
    db.add(
        StaffAuditEvent(
            target_user_id=user.id,
            actor_user_id=principal.user_id,
            action="created",
            reason=None,
        )
    )
    db.commit()
    db.refresh(user)
    return UserOut.model_validate(user)


@router.post("/users/{user_id}/deactivate", response_model=StaffDirectoryItemOut)
def deactivate_staff_user(
    user_id: UUID,
    body: StaffDeactivateIn,
    principal: Principal = Depends(require_roles("admin")),
    db: Session = Depends(get_db),
) -> StaffDirectoryItemOut:
    """Deactivate a staff account with an audited actor + reason and immediately revoke
    all active refresh tokens and pending OTP codes."""
    target = db.scalar(select(User).where(User.id == user_id).with_for_update())
    if target is None:
        raise HTTPException(status_code=404, detail="staff account not found")
    if target.role not in STAFF_ROLES:
        raise HTTPException(status_code=422, detail="only staff accounts can be deactivated here")
    if principal.user_id is not None and target.id == principal.user_id:
        raise HTTPException(status_code=409, detail="you cannot deactivate your own account")
    if not target.is_active:
        raise HTTPException(status_code=409, detail="staff account is already deactivated")
    if target.role == "admin":
        other_admins = (
            db.scalar(
                select(func.count())
                .select_from(User)
                .where(User.role == "admin", User.is_active.is_(True), User.id != target.id)
            )
            or 0
        )
        if other_admins == 0:
            raise HTTPException(
                status_code=409, detail="cannot deactivate the last active administrator"
            )

    now = datetime.now(UTC)
    target.is_active = False
    refresh.revoke_all(db, target.id)
    db.execute(
        update(OtpCode)
        .where(OtpCode.phone == target.phone, OtpCode.used_at.is_(None))
        .values(used_at=now)
    )
    audit = StaffAuditEvent(
        target_user_id=target.id,
        actor_user_id=principal.user_id,
        action="deactivated",
        reason=body.reason,
    )
    db.add(audit)
    db.flush()
    actor_name = (
        db.scalar(select(User.name).where(User.id == principal.user_id))
        if principal.user_id is not None
        else None
    )
    db.commit()
    db.refresh(target)
    db.refresh(audit)
    return _to_staff_item(target, (audit, actor_name))


@router.get("/users/{user_id}/audit", response_model=list[StaffAuditOut])
def staff_user_audit(
    user_id: UUID,
    limit: int = Query(default=50, ge=1, le=100),
    _principal: Principal = Depends(require_roles("admin")),
    db: Session = Depends(get_db),
) -> list[StaffAuditOut]:
    """Admin-only lifecycle audit trail for a staff account."""
    target = db.get(User, user_id)
    if target is None or target.role not in STAFF_ROLES:
        raise HTTPException(status_code=404, detail="staff account not found")
    rows = db.execute(
        select(StaffAuditEvent, User.name)
        .outerjoin(User, User.id == StaffAuditEvent.actor_user_id)
        .where(StaffAuditEvent.target_user_id == user_id)
        .order_by(StaffAuditEvent.created_at.desc(), StaffAuditEvent.id)
        .limit(limit)
    ).all()
    return [
        StaffAuditOut(
            id=event.id,
            target_user_id=event.target_user_id,
            actor_user_id=event.actor_user_id,
            actor_name=actor_name,
            action=_staff_action_literal(event.action),
            reason=event.reason,
            created_at=event.created_at,
        )
        for event, actor_name in rows
    ]
