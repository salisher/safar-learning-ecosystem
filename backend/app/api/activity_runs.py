from datetime import UTC, datetime
from typing import cast
from uuid import UUID, uuid5

from fastapi import APIRouter, Depends, HTTPException, Request
from sqlalchemy import CursorResult, select, update
from sqlalchemy.orm import Session

from app.auth.access import Access, Principal, authorize_child, lock_child, log_access
from app.auth.deps import current_principal
from app.catalog import current_content_version, get_manifest, is_known_content_version
from app.db import get_db
from app.models import ActivityRun, Child, ChildSession, PracticeAssignment, SignalEvent
from app.practice_assignments import live_assignment
from app.rechecks.service import try_complete as try_complete_recheck
from app.schemas.activity_runs import ActivityRunCreateIn, ActivityRunOut, ActivityRunUpdateIn
from app.scoring.pipeline import recompute_and_replan
from app.start_requests import IdempotencyKey, create_start
from app.week1.gate import is_week1_complete, try_complete_day

router = APIRouter(tags=["activity-runs"])


@router.post(
    "/activity-runs",
    response_model=ActivityRunOut,
    status_code=201,
    responses={409: {"description": "Idempotency-Key conflict"}},
)
def create_activity_run(
    payload: ActivityRunCreateIn,
    request: Request,
    principal: Principal = Depends(current_principal),
    db: Session = Depends(get_db),
    idempotency_key: IdempotencyKey = None,
) -> ActivityRun:
    # Checked up front for a clean 404 instead of letting the FK constraint surface as a
    # raw 500 from a bad/expired session_id.
    session = db.get(ChildSession, payload.session_id)
    if session is None:
        raise HTTPException(status_code=404, detail="Session not found")
    authorize_child(db, principal, session.child_id, Access.PLAY, request)

    if payload.content_version is not None and not is_known_content_version(
        payload.activity, payload.content_version, db=db
    ):
        raise HTTPException(
            status_code=422,
            detail=(
                f"unknown content_version {payload.content_version!r} "
                f"for activity {payload.activity!r}"
            ),
        )
    resolved_content = payload.content_version or current_content_version(payload.activity, db=db)
    if payload.assignment_id is not None:
        assignment = _authorize_assignment(
            db, principal, request, session.child_id, payload.assignment_id
        )
        if (
            payload.activity != assignment.activity
            or payload.activity_version != assignment.activity_version
            or payload.content_version not in (None, assignment.content_version)
        ):
            raise HTTPException(status_code=422, detail="activity does not match assignment")
        resolved_content = assignment.content_version
    return create_start(
        db,
        ActivityRun,
        payload,
        principal,
        idempotency_key,
        defaults={"content_version": resolved_content},
    )


def _authorize_assignment(
    db: Session, principal: Principal, request: Request, child_id: UUID, assignment_id: UUID
) -> PracticeAssignment:
    lock_child(db, child_id)
    assignment = live_assignment(db, child_id, assignment_id)
    if principal.role != "guardian" or assignment is None:
        log_access(db, principal, child_id, Access.PLAY, request, False)
        db.commit()
        raise HTTPException(status_code=403, detail="assigned practice access changed")
    return assignment


def _accepted_response_ids(db: Session, run: ActivityRun) -> list[UUID]:
    return list(
        db.scalars(
            select(SignalEvent.event_id)
            .where(
                SignalEvent.activity_run_id == run.id,
                SignalEvent.activity_version == run.activity_version,
                SignalEvent.event_type == "response",
                SignalEvent.source == "game",
            )
            .order_by(SignalEvent.event_id)
        )
    )


@router.get("/activity-runs/{run_id}/assigned-response-ids", response_model=list[UUID])
def assigned_response_ids(
    run_id: UUID,
    request: Request,
    principal: Principal = Depends(current_principal),
    db: Session = Depends(get_db),
) -> list[UUID]:
    run = db.get(ActivityRun, run_id)
    if run is None or run.assignment_id is None:
        raise HTTPException(status_code=404, detail="assigned activity run not found")
    session = db.get(ChildSession, run.session_id)
    if session is None:
        raise HTTPException(status_code=404, detail="session not found")
    authorize_child(db, principal, session.child_id, Access.PLAY, request)
    _authorize_assignment(db, principal, request, session.child_id, run.assignment_id)
    return _accepted_response_ids(db, run)


