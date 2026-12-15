"""Account locks for privileged changes, including deactivation of another admin."""

from uuid import UUID

from fastapi import HTTPException
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.auth.access import Principal
from app.models import User


def lock_admin_accounts(
    db: Session, principal: Principal, target_id: UUID | None = None
) -> dict[UUID, User]:
    # A pair of admins acting on each other must take the same locks in the same order.
    # Re-read the actor after waiting: current_user's earlier snapshot may be stale.
    ids = [principal.user_id, target_id]
    users = {
        user.id: user
        for user in db.scalars(
            select(User)
            .where(User.id.in_(ids))
            .order_by(User.id)
            .with_for_update()
            .execution_options(populate_existing=True)
        )
    }
    actor = users.get(principal.user_id) if principal.user_id is not None else None
    if actor is None or not actor.is_active:
        raise HTTPException(status_code=401, detail="account not active")
    if actor.role != "admin":
        raise HTTPException(status_code=403, detail="not allowed for this role")
    return users
