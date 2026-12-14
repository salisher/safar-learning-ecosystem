from datetime import date, datetime
from typing import Literal
from uuid import UUID

from pydantic import BaseModel


class AssignmentIn(BaseModel):
    activity: str
    due_date: date | None = None


class AssignmentOut(BaseModel):
    id: UUID
    activity: str
    activity_version: str
    content_version: str
    due_date: date | None
    status: Literal["assigned", "completed", "cancelled"]
    completed_at: datetime | None


class RecentActivityOut(BaseModel):
    activity: str
    completed_at: datetime
