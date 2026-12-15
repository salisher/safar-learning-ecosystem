"""The one place a recompute happens: scores -> comfort-pattern check -> plan -> safety
flags. Both triggers (POST /children/{id}/score and the moment week 1 completes) go
through here, so `flag_serious_signals()` really does run after every recompute
(decision log 2026-10-05) instead of nowhere.
"""

import uuid

from sqlalchemy.orm import Session

from app.models import Child, Plan, SkillScore
from app.plan_engine.service import regenerate_plan
from app.safety.service import flag_serious_signals
from app.scoring.service import recompute_scores
from app.support.patterns import detect_comfort_patterns


def recompute_and_replan(
    db: Session,
    child_id: uuid.UUID,
    is_baseline: bool = False,
    *,
    recheck_id: uuid.UUID | None = None,
) -> tuple[list[SkillScore], Plan]:
    scores = recompute_scores(db, child_id, is_baseline=is_baseline, recheck_id=recheck_id)
    # Opens a pending signal at most; a human has to confirm it before it can reach a plan.
    detect_comfort_patterns(db, child_id)
    plan = regenerate_plan(db, child_id)
    db.commit()
    # Safety flags need a real child row (FK) and only ever queue a human review (rule #8).
    if db.get(Child, child_id) is not None:
        flag_serious_signals(db, child_id)
    return scores, plan
