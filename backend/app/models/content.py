import uuid
from datetime import datetime
from typing import Any

from sqlalchemy import CheckConstraint, DateTime, ForeignKey, Index, String, UniqueConstraint, func
from sqlalchemy.dialects.postgresql import JSONB, UUID
from sqlalchemy.orm import Mapped, mapped_column

from app.models.base import Base

CONTENT_REVIEW_STATUSES = ("draft", "approved", "published")


class ActivityContentVersion(Base):
    """Admin-reviewed and published versions of playable activity manifests (AD02).

    Once published, a row is immutable so active runs pinned to an older content_version
    continue resuming with their original stimuli and timing.
    """

    __tablename__ = "activity_content_versions"
    __table_args__ = (
        UniqueConstraint(
            "activity",
            "content_version",
            name="uq_activity_content_versions_activity_version",
        ),
        CheckConstraint(
            "status IN (" + ", ".join(f"'{s}'" for s in CONTENT_REVIEW_STATUSES) + ")",
            name="ck_activity_content_versions_status",
        ),
        CheckConstraint(
            "status != 'published' OR (approved_at IS NOT NULL AND published_at IS NOT NULL)",
            name="ck_activity_content_versions_published_requires_approval",
        ),
        Index(
            "ix_activity_content_versions_activity_status_published",
            "activity",
            "status",
            "published_at",
        ),
    )

    id: Mapped[uuid.UUID] = mapped_column(UUID(as_uuid=True), primary_key=True, default=uuid.uuid4)
    activity: Mapped[str] = mapped_column(String(80), index=True)
    activity_version: Mapped[str] = mapped_column(String(32))
    content_version: Mapped[str] = mapped_column(String(32))
    status: Mapped[str] = mapped_column(String(24), default="draft")
    locales: Mapped[list[str]] = mapped_column(JSONB, default=list)
    timing: Mapped[dict[str, Any]] = mapped_column(JSONB, default=dict)
    assets: Mapped[dict[str, Any]] = mapped_column(JSONB, default=dict)
    trial_schema: Mapped[dict[str, Any]] = mapped_column(JSONB, default=dict)
    created_by: Mapped[uuid.UUID | None] = mapped_column(
        UUID(as_uuid=True), ForeignKey("users.id", ondelete="SET NULL"), nullable=True
    )
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now())
    approved_by: Mapped[uuid.UUID | None] = mapped_column(
        UUID(as_uuid=True), ForeignKey("users.id", ondelete="SET NULL"), nullable=True
    )
    approved_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True), nullable=True)
    approval_note: Mapped[str | None] = mapped_column(String(500), nullable=True)
    published_by: Mapped[uuid.UUID | None] = mapped_column(
        UUID(as_uuid=True), ForeignKey("users.id", ondelete="SET NULL"), nullable=True
    )
    published_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True), nullable=True)
