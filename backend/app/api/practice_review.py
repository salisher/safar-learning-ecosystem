from datetime import datetime
from uuid import UUID

from fastapi import APIRouter, Depends
from pydantic import BaseModel
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.auth.access import Access
from app.auth.deps import child_access
from app.db import get_db
from app.models import Plan, Recheck, SkillScore
from app.plan_engine.service import modules_for_plan
from app.schemas.plans import PlanModuleOut

router = APIRouter(tags=["practice review"])


class PracticeScore(BaseModel):
    dimension: str
    score: float


class PracticePlanVersion(BaseModel):
    version: int
    status: str
    created_at: datetime
    modules: list[PlanModuleOut]
    reason: str | None


class PracticeReviewOut(BaseModel):
    baseline: list[PracticeScore]
    latest_recheck_at: datetime | None
    latest_recheck: list[PracticeScore]
    plan_history: list[PracticePlanVersion]


@router.get(
    "/children/{child_id}/practice-review",
    response_model=PracticeReviewOut,
    dependencies=[Depends(child_access(Access.CLINICAL, roles=("therapist",)))],
)
def practice_review(
    child_id: UUID,
    db: Session = Depends(get_db),
) -> PracticeReviewOut:
    recheck = db.scalar(
        select(Recheck)
        .where(Recheck.child_id == child_id, Recheck.completed_at.is_not(None))
        .order_by(Recheck.sequence.desc())
        .limit(1)
    )
    baseline: dict[str, PracticeScore] = {}
    rows = db.scalars(
        select(SkillScore)
        .where(SkillScore.child_id == child_id, SkillScore.is_baseline.is_(True))
        .order_by(SkillScore.computed_at.desc(), SkillScore.id)
    )
    for score in rows:
        baseline.setdefault(
            score.dimension, PracticeScore(dimension=score.dimension, score=score.score)
        )
    latest = (
        []
        if recheck is None
        else [
            PracticeScore(dimension=score.dimension, score=score.score)
            for score in db.scalars(
                select(SkillScore)
                .where(SkillScore.child_id == child_id, SkillScore.recheck_id == recheck.id)
                .order_by(SkillScore.dimension)
            )
        ]
    )
    history = []
    for plan in db.scalars(
        select(Plan)
        .where(Plan.child_id == child_id, Plan.status.in_(("active", "superseded")))
        .order_by(Plan.version.desc())
    ):
        reason = plan.rationale.get("reason", plan.rationale.get("note"))
        history.append(
            PracticePlanVersion(
                version=plan.version,
                status=plan.status,
                created_at=plan.created_at,
                modules=[
                    PlanModuleOut(module=key, weight=weight)
                    for key, weight in modules_for_plan(db, plan).items()
                ],
                reason=reason if isinstance(reason, str) else None,
            )
        )
    return PracticeReviewOut(
        baseline=list(baseline.values()),
        latest_recheck_at=recheck.completed_at if recheck is not None else None,
        latest_recheck=latest,
        plan_history=history,
    )
