from uuid import UUID

from fastapi import APIRouter, Depends, HTTPException, Request
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.auth.access import Access, Principal, lock_child, log_access
from app.auth.deps import child_access
from app.db import get_db
from app.models import CareTeamGrant
from app.plan_engine.service import current_plan, replace_active_plan, serialize_plan
from app.schemas.plans import PlanOut, PlanOverrideIn

router = APIRouter(tags=["plans"])


@router.get(
    "/children/{child_id}/plan",
    response_model=PlanOut,
    dependencies=[Depends(child_access(Access.VIEW))],
)
def get_plan(child_id: UUID, db: Session = Depends(get_db)) -> PlanOut:
    plan = current_plan(db, child_id)
    if plan is None:
        raise HTTPException(status_code=404, detail="No active plan for this child")
    return serialize_plan(db, plan)


@router.put("/children/{child_id}/plan", response_model=PlanOut)
def override_plan(
    child_id: UUID,
    override: PlanOverrideIn,
    request: Request,
    principal: Principal = Depends(child_access(Access.CLINICAL)),
    db: Session = Depends(get_db),
) -> PlanOut:
    # Rule #8: plan overrides require a human action and must be logged. This endpoint IS
    # that human action: created_by names the role, the rationale names the person, and
    # the access log holds the request.
    lock_child(db, child_id)
    if (
        principal.role == "therapist"
        and db.scalar(
            select(CareTeamGrant.id)
            .where(
                CareTeamGrant.child_id == child_id,
                CareTeamGrant.user_id == principal.user_id,
                CareTeamGrant.role == "therapist",
                CareTeamGrant.revoked_at.is_(None),
            )
            .limit(1)
        )
        is None
    ):
        log_access(db, principal, child_id, Access.CLINICAL, request, False)
        db.commit()
        raise HTTPException(status_code=403, detail="no access to this child")
    reason = override.rationale.get("reason", override.rationale.get("note"))
    if not isinstance(reason, str) or not 1 <= len(reason.strip()) <= 1000:
        raise HTTPException(status_code=422, detail="a written reason is required")
    modules = {module.module: module.weight for module in override.modules}
    rationale = {
        **override.rationale,
        "reason": reason.strip(),
        "overridden_by": str(principal.user_id) if principal.user_id else None,
        "overridden_by_role": principal.role,
    }
    plan = replace_active_plan(
        db, child_id, modules=modules, rationale=rationale, created_by="therapist"
    )
    db.commit()
    db.refresh(plan)
    return serialize_plan(db, plan)
