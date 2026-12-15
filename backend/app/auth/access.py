"""Who may do what with which child, and the audit log of every attempt (D6, 2026-10-05).

Access levels:
- view: read profile, plan, today, support signals
- play: run sessions, activities, events and media uploads (the child playing)
- manage: edit onboarding answers, consent, the care team; read the access log
- clinical: override a plan, review support signals (rule #8 human actions)

| role      | to which children                                       | levels              |
|-----------|---------------------------------------------------------|---------------------|
| guardian  | their own                                               | view, play, manage  |
| teacher   | granted by the guardian, while consent.teacher_share    | view, play          |
| therapist | granted by the guardian (or admin)                      | view, clinical      |
| admin     | all (the owner's safety team)                           | view, clinical      |
| system    | all; internal code only, never issued a token           | everything          |
"""

import uuid
from dataclasses import dataclass
from enum import StrEnum

from fastapi import HTTPException, Request
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.models import AccessLog, CareTeamGrant, Child, Consent


class Access(StrEnum):
    VIEW = "view"
    PLAY = "play"
    MANAGE = "manage"
    CLINICAL = "clinical"


ROLE_LEVELS: dict[str, frozenset[Access]] = {
    "guardian": frozenset({Access.VIEW, Access.PLAY, Access.MANAGE}),
    "teacher": frozenset({Access.VIEW, Access.PLAY}),
    "therapist": frozenset({Access.VIEW, Access.CLINICAL}),
    "admin": frozenset({Access.VIEW, Access.CLINICAL}),
    "system": frozenset(Access),
}


@dataclass(frozen=True)
class Principal:
    role: str
    user_id: uuid.UUID | None = None
    guardian_id: uuid.UUID | None = None
    phone: str | None = None

    @property
    def is_system(self) -> bool:
        return self.role == "system"


SYSTEM = Principal(role="system")


def _has_relationship(db: Session, principal: Principal, child: Child) -> bool:
    if principal.role in ("admin", "system"):
        return True
    if principal.role == "guardian":
        return principal.guardian_id is not None and child.guardian_id == principal.guardian_id
    grant = db.scalar(
        select(CareTeamGrant).where(
            CareTeamGrant.child_id == child.id,
            CareTeamGrant.user_id == principal.user_id,
            CareTeamGrant.role == principal.role,
            CareTeamGrant.revoked_at.is_(None),
        )
    )
    if grant is None:
        return False
    if principal.role == "teacher":
        return teacher_share_allowed(db, child.id)
    return True


def lock_child(db: Session, child_id: uuid.UUID) -> None:
    db.execute(select(Child.id).where(Child.id == child_id).with_for_update(key_share=True))


def teacher_share_allowed(db: Session, child_id: uuid.UUID) -> bool:
    consent = db.scalar(
        select(Consent)
        .where(Consent.child_id == child_id, Consent.revoked_at.is_(None))
        .order_by(Consent.granted_at.desc())
    )
    return consent is not None and consent.teacher_share


def log_access(
    db: Session,
    principal: Principal,
    child_id: uuid.UUID,
    access: Access,
    request: Request,
    granted: bool,
) -> None:
    db.add(
        AccessLog(
            user_id=principal.user_id,
            role=principal.role,
            child_id=child_id,
            access=access.value,
            method=request.method,
            path=request.url.path,
            granted=granted,
        )
    )


def check_child_access(
    db: Session, principal: Principal, child_id: uuid.UUID, access: Access, request: Request
) -> bool:
    """Non-raising check for batch endpoints: logs the attempt and returns whether it was
    allowed. An unknown child counts as refused (and is not logged: there is no child)."""
    child = db.get(Child, child_id)
    if child is None:
        return principal.is_system
    granted = access in ROLE_LEVELS.get(principal.role, frozenset()) and _has_relationship(
        db, principal, child
    )
    log_access(db, principal, child_id, access, request, granted)
    db.commit()
    return granted


def authorize_child(
    db: Session,
    principal: Principal,
    child_id: uuid.UUID,
    access: Access,
    request: Request,
    *,
    roles: tuple[str, ...] | None = None,
) -> Child | None:
    """Check access and write the audit row. Raises 404 for an unknown child and 403 when
    refused (the refusal is logged too). Returns the child, or None for
    the system principal on a child that has no children row (internal callers only)."""
    child = db.get(Child, child_id)
    if child is None:
        if principal.is_system:
            return None
        raise HTTPException(status_code=404, detail="child not found")

    granted = (
        (roles is None or principal.role in roles)
        and access in ROLE_LEVELS.get(principal.role, frozenset())
        and _has_relationship(db, principal, child)
    )
    log_access(db, principal, child_id, access, request, granted)
    # Committed straight away: read-only routes never commit, and a log row must survive
    # whatever the route does next (including failing).
    db.commit()
    if not granted:
        raise HTTPException(status_code=403, detail="no access to this child")
    return child
