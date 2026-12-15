from datetime import UTC, datetime, timedelta
from typing import Literal
from uuid import UUID

from fastapi import APIRouter, Depends, Query, Request
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.api.therapist_extensions import shared_notes_for_child
from app.auth.access import Access, Principal, authorize_child
from app.auth.deps import current_principal
from app.db import get_db
from app.models import ActivityRun, ChildSession, PracticeAssignment, Recheck, SkillScore
from app.models.sessions import WEEK1_DAYS
from app.plan_engine.catalog import activities_for_modules
from app.plan_engine.service import current_plan, modules_for_plan
from app.practice_assignments import active_teacher_grants
from app.rechecks.service import RECHECK_ACTIVITIES, open_recheck, remaining_activities
from app.schemas.history import (
    BaselineSummaryOut,
    HistoryCategory,
    HistoryStatus,
    LearningHistoryItemOut,
    LearningHistoryOut,
    NextPracticeOut,
)
from app.week1.gate import completed_days, current_day_index
from app.week1.schedule import activities_for_day

router = APIRouter(tags=["learning history"])

_FINISHED_RUN_STATUSES = ("completed", "skipped", "quit")
_BASELINE_STEADY_MARGIN = 2.0


def _map_run_status(status: str) -> HistoryStatus:
    if status == "completed":
        return "completed"
    if status == "skipped":
        return "skipped"
    return "stopped"


def _matching_recheck_sequence(run: ActivityRun, rechecks: list[Recheck]) -> int | None:
    if run.assignment_id is not None or run.day_index is not None:
        return None
    if run.activity not in RECHECK_ACTIVITIES:
        return None
    for recheck in rechecks:
        if run.started_at >= recheck.created_at and (
            recheck.completed_at is None or run.started_at <= recheck.completed_at
        ):
            return recheck.sequence
    return None


def _build_next_practice(
    db: Session,
    child_id: UUID,
    pending_assignments: list[PracticeAssignment],
) -> NextPracticeOut:
    pending_activities = list(dict.fromkeys(item.activity for item in pending_assignments))
    plan = current_plan(db, child_id)
    plan_module_weights = modules_for_plan(db, plan) if plan is not None else {}
    plan_modules = list(plan_module_weights.keys())

    day = current_day_index(db, child_id)
    if day is not None:
        return NextPracticeOut(
            phase="week1",
            day_index=day,
            recheck_sequence=None,
            suggested_activities=list(activities_for_day(day)),
            pending_assignments=pending_activities,
            plan_modules=plan_modules,
        )

    recheck = open_recheck(db, child_id)
    if recheck is not None:
        return NextPracticeOut(
            phase="recheck",
            day_index=None,
            recheck_sequence=recheck.sequence,
            suggested_activities=remaining_activities(db, recheck),
            pending_assignments=pending_activities,
            plan_modules=plan_modules,
        )

    phase: Literal["week1", "recheck", "plan"] = "plan"
    return NextPracticeOut(
        phase=phase,
        day_index=None,
        recheck_sequence=None,
        suggested_activities=(
            activities_for_modules(plan_module_weights) if plan is not None else []
        ),
        pending_assignments=pending_activities,
        plan_modules=plan_modules,
    )


def _build_baseline_summary(
    db: Session, child_id: UUID, rechecks: list[Recheck]
) -> BaselineSummaryOut:
    baseline_by_dim: dict[str, float] = {}
    baseline_rows = db.scalars(
        select(SkillScore)
        .where(SkillScore.child_id == child_id, SkillScore.is_baseline.is_(True))
        .order_by(SkillScore.computed_at.desc(), SkillScore.id)
    )
    for row in baseline_rows:
        baseline_by_dim.setdefault(row.dimension, row.score)

    completed_recheck = next((r for r in rechecks if r.completed_at is not None), None)
    steady_or_growing: int | None = None
    if baseline_by_dim and completed_recheck is not None:
        recheck_scores = db.scalars(
            select(SkillScore).where(
                SkillScore.child_id == child_id,
                SkillScore.recheck_id == completed_recheck.id,
            )
        ).all()
        if recheck_scores:
            steady_or_growing = sum(
                1
                for score in recheck_scores
                if score.dimension in baseline_by_dim
                and score.score >= baseline_by_dim[score.dimension] - _BASELINE_STEADY_MARGIN
            )

    return BaselineSummaryOut(
        has_baseline=bool(baseline_by_dim),
        latest_recheck_at=(
            completed_recheck.completed_at if completed_recheck is not None else None
        ),
        dimensions_tracked=len(baseline_by_dim),
        steady_or_growing_count=steady_or_growing,
    )


