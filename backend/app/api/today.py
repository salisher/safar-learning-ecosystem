from uuid import UUID

from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy.orm import Session

from app.auth.access import ROLE_LEVELS, Access, Principal
from app.auth.deps import child_access
from app.db import get_db
from app.models.sessions import WEEK1_DAYS
from app.plan_engine.catalog import activities_for_modules
from app.plan_engine.service import current_plan, modules_for_plan
from app.practice_assignments import assignments_for
from app.rechecks.service import (
    finished_activities as recheck_finished_activities,
)
from app.rechecks.service import (
    open_recheck,
    remaining_activities,
)
from app.schemas.today import TodayOut, Week1ProgressOut
from app.week1.gate import activities_to_reoffer, completed_days, current_day_index
from app.week1.recovery import week1_run_state
from app.week1.schedule import activities_for_day

router = APIRouter(tags=["today"])


@router.get(
    "/children/{child_id}/week1-progress",
    response_model=Week1ProgressOut,
    dependencies=[Depends(child_access(Access.MANAGE))],
)
def get_week1_progress(child_id: UUID, db: Session = Depends(get_db)) -> Week1ProgressOut:
    """Return the completed Week 1 day indices for the child's guardian."""
    return Week1ProgressOut(
        child_id=child_id,
        completed_day_indices=sorted(completed_days(db, child_id)),
        total_days=WEEK1_DAYS,
    )


@router.get(
    "/children/{child_id}/today",
    response_model=TodayOut,
)
def get_today(
    child_id: UUID,
    principal: Principal = Depends(child_access(Access.VIEW)),
    db: Session = Depends(get_db),
) -> TodayOut:
    assignments = (
        assignments_for(db, child_id, teacher_id=None) if principal.role == "guardian" else []
    )
    day = current_day_index(db, child_id)
    if day is not None:
        finished, resume = week1_run_state(
            db, child_id, day, can_play=Access.PLAY in ROLE_LEVELS.get(principal.role, ())
        )
        return TodayOut(
            child_id=child_id,
            phase="week1",
            assignments=assignments,
            day_index=day,
            activities=list(activities_for_day(day)),
            reoffer=activities_to_reoffer(db, child_id, day),
            finished_activities=finished,
            resumable_run=resume,
        )

    recheck = open_recheck(db, child_id)
    if recheck is not None:
        # The 6-week re-check comes before plan activities until it is done.
        return TodayOut(
            child_id=child_id,
            phase="recheck",
            assignments=assignments,
            day_index=None,
            activities=remaining_activities(db, recheck),
            finished_activities=recheck_finished_activities(db, recheck),
            recheck_sequence=recheck.sequence,
        )

    plan = current_plan(db, child_id)
    if plan is None and not assignments:
        # Week 1 is complete but nothing has generated a plan yet — should be rare now
        # that activity-runs.py triggers scoring+replan the moment week 1 finishes
        # (issue #39); this branch mainly covers a child whose data predates that fix.
        raise HTTPException(
            status_code=404,
            detail="Week 1 is complete but no active plan exists yet for this child",
        )

    return TodayOut(
        child_id=child_id,
        phase="plan",
        day_index=None,
        activities=activities_for_modules(modules_for_plan(db, plan)) if plan else [],
        plan_id=plan.id if plan else None,
        assignments=assignments,
    )
