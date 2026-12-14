from datetime import datetime
from typing import Annotated, Literal
from uuid import UUID

from pydantic import BaseModel, StringConstraints

StaffRole = Literal["teacher", "therapist", "admin"]
StaffStatus = Literal["active", "deactivated"]


class StaffOut(BaseModel):
    id: UUID
    name: str | None
    phone: str
    role: StaffRole
    is_active: bool
    created_at: datetime
    deactivated_at: datetime | None
    can_deactivate: bool


class StaffDetailOut(StaffOut):
    deactivated_by: UUID | None
    deactivation_reason: str | None
    deactivated_by_name: str | None = None


class UserDirectoryItem(StaffDetailOut):
    deactivated_reason: str | None


class UserDirectoryPage(BaseModel):
    items: list[UserDirectoryItem]
    total: int
    offset: int
    limit: int
    has_more: bool


class StaffPage(BaseModel):
    items: list[StaffOut]
    total: int
    offset: int
    limit: int


class StaffSummary(BaseModel):
    total: int
    active: int
    teachers: int
    therapists: int
    deactivated: int


class StaffDeactivateIn(BaseModel):
    reason: Annotated[str, StringConstraints(strip_whitespace=True, min_length=1, max_length=1000)]


class ReviewQueue(BaseModel):
    key: str


class ReviewWorkspaceOut(BaseModel):
    queues: list[ReviewQueue]
