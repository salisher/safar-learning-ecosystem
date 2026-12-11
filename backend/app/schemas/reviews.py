from datetime import datetime
from typing import Any, Literal
from uuid import UUID

from pydantic import BaseModel, ConfigDict, Field, field_validator


class SafetyFlagOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: UUID
    child_id: UUID
    rule: str
    status: str
    evidence: dict[str, Any]
    reviewer_id: UUID | None
    created_at: datetime
    updated_at: datetime


class SafetyFlagReviewIn(BaseModel):
    status: Literal["reviewed", "referred", "dismissed"]
    note: str | None = Field(default=None, max_length=4000)

    @field_validator("note")
    @classmethod
    def clean_note(cls, value: str | None) -> str | None:
        if value is None:
            return None
        cleaned = value.strip()
        return cleaned or None


class GuardianNoticeOut(BaseModel):
    """The app turns `area` into a friendly, translated message with tips. Skill words
    only: "area to practise", never a label (rule #1)."""

    model_config = ConfigDict(from_attributes=True)

    id: UUID
    child_id: UUID
    kind: str
    activity: str
    area: str
    created_at: datetime
    read_at: datetime | None
