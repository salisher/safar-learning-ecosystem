from uuid import UUID

from fastapi import APIRouter, Depends, HTTPException, Request
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.auth.access import Access, Principal, authorize_child
from app.auth.admin import lock_admin_accounts
from app.auth.deps import child_access, current_principal
from app.db import get_db
from app.models import AdminAction, Child, SupportSignal
from app.schemas.support import SupportSignalIn, SupportSignalOut, SupportSignalReviewIn
from app.support.service import InvalidTransition, create_signal, review_signal

router = APIRouter(tags=["support-signals"])

# The caller's role is the signal's origin and the caller is its submitter; the reviewer
# is whoever signs the review (a therapist on the child's care team, or the admin team).
# The body's origin / submitted_by / reviewer_id are only honoured for the internal
# system principal.


@router.post("/children/{child_id}/support-signals", response_model=SupportSignalOut)
def raise_support_signal(
    child_id: UUID,
    body: SupportSignalIn,
    principal: Principal = Depends(child_access(Access.VIEW)),
    db: Session = Depends(get_db),
) -> SupportSignalOut:
    if db.get(Child, child_id) is None:
        raise HTTPException(status_code=404, detail="child not found")
    if not principal.is_system and body.origin != principal.role:
        raise HTTPException(
            status_code=403, detail=f"a {principal.role} can't raise a signal as {body.origin}"
        )
    signal = create_signal(
        db,
        child_id,
        kind=body.kind,
        origin=body.origin,
        submitted_by=principal.user_id if not principal.is_system else body.submitted_by,
        note=body.note,
        evidence=body.details,
    )
    db.commit()
    db.refresh(signal)
    return SupportSignalOut.model_validate(signal)


@router.get(
    "/children/{child_id}/support-signals",
    response_model=list[SupportSignalOut],
    dependencies=[Depends(child_access(Access.VIEW))],
)
def list_support_signals(child_id: UUID, db: Session = Depends(get_db)) -> list[SupportSignalOut]:
    rows = db.scalars(
        select(SupportSignal)
        .where(SupportSignal.child_id == child_id)
        .order_by(SupportSignal.created_at)
    ).all()
    return [SupportSignalOut.model_validate(row) for row in rows]


@router.patch("/support-signals/{signal_id}", response_model=SupportSignalOut)
def review_support_signal(
    signal_id: UUID,
    body: SupportSignalReviewIn,
    request: Request,
    principal: Principal = Depends(current_principal),
    db: Session = Depends(get_db),
) -> SupportSignalOut:
    signal = db.get(SupportSignal, signal_id)
    if signal is None:
        raise HTTPException(status_code=404, detail="support signal not found")
    authorize_child(db, principal, signal.child_id, Access.CLINICAL, request)
    if principal.role == "admin":
        lock_admin_accounts(db, principal)
    signal = db.get(SupportSignal, signal_id, with_for_update=True, populate_existing=True)
    if signal is None:
        raise HTTPException(status_code=404, detail="support signal not found")
    previous_status = signal.status
    reviewer_id = principal.user_id if not principal.is_system else body.reviewer_id
    if reviewer_id is None:
        raise HTTPException(status_code=422, detail="a review must name its reviewer")
    try:
        review_signal(db, signal, status=body.status, reviewer_id=reviewer_id)
    except InvalidTransition as exc:
        raise HTTPException(status_code=409, detail=str(exc)) from exc
    if principal.role == "admin":
        db.add(
            AdminAction(
                admin_id=reviewer_id,
                target_id=signal.id,
                action="support_signal_reviewed",
                previous_status=previous_status,
                new_status=signal.status,
            )
        )
    db.commit()
    db.refresh(signal)
    return SupportSignalOut.model_validate(signal)
