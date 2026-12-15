from typing import Literal
from uuid import UUID

from pydantic import BaseModel

from app.schemas.assignments import AssignmentOut

ResumableActivity = Literal["stars_not_clouds", "watch_the_pond", "which_word", "copy_the_pattern"]


class ResumableRunOut(BaseModel):
    session_id: UUID
    run_id: UUID
    activity: ResumableActivity
    activity_version: str
    content_version: str | None = None
    trial_order: list[str] = []
    accepted_event_ids: list[UUID]


class TodayOut(BaseModel):
    child_id: UUID
    phase: Literal["week1", "recheck", "plan"]
    day_index: int | None
    activities: list[str]
    plan_id: UUID | None = None
    # Week 1 only: earlier skipped activities offered once more, optional, after today's.
    reoffer: list[str] = []
    # Re-check only: which re-check this is (1 = first, 6 weeks after week 1).
    recheck_sequence: int | None = None
    finished_activities: list[str] = []
    assignments: list[AssignmentOut] = []
    resumable_run: ResumableRunOut | None = None


class Week1ProgressOut(BaseModel):
    child_id: UUID
    completed_day_indices: list[int]
    total_days: int
