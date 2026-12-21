"""Bounded, literal school name search for onboarding."""

from collections.abc import Sequence

from sqlalchemy import select
from sqlalchemy.orm import Session

from app.config import settings
from app.models import School


def search_schools(db: Session, query: str | None) -> Sequence[School]:
    term = (query or "").strip()
    if len(term) < settings.school_search_min_length:
        return []
    stmt = (
        select(School)
        .where(School.name.icontains(term, autoescape=True))
        .order_by(School.name, School.id)
        .limit(settings.school_search_limit)
    )
    return db.scalars(stmt).all()
