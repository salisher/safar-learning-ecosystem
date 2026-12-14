from datetime import datetime
from typing import Literal
from uuid import UUID

from pydantic import BaseModel, ConfigDict, field_validator, model_validator

from app.models.sessions import WEEK1_DAYS
from app.schemas.events import REGISTERED_ACTIVITIES

# Rule #5: no fail states. The only states an activity run can be closed with are these
# three — "failed" is not a representable value, so a bad client can't even try it.
ActivityRunTerminalStatus = Literal["completed", "skipped", "quit"]
StarsTrial = Literal["go", "nogo"]


class ActivityRunCreateIn(BaseModel):
    session_id: UUID
    activity: str
    activity_version: str
    content_version: str | None = None
    day_index: int | None = None
    trial_order: list[StarsTrial] | None = None
    assignment_id: UUID | None = None

    @model_validator(mode="after")
    def validate_trial_order(self) -> "ActivityRunCreateIn":
        if self.assignment_id is not None and self.day_index is not None:
            raise ValueError("assigned practice cannot count toward a Week 1 day")
        if self.trial_order is not None:
            if (
                self.activity != "stars_not_clouds"
                or self.activity_version != "2.0.0"
                or (self.day_index is None and self.assignment_id is None)
            ):
                raise ValueError("trial_order is only supported for Week 1 stars_not_clouds v2")
            if len(self.trial_order) != 80 or self.trial_order.count("go") != 60:
                raise ValueError("trial_order must contain 60 go and 20 nogo trials")
        return self

    @field_validator("activity")
    @classmethod
    def activity_must_be_registered(cls, value: str) -> str:
        if value not in REGISTERED_ACTIVITIES:
            raise ValueError(f"unregistered activity: {value!r}")
        return value

    @field_validator("day_index")
    @classmethod
    def day_index_in_range(cls, value: int | None) -> int | None:
        if value is not None and not (1 <= value <= WEEK1_DAYS):
            raise ValueError(f"day_index must be between 1 and {WEEK1_DAYS}")
        return value


class ActivityRunUpdateIn(BaseModel):
    status: ActivityRunTerminalStatus


class ActivityRunOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: UUID
    session_id: UUID
    activity: str
    activity_version: str
    content_version: str | None = None
    day_index: int | None
    status: str
    assignment_id: UUID | None = None
    started_at: datetime
    ended_at: datetime | None