def _has_assignment_trials(db: Session, run: ActivityRun) -> bool:
    manifest = get_manifest(run.activity, run.content_version, db=db)
    if manifest is None:
        return False
    count = manifest.timing.get("trial_count")
    if not isinstance(count, int) or count < 1:
        return False
    expected = {uuid5(run.id, f"{run.activity}:response:{index}") for index in range(count)}
    return expected <= set(_accepted_response_ids(db, run))


def _advance_week1_gate(db: Session, run: ActivityRun) -> None:
    # Only week-1 runs carry a day_index; later program activities don't participate in
    # the gate. Idempotent, so it's safe to call on every terminal status, not just the
    # one that happens to finish the day.
    if run.assignment_id is not None:
        return
    session = db.get(ChildSession, run.session_id)
    if session is None:
        return
    if run.day_index is None:
        # Outside week 1, a finished run may complete an open 6-week re-check.
        try_complete_recheck(db, session.child_id, datetime.now(UTC))
        return

    child_id = session.child_id
    # Serialize progress updates for this child so concurrent completions on two
    # different days cannot both trigger the baseline pipeline.
    db.execute(select(Child.id).where(Child.id == child_id).with_for_update(key_share=True))

    if try_complete_day(db, child_id, run.day_index) and is_week1_complete(db, child_id):
        # The pipeline commits the final day, baseline scores and plan together.
        recompute_and_replan(db, child_id, is_baseline=True)
    else:
        db.commit()


@router.patch("/activity-runs/{run_id}", response_model=ActivityRunOut)
def update_activity_run(
    run_id: UUID,
    payload: ActivityRunUpdateIn,
    request: Request,
    principal: Principal = Depends(current_principal),
    db: Session = Depends(get_db),
) -> ActivityRun:
    run = db.get(ActivityRun, run_id)
    if run is None:
        raise HTTPException(status_code=404, detail="Activity run not found")
    owner = db.get(ChildSession, run.session_id)
    if owner is not None:
        authorize_child(db, principal, owner.child_id, Access.PLAY, request)

    if run.assignment_id is not None and owner is not None:
        _authorize_assignment(db, principal, request, owner.child_id, run.assignment_id)
        db.refresh(run)
        if payload.status == "completed" and run.status == "started":
            existing = db.scalar(
                select(ActivityRun.id).where(
                    ActivityRun.assignment_id == run.assignment_id,
                    ActivityRun.status == "completed",
                )
            )
            if existing is not None:
                raise HTTPException(
                    status_code=409, detail="practice assignment is already complete"
                )

            if not _has_assignment_trials(db, run):
                raise HTTPException(
                    status_code=409, detail="assigned practice responses are incomplete"
                )

    if run.status == payload.status:
        # Same terminal status as already recorded: a retried PATCH from an offline
        # client, not a new event. No-op rather than pushing ended_at forward again.
        _advance_week1_gate(db, run)
        return run
    if run.status != "started":
        raise HTTPException(
            status_code=409,
            detail=f"Activity run is already '{run.status}', cannot set to '{payload.status}'",
        )

    # Conditional UPDATE (not run.status = ...; db.commit()) so the WHERE re-checks
    # status="started" atomically at the DB. Closes the race between the read above and
    # this write: if a concurrent request already transitioned this run, rowcount is 0
    # here instead of silently overwriting its status.
    result = cast(
        CursorResult,
        db.execute(
            update(ActivityRun)
            .where(ActivityRun.id == run_id, ActivityRun.status == "started")
            .values(status=payload.status, ended_at=datetime.now(UTC))
        ),
    )
    db.commit()
    db.refresh(run)

    if result.rowcount == 0:
        if run.status == payload.status:
            _advance_week1_gate(db, run)
            return run
        raise HTTPException(
            status_code=409,
            detail=f"Activity run is already '{run.status}', cannot set to '{payload.status}'",
        )
    _advance_week1_gate(db, run)
    return run
