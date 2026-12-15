import uuid
from datetime import datetime

from sqlalchemy import CheckConstraint, DateTime, ForeignKey, Index, Integer, String, func, text
from sqlalchemy.dialects.postgresql import UUID
from sqlalchemy.orm import Mapped, mapped_column

from app.models.base import Base

MEDIA_KINDS = ("audio", "video")
MEDIA_STATUSES = ("pending", "attached", "abandoned")


class MediaObject(Base):
    """A pointer to raw audio/video in object storage. Rule #6: the file itself never
    lives here or in any profile table - only this storage_key reference does."""

    __tablename__ = "media_objects"
    __table_args__ = (
        CheckConstraint(
            "kind IN (" + ", ".join(f"'{k}'" for k in MEDIA_KINDS) + ")",
            name="ck_media_objects_kind",
        ),
        CheckConstraint(
            "status IN ('pending', 'attached', 'abandoned')",
            name="ck_media_objects_status",
        ),
        Index(
            "ix_media_objects_run_clip_key",
            "activity_run_id",
            "clip_key",
            unique=True,
            postgresql_where=text("clip_key IS NOT NULL"),
        ),
    )

    id: Mapped[uuid.UUID] = mapped_column(UUID(as_uuid=True), primary_key=True, default=uuid.uuid4)
    child_id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True), ForeignKey("children.id", ondelete="CASCADE"), index=True
    )
    activity_run_id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True), ForeignKey("activity_runs.id", ondelete="CASCADE"), index=True
    )
    kind: Mapped[str] = mapped_column(String)
    storage_key: Mapped[str] = mapped_column(String, unique=True)
    consent_id: Mapped[uuid.UUID] = mapped_column(UUID(as_uuid=True), ForeignKey("consents.id"))
    clip_key: Mapped[str | None] = mapped_column(String(128))
    status: Mapped[str] = mapped_column(String(16), default="pending", server_default="pending")
    content_type: Mapped[str | None] = mapped_column(String(64))
    byte_size: Mapped[int | None] = mapped_column(Integer)
    duration_ms: Mapped[int | None] = mapped_column(Integer)
    attached_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
    expires_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now())