@router.get("/children/{child_id}/learning-history", response_model=LearningHistoryOut)
def get_learning_history(
    child_id: UUID,
    request: Request,
    days: int | None = Query(default=None, ge=1, le=365),
    limit: int = Query(default=50, ge=1, le=100),
    principal: Principal = Depends(current_principal),
    db: Session = Depends(get_db),
) -> LearningHistoryOut:
    """Guardian-only bounded learning timeline distinguishing Week 1, assigned practice,
    later practice, and 6-week recheck activities."""
    authorize_child(db, principal, child_id, Access.MANAGE, request, roles=("guardian",))

    now = datetime.now(UTC)
    cutoff = now - timedelta(days=days) if days is not None else None

    rechecks = list(
        db.scalars(
            select(Recheck).where(Recheck.child_id == child_id).order_by(Recheck.sequence.desc())
        ).all()
    )

    pending_assignments = list(
        db.scalars(
            select(PracticeAssignment)
            .outerjoin(
                ActivityRun,
                (ActivityRun.assignment_id == PracticeAssignment.id)
                & (ActivityRun.status == "completed"),
            )
            .where(
                PracticeAssignment.cancelled_at.is_(None),
                PracticeAssignment.grant_id.in_(active_teacher_grants(db, child_id)),
                ActivityRun.id.is_(None),
            )
            .order_by(PracticeAssignment.created_at.desc(), PracticeAssignment.id)
        ).all()
    )

    run_rows = db.execute(
        select(ActivityRun, PracticeAssignment.due_date)
        .join(ChildSession, ChildSession.id == ActivityRun.session_id)
        .outerjoin(PracticeAssignment, PracticeAssignment.id == ActivityRun.assignment_id)
        .where(
            ChildSession.child_id == child_id,
            ActivityRun.status.in_(_FINISHED_RUN_STATUSES),
        )
        .order_by(ActivityRun.ended_at.desc().nullslast(), ActivityRun.started_at.desc())
    ).all()

    timeline: list[LearningHistoryItemOut] = []

    for run, due_date in run_rows:
        occurred_at = run.ended_at or run.started_at
        if cutoff is not None and occurred_at < cutoff:
            continue

        recheck_seq = _matching_recheck_sequence(run, rechecks)
        category: HistoryCategory
        if run.assignment_id is not None:
            category = "assigned_practice"
        elif run.day_index is not None:
            category = "week1"
        elif recheck_seq is not None:
            category = "recheck"
        else:
            category = "later_practice"

        timeline.append(
            LearningHistoryItemOut(
                id=f"run:{run.id}",
                activity=run.activity,
                category=category,
                status=_map_run_status(run.status),
                occurred_at=occurred_at,
                day_index=run.day_index if category == "week1" else None,
                due_date=due_date if category == "assigned_practice" else None,
                recheck_sequence=recheck_seq,
            )
        )

    for assignment in pending_assignments:
        if cutoff is not None and assignment.created_at < cutoff:
            continue
        timeline.append(
            LearningHistoryItemOut(
                id=f"assignment:{assignment.id}",
                activity=assignment.activity,
                category="assigned_practice",
                status="assigned",
                occurred_at=assignment.created_at,
                day_index=None,
                due_date=assignment.due_date,
                recheck_sequence=None,
            )
        )

    timeline.sort(key=lambda item: (item.occurred_at, item.id), reverse=True)
    has_more = len(timeline) > limit
    bounded_items = timeline[:limit]

    return LearningHistoryOut(
        child_id=child_id,
        applied_days=days,
        has_more=has_more,
        week1_completed_days=sorted(completed_days(db, child_id)),
        week1_total_days=WEEK1_DAYS,
        next_practice=_build_next_practice(db, child_id, pending_assignments),
        baseline_summary=_build_baseline_summary(db, child_id, rechecks),
        items=bounded_items,
        shared_notes=shared_notes_for_child(db, child_id, cutoff=cutoff),
    )
