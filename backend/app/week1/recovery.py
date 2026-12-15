from typing import Final, cast
from uuid import UUID

from sqlalchemy import select
from sqlalchemy.orm import Session

from app.models import ActivityRun, ChildSession, SignalEvent
from app.schemas.today import ResumableActivity, ResumableRunOut
from app.week1.gate import TERMINAL_STATUSES

STARS: Final = "stars_not_clouds"
# Week-1 activities whose trial sequence is deterministic (stored in trial_order for
# stars_not_clouds, fixed per schedule day for watch_the_pond and which_word) and whose
# clients emit deterministic UUIDv5 trial/quit event IDs.
RESUMABLE_VERSIONS: Final[dict[str, str]] = {
    "stars_not_clouds": "2.0.0",
    "watch_the_pond": "2.0.0",
    "which_word": "1.0.0",
    "copy_the_pattern": "1.0.0",
}


def week1_run_state(
    db: Session, child_id: UUID, day: int, *, can_play: bool
) -> tuple[list[str], ResumableRunOut | None]:
    rows = db.execute(
        select(ActivityRun, ChildSession.ended_at)
        .join(ChildSession, ActivityRun.session_id == ChildSession.id)
        .where(ChildSession.child_id == child_id, ActivityRun.day_index == day)
        .order_by(ActivityRun.started_at.desc(), ActivityRun.id.desc())
    ).all()
    finished = sorted({run.activity for run, _ in rows if run.status in TERMINAL_STATUSES})
    if not can_play:
        return finished, None

    finished_set = set(finished)
    for run, session_ended_at in rows:
        expected_version = RESUMABLE_VERSIONS.get(run.activity)
        if (
            expected_version is None
            or run.activity in finished_set
            or run.activity_version != expected_version
            or (run.activity == STARS and run.trial_order is None)
            or run.status != "started"
            or session_ended_at is not None
        ):
            continue
        accepted = db.scalars(
            select(SignalEvent.event_id)
            .where(
                SignalEvent.child_id == child_id,
                SignalEvent.session_id == run.session_id,
                SignalEvent.activity_run_id == run.id,
                SignalEvent.activity == run.activity,
                SignalEvent.activity_version == run.activity_version,
                SignalEvent.event_type.in_(("response", "quit")),
                SignalEvent.source == "game",
            )
            .order_by(SignalEvent.event_id)
        ).all()
        return finished, ResumableRunOut(
            session_id=run.session_id,
            run_id=run.id,
            activity=cast(ResumableActivity, run.activity),
            activity_version=run.activity_version,
            content_version=run.content_version,
            trial_order=list(run.trial_order or ()),
            accepted_event_ids=list(accepted),
        )
    return finished, None
