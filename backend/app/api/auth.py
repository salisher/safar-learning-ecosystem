from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy import func, select
from sqlalchemy.dialects.postgresql import insert
from sqlalchemy.orm import Session

from app.auth import otp, refresh
from app.auth.access import Principal
from app.auth.admin import lock_admin_accounts
from app.auth.deps import current_user, require_roles
from app.auth.tokens import issue_token
from app.config import settings
from app.db import get_db
from app.models import AdminAction, Guardian, User
from app.schemas.auth import (
    OtpRequestOut,
    OtpVerifyIn,
    PhoneIn,
    RefreshIn,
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
    db.execute(select(func.pg_advisory_xact_lock(func.hashtextextended(body.phone, 0))))
    user = db.scalar(select(User).where(User.phone == body.phone).with_for_update())
    if user is not None and not user.is_active:
        # Keep the public acknowledgement indistinguishable from a normal request.
        return OtpRequestOut(sent=True)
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
    db.execute(select(func.pg_advisory_xact_lock(func.hashtextextended(body.phone, 0))))
    lookup = select(User).where(User.phone == body.phone).with_for_update()
    user = db.scalar(lookup)
    if user is not None and not user.is_active:
        raise HTTPException(status_code=401, detail="account not active")
    try:
        otp.verify_code(db, body.phone, body.code)
    except otp.OtpError as exc:
        db.commit()  # keep the attempt count
        raise HTTPException(status_code=401, detail=str(exc)) from exc

    if user is None:
        # Unknown phone = a parent signing up. Staff accounts only come from POST /users.
        # A guardian onboarded before login existed is linked by phone.
        guardian = db.scalar(select(Guardian).where(Guardian.phone == body.phone))
        db.execute(
            insert(User)
            .values(
                role="guardian",
                phone=body.phone,
                name=guardian.name if guardian else None,
                guardian_id=guardian.id if guardian else None,
            )
            .on_conflict_do_nothing(index_elements=[User.phone])
        )
        user = db.scalars(lookup).one()
    if not user.is_active:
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
    lock_admin_accounts(db, principal)
    assert principal.user_id is not None
    user = db.scalar(
        insert(User)
        .values(role=body.role, phone=body.phone, name=body.name)
        .on_conflict_do_nothing(index_elements=[User.phone])
        .returning(User)
    )
    if user is None:
        raise HTTPException(status_code=409, detail="a user with this phone already exists")
    db.add(
        AdminAction(
            admin_id=principal.user_id,
            target_id=user.id,
            action="staff_created",
            new_status="active",
        )
    )
    result = UserOut.model_validate(user)
    db.commit()
    return result
