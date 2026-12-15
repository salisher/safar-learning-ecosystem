from uuid import UUID

from sqlalchemy import select
from sqlalchemy.orm import Session

from app.models.identity import Consent


def active_consent(db: Session, child_id: UUID) -> Consent | None:
    return db.scalar(
        select(Consent)
        .where(Consent.child_id == child_id, Consent.revoked_at.is_(None))
        .order_by(Consent.granted_at.desc())
        .limit(1)
    )
