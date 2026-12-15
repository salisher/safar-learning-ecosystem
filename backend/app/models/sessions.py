import uuid
from datetime import datetime

from sqlalchemy import (
    CheckConstraint,
    DateTime,
    ForeignKey,
    Index,
    Integer,
    SmallInteger,
    String,
    UniqueConstraint,
    func,
    text,
)
from sqlalchemy.dialects.postgresql import JSONB, UUID
from sqlalchemy.orm import Mapped, mapped_column

from app.models.base import Base

# Skips and quits are comfort signals, not failures (PROJECT.md rule #5), so there is no
# "failed" status.
ACTIVITY_RUN_STATUSES = ("started", "completed", "skipped", "quit")
WEEK1_DAYS = 7
# Mood is session-level context, never a score (2026-10-19): a band-independent valence
# from -2 to +2 [DP]. 5-7 sees 2 faces (happy -> +1 / not happy -> -1), 8-10 and 11-12
# see 5 faces; the app maps the face to the valence.
MOOD_VALENCE_MIN = -2
MOOD_VALENCE_MAX = 2


class IdempotentStart:
    start_key_hash: Mapped[str | None] = mapped_column(String(64), nullable=True)
    start_payload_hash: Mapped[str | None] = mapped_column(String(64), nullable=True)


class ChildSession(IdempotentStart, Base):
    """A play session. Named ChildSession so it never shadows sqlalchemy.orm.Session."""

    __tablename__ = "sessions"
    __table_args__ = (
        UniqueConstraint("start_key_hash", name="uq_sessions_start_key_hash"),
        CheckConstraint(
            f"mood_before IS NULL OR mood_before BETWEEN {MOOD_VALENCE_MIN} AND {MOOD_VALENCE_MAX}",
            name="ck_sessions_mood_before",
        ),
        CheckConstraint(
            f"mood_after IS NULL OR mood_after BETWEEN {MOOD_VALENCE_MIN} AND {MOOD_VALENCE_MAX}",
            name="ck_sessions_mood_after",
        ),
    )

    id: Mapped[uuid.UUID] = mapped_column(UUID(as_uuid=True), primary_key=True, default=uuid.uuid4)
    child_id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True), ForeignKey("children.id", ondelete="CASCADE"), index=True
    )
    started_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now())
    ended_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True), nullable=True)
    device_info: Mapped[dict] = mapped_column(JSONB, default=dict)
    mood_before: Mapped[int | None] = mapped_column(SmallInteger, nullable=True)
    mood_after: Mapped[int | None] = mapped_column(SmallInteger, nullable=True)


class ActivityRun(IdempotentStart, Base):
    __tablename__ = "activity_runs"
    __table_args__ = (
        UniqueConstraint("start_key_hash", name="uq_activity_runs_start_key_hash"),
        CheckConstraint(
            "assignment_id IS NULL OR day_index IS NULL", name="ck_activity_runs_assignment_day"
        ),
        Index(
            "ix_activity_runs_completed_assignment",
            "assignment_id",
            unique=True,
            postgresql_where=text("assignment_id IS NOT NULL AND status = 'completed'"),
        ),
        CheckConstraint(
            "status IN (" + ", ".join(f"'{s}'" for s in ACTIVITY_RUN_STATUSES) + ")",
            name="ck_activity_runs_status",
        ),
        CheckConstraint(
            f"day_index IS NULL OR day_index BETWEEN 1 AND {WEEK1_DAYS}",
            name="ck_activity_runs_day_index",
        ),
    )

    id: Mapped[uuid.UUID] = mapped_column(UUID(as_uuid=True), primary_key=True, default=uuid.uuid4)
    session_id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True), ForeignKey("sessions.id", ondelete="CASCADE"), index=True
    )
    assignment_id: Mapped[uuid.UUID | None] = mapped_column(
        ForeignKey(
            "practice_assignments.id", name="fk_activity_runs_assignment_id", ondelete="CASCADE"
        ),
        index=True,
    )
    activity: Mapped[str] = mapped_column(String, index=True)
    activity_version: Mapped[str] = mapped_column(String)
    content_version: Mapped[str | None] = mapped_column(String(32), nullable=True)
    day_index: Mapped[int | None] = mapped_column(Integer, nullable=True)
    trial_order: Mapped[list[str] | None] = mapped_column(JSONB(none_as_null=True), nullable=True)
    status: Mapped[str] = mapped_column(String, default="started")
    started_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now())
    ended_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True), nullable=True)


class Week1Progress(Base):
    """One row per completed week-1 day. Missed calendar days add no row, so they never
    count against the child (PRD FR-7)."""

    __tablename__ = "week1_progress"
    __table_args__ = (
        CheckConstraint(
            f"day_index BETWEEN 1 AND {WEEK1_DAYS}", name="ck_week1_progress_day_index"
        ),
    )

    child_id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True), ForeignKey("children.id", ondelete="CASCADE"), primary_key=True
    )
    day_index: Mapped[int] = mapped_column(Integer, primary_key=True)
    completed_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), server_default=func.now()
    )
