import uuid
from datetime import datetime

from sqlalchemy import CheckConstraint, DateTime, ForeignKey, Integer, String, Text
from sqlalchemy.orm import Mapped, mapped_column

from app.models.base import Base


class SpeechAttempt(Base):
    __tablename__ = "speech_attempts"
    __table_args__ = (
        CheckConstraint(
            "status IN ('pending', 'ready', 'unavailable', 'cancelled')",
            name="ck_speech_attempts_status",
        ),
        CheckConstraint(
            "rating IN ('whole_line', 'part_of_line', 'unable_to_rate')",
            name="ck_speech_attempts_rating",
        ),
    )

    media_id: Mapped[uuid.UUID] = mapped_column(
        ForeignKey("media_objects.id", ondelete="CASCADE"), primary_key=True
    )
    prompt_locale: Mapped[str] = mapped_column(String(8))
    status: Mapped[str] = mapped_column(String(16), index=True)
    attempts: Mapped[int] = mapped_column(Integer, default=0)
    available_at: Mapped[datetime] = mapped_column(DateTime(timezone=True))
    transcript: Mapped[str | None] = mapped_column(Text)
    model: Mapped[str | None] = mapped_column(String(100))
    rating: Mapped[str | None] = mapped_column(String(16))
    reviewer_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("users.id"))
    reviewed_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
