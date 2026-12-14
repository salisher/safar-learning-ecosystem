from datetime import date, datetime
from typing import Literal
from uuid import UUID

from pydantic import BaseModel, Field, field_validator

GoalStatus = Literal["open", "reviewed"]
GoalEventAction = Literal["created", "updated", "reviewed", "reopened"]
NoteStatus = Literal["draft", "shared"]
NoteEventAction = Literal["created", "updated", "shared"]


def _clean_required(value: str, field_name: str) -> str:
    cleaned = value.strip()
    if not cleaned:
        raise ValueError(f"{field_name} cannot be blank")
    return cleaned


def _clean_optional(value: str | None) -> str | None:
    if value is None:
        return None
    cleaned = value.strip()
    return cleaned or None


class PracticeGoalCreateIn(BaseModel):
    title: str = Field(min_length=1, max_length=200)
    suggested_activity: str | None = Field(default=None, max_length=64)
    follow_up_date: date | None = None
    note: str | None = Field(default=None, max_length=500)

    @field_validator("title")
    @classmethod
    def normalize_title(cls, value: str) -> str:
        return _clean_required(value, "title")

    @field_validator("suggested_activity", "note")
    @classmethod
    def normalize_optional(cls, value: str | None) -> str | None:
        return _clean_optional(value)


class PracticeGoalUpdateIn(BaseModel):
    title: str | None = Field(default=None, min_length=1, max_length=200)
    suggested_activity: str | None = Field(default=None, max_length=64)
    follow_up_date: date | None = None
    status: GoalStatus | None = None
    note: str | None = Field(default=None, max_length=500)

    @field_validator("title")
    @classmethod
    def normalize_title(cls, value: str | None) -> str | None:
        if value is None:
            return None
        return _clean_required(value, "title")

    @field_validator("suggested_activity", "note")
    @classmethod
    def normalize_optional(cls, value: str | None) -> str | None:
        return _clean_optional(value)


class PracticeGoalEventOut(BaseModel):
    id: UUID
    action: GoalEventAction
    actor_user_id: UUID | None = None
    actor_name: str | None = None
    note: str | None = None
    follow_up_date: date | None = None
    suggested_activity: str | None = None
    created_at: datetime


class PracticeGoalOut(BaseModel):
    id: UUID
    child_id: UUID
    title: str
    suggested_activity: str | None = None
    follow_up_date: date | None = None
    status: GoalStatus
    is_follow_up_due: bool
    created_by: UUID | None = None
    created_by_name: str | None = None
    updated_by: UUID | None = None
    updated_by_name: str | None = None
    reviewed_at: datetime | None = None
    created_at: datetime
    updated_at: datetime
    history: list[PracticeGoalEventOut] = Field(default_factory=list)


class PracticeNoteCreateIn(BaseModel):
    activity: str | None = Field(default=None, max_length=64)
    what_helped: str = Field(min_length=1, max_length=1000)
    try_next: str = Field(min_length=1, max_length=1000)

    @field_validator("activity")
    @classmethod
    def normalize_activity(cls, value: str | None) -> str | None:
        return _clean_optional(value)

    @field_validator("what_helped")
    @classmethod
    def normalize_what_helped(cls, value: str) -> str:
        return _clean_required(value, "what_helped")

    @field_validator("try_next")
    @classmethod
    def normalize_try_next(cls, value: str) -> str:
        return _clean_required(value, "try_next")


class PracticeNoteUpdateIn(BaseModel):
    activity: str | None = Field(default=None, max_length=64)
    what_helped: str | None = Field(default=None, min_length=1, max_length=1000)
    try_next: str | None = Field(default=None, min_length=1, max_length=1000)

    @field_validator("activity")
    @classmethod
    def normalize_activity(cls, value: str | None) -> str | None:
        return _clean_optional(value)

    @field_validator("what_helped")
    @classmethod
    def normalize_what_helped(cls, value: str | None) -> str | None:
        if value is None:
            return None
        return _clean_required(value, "what_helped")

    @field_validator("try_next")
    @classmethod
    def normalize_try_next(cls, value: str | None) -> str | None:
        if value is None:
            return None
        return _clean_required(value, "try_next")


class PracticeNoteEventOut(BaseModel):
    id: UUID
    action: NoteEventAction
    actor_user_id: UUID | None = None
    actor_name: str | None = None
    created_at: datetime


class PracticeNoteOut(BaseModel):
    id: UUID
    child_id: UUID
    activity: str | None = None
    what_helped: str
    try_next: str
    status: NoteStatus
    author_user_id: UUID | None = None
    author_name: str | None = None
    shared_by: UUID | None = None
    shared_by_name: str | None = None
    shared_at: datetime | None = None
    created_at: datetime
    updated_at: datetime
    history: list[PracticeNoteEventOut] = Field(default_factory=list)


class SharedPracticeNoteOut(BaseModel):
    id: UUID
    child_id: UUID
    activity: str | None = None
    what_helped: str
    try_next: str
    author_name: str | None = None
    shared_at: datetime
