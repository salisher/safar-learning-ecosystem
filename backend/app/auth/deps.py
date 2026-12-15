"""FastAPI dependencies: the current principal from the bearer token, and per-child
access checks that also write the audit log."""

import uuid
from collections.abc import Callable

from fastapi import Depends, HTTPException, Request
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from sqlalchemy.orm import Session

from app.auth.access import Access, Principal, authorize_child
from app.auth.tokens import InvalidToken, read_token
from app.db import get_db
from app.models import User

bearer = HTTPBearer(auto_error=False)


def current_user(
    credentials: HTTPAuthorizationCredentials | None = Depends(bearer),
    db: Session = Depends(get_db),
) -> User:
    if credentials is None:
        raise HTTPException(status_code=401, detail="sign in required")
    try:
        user_id = read_token(credentials.credentials)
    except InvalidToken as exc:
        raise HTTPException(status_code=401, detail="invalid or expired token") from exc
    user = db.get(User, user_id)
    if user is None or not user.is_active:
        raise HTTPException(status_code=401, detail="account not active")
    return user


def current_principal(user: User = Depends(current_user)) -> Principal:
    return Principal(
        role=user.role, user_id=user.id, guardian_id=user.guardian_id, phone=user.phone
    )


def require_roles(*roles: str) -> Callable[..., Principal]:
    def check(principal: Principal = Depends(current_principal)) -> Principal:
        if not principal.is_system and principal.role not in roles:
            raise HTTPException(status_code=403, detail="not allowed for this role")
        return principal

    return check


def child_access(
    access: Access, *, roles: tuple[str, ...] | None = None
) -> Callable[..., Principal]:
    """For routes with {child_id} in the path."""

    def check(
        child_id: uuid.UUID,
        request: Request,
        principal: Principal = Depends(current_principal),
        db: Session = Depends(get_db),
    ) -> Principal:
        authorize_child(db, principal, child_id, access, request, roles=roles)
        return principal

    return check
