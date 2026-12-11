from datetime import date, datetime
from typing import Literal
from uuid import UUID

from pydantic import BaseModel, Field, field_validator

TeacherAssignmentStatus = Literal["assigned", "completed", "cancelled"]
TeacherAssignmentBucket = Literal["all", "upcoming", "past_due", "completed", "cancelled"]
AssignmentEventAction = Literal["rescheduled", "cancelled"]


def _clean_optional_reason(value: str | None) -> str | None:
    if value is None:
        return None
    cleaned = value.strip()
    return cleaned or None


class AssignmentRescheduleIn(BaseModel):
    due_date: date | None = None
    reason: str | None = Field(default=None, max_length=500)

    @field_validator("reason")
    @classmethod
    def normalize_reason(cls, value: str | None) -> str | None:
        return _clean_optional_reason(value)


class AssignmentCancelIn(BaseModel):
    reason: str | None = Field(default=None, max_length=500)

    @field_validator("reason")
    @classmethod
    def normalize_reason(cls, value: str | None) -> str | None:
        return _clean_optional_reason(value)


class AssignmentHistoryEventOut(BaseModel):
    id: UUID
    action: AssignmentEventAction
    previous_due_date: date | None = None
    new_due_date: date | None = None
    reason: str | None = None
    created_at: datetime


class TeacherAssignmentItemOut(BaseModel):
    id: UUID
    child_id: UUID
    child_name: str
    class_id: UUID | None = None
    class_name: str | None = None
    activity: str
    activity_version: str
    content_version: str
    due_date: date | None = None
    status: TeacherAssignmentStatus
    is_past_due: bool
    completed_at: datetime | None = None
    cancelled_at: datetime | None = None
    created_at: datetime
    updated_at: datetime | None = None
    can_modify: bool
    unavailable_reason: str | None = None
    history: list[AssignmentHistoryEventOut] = Field(default_factory=list)


class GameCoverageOut(BaseModel):
    activity: str
    assigned_count: int
    completed_count: int
    pending_count: int


class CoverageFollowUpOut(BaseModel):
    assignment_id: UUID
    child_id: UUID
    child_name: str
    class_id: UUID | None = None
    class_name: str | None = None
    activity: str
    due_date: date | None = None
    is_past_due: bool
    created_at: datetime


class PracticeCoverageOut(BaseModel):
    assigned_total: int
    completed_total: int
    pending_total: int
    past_due_total: int
    by_game: list[GameCoverageOut]
    follow_ups: list[CoverageFollowUpOut]
