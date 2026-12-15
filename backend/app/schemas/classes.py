from datetime import date, datetime
from typing import Literal
from uuid import UUID

from pydantic import BaseModel, field_validator

from app.schemas.assignments import AssignmentOut


class ClassCreateIn(BaseModel):
    name: str

    @field_validator("name")
    @classmethod
    def clean_name(cls, value: str) -> str:
        cleaned = value.strip()
        if not cleaned:
            raise ValueError("class name is required")
        if len(cleaned) > 120:
            raise ValueError("class name must be at most 120 characters")
        return cleaned


class ClassMemberIn(BaseModel):
    child_id: UUID


class ClassSummaryOut(BaseModel):
    id: UUID
    name: str
    created_at: datetime
    eligible_count: int
    unavailable_count: int


class ClassMemberOut(BaseModel):
    id: UUID
    access_available: bool
    unavailable_reason: Literal["access_unavailable"] | None = None
    child_id: UUID | None = None
    child_name: str | None = None
    age_band: str | None = None
    avatar: str | None = None
    assignments: list[AssignmentOut] = []


class ClassDetailOut(BaseModel):
    id: UUID
    name: str
    created_at: datetime
    members: list[ClassMemberOut]


class ClassAssignmentIn(BaseModel):
    activity: str
    child_ids: list[UUID]
    due_date: date | None = None

    @field_validator("child_ids")
    @classmethod
    def non_empty_unique_children(cls, value: list[UUID]) -> list[UUID]:
        unique = list(dict.fromkeys(value))
        if not unique:
            raise ValueError("select at least one learner")
        return unique


class ClassAssignmentItemOut(BaseModel):
    child_id: UUID
    assignment: AssignmentOut


class ClassAssignmentBatchOut(BaseModel):
    class_id: UUID
    activity: str
    created_count: int
    replayed: bool
    assignments: list[ClassAssignmentItemOut]
