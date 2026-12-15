"""Review queues for the owner's team (rule #8): safety flags and support signals that
wait for a human. Listing a queue shows only ids and rule names; opening a flag's
child data goes through the per-child access check, so it is in the audit log."""

from datetime import UTC, datetime
from typing import Literal
from uuid import UUID

from fastapi import APIRouter, Depends, HTTPException, Query, Request
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.auth.access import Access, Principal, authorize_child
from app.auth.admin import lock_admin_accounts
from app.auth.deps import require_roles
from app.db import get_db
from app.models import AdminAction, SafetyFlag, SupportSignal
from app.schemas.reviews import SafetyFlagOut, SafetyFlagReviewIn
from app.schemas.support import SupportSignalOut

router = APIRouter(tags=["reviews"])

admin_only = require_roles("admin")

# open -> reviewed (looked at, no action) | referred (a human contacted the family or a
# service) | dismissed (not a concern). A closed flag can be reopened by a new one only.
ALLOWED = {"open": {"reviewed", "referred", "dismissed"}, "reviewed": {"referred", "dismissed"}}


@router.get("/safety-flags", response_model=list[SafetyFlagOut])
def list_safety_flags(
    status: Literal["open", "reviewed", "referred", "dismissed"] = "open",
    limit: int = Query(default=50, ge=1, le=200),
    _principal: Principal = Depends(admin_only),
    db: Session = Depends(get_db),
) -> list[SafetyFlagOut]:
    rows = db.scalars(
        select(SafetyFlag)
        .where(SafetyFlag.status == status)
        .order_by(SafetyFlag.created_at)
        .limit(limit)
    ).all()
    return [SafetyFlagOut.model_validate(r) for r in rows]


@router.patch("/safety-flags/{flag_id}", response_model=SafetyFlagOut)
def review_safety_flag(
    flag_id: UUID,
    body: SafetyFlagReviewIn,
    request: Request,
    principal: Principal = Depends(admin_only),
    db: Session = Depends(get_db),
) -> SafetyFlagOut:
    flag = db.get(SafetyFlag, flag_id)
    if flag is None:
        raise HTTPException(status_code=404, detail="flag not found")
    authorize_child(db, principal, flag.child_id, Access.CLINICAL, request)
    if not principal.is_system:
        lock_admin_accounts(db, principal)
    flag = db.get(SafetyFlag, flag_id, with_for_update=True, populate_existing=True)
    if flag is None:
        raise HTTPException(status_code=404, detail="flag not found")
    if body.status not in ALLOWED.get(flag.status, set()):
        raise HTTPException(
            status_code=409, detail=f"cannot move a {flag.status} flag to {body.status}"
        )
    if principal.user_id is not None:
        db.add(
            AdminAction(
                admin_id=principal.user_id,
                target_id=flag.id,
                action="safety_flag_reviewed",
                previous_status=flag.status,
                new_status=body.status,
            )
        )
    flag.status = body.status
    flag.reviewer_id = principal.user_id
    flag.evidence = {
        **flag.evidence,
        "reviews": [
            *flag.evidence.get("reviews", []),
            {
                "status": body.status,
                "note": body.note,
                "by": str(principal.user_id) if principal.user_id else None,
                "at": datetime.now(UTC).isoformat(),
            },
        ],
    }
    db.commit()
    db.refresh(flag)
    return SafetyFlagOut.model_validate(flag)


@router.get("/support-signals", response_model=list[SupportSignalOut])
def support_signal_queue(
    status: Literal["pending_review", "confirmed", "dismissed"] = "pending_review",
    limit: int = Query(default=50, ge=1, le=200),
    _principal: Principal = Depends(admin_only),
    db: Session = Depends(get_db),
) -> list[SupportSignalOut]:
    rows = db.scalars(
        select(SupportSignal)
        .where(SupportSignal.status == status)
        .order_by(SupportSignal.created_at)
        .limit(limit)
    ).all()
    return [SupportSignalOut.model_validate(r) for r in rows]
