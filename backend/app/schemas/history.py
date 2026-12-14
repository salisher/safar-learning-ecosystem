from datetime import date, datetime
from typing import Literal
from uuid import UUID

from pydantic import BaseModel, Field

from app.schemas.therapist_extensions import SharedPracticeNoteOut

HistoryCategory = Literal["week1", "assigned_practice", "later_practice", "recheck"]
HistoryStatus = Literal["completed", "skipped", "stopped", "assigned"]


class LearningHistoryItemOut(BaseModel):
    id: str
    activity: str
    category: HistoryCategory
    status: HistoryStatus
    occurred_at: datetime
    day_index: int | None = None
    due_date: date | None = None
    recheck_sequence: int | None = None


class NextPracticeOut(BaseModel):
    phase: Literal["week1", "recheck", "plan"]
    day_index: int | None = None
    recheck_sequence: int | None = None
    suggested_activities: list[str]
    pending_assignments: list[str]
    plan_modules: list[str]


class BaselineSummaryOut(BaseModel):
    has_baseline: bool
    latest_recheck_at: datetime | None = None
    dimensions_tracked: int
    steady_or_growing_count: int | None = None


class LearningHistoryOut(BaseModel):
    child_id: UUID
    applied_days: int | None = None
    has_more: bool
    week1_completed_days: list[int]
    week1_total_days: int
    next_practice: NextPracticeOut
    baseline_summary: BaselineSummaryOut
    items: list[LearningHistoryItemOut]
    shared_notes: list[SharedPracticeNoteOut] = Field(default_factory=list)
