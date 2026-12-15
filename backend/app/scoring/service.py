import uuid
from collections.abc import Callable
from datetime import UTC, datetime
from typing import Final

from sqlalchemy import select
from sqlalchemy.orm import Session

from app.models import ActivityRun, Child, ChildSession, SignalEvent, SkillScore
from app.onboarding.age import age_band
from app.scoring import (
    about_me,
    copy_the_pattern,
    follow_instructions,
    how_does_she_feel,
    level_choice,
    oops_try_again,
    read_and_answer,
    stars_not_clouds,
    story_and_questions,
    watch_the_pond,
    what_would_you_do,
    which_word,
)
from app.scoring.dimensions import SCORED_DIMENSIONS

Extractor = Callable[[list[SignalEvent], uuid.UUID, bool], list[SkillScore]]
BandAwareExtractor = Callable[[list[SignalEvent], uuid.UUID, bool, str | None], list[SkillScore]]

# Week-1 design adopted 2026-10-19 (docs/activity-map-research.md). Activities with no
# extractor on purpose:
# - capture only until a human-validated speech pipeline exists: speak_this_line,
#   name_the_picture, retell_the_story (articulation / expressive_language get no score)
# - context, never scored: sensory_setup (comfort profile), mood (sessions.mood_before/after)
# - deferred out of week 1: wait_for_the_bell, chat_with_a_character
EXTRACTORS: list[tuple[str, Extractor]] = [
    (stars_not_clouds.ACTIVITY, stars_not_clouds.score_stars_not_clouds),
    (watch_the_pond.ACTIVITY, watch_the_pond.score_watch_the_pond),
    (follow_instructions.ACTIVITY, follow_instructions.score_follow_instructions),
    (copy_the_pattern.ACTIVITY, copy_the_pattern.score_copy_the_pattern),
    (story_and_questions.ACTIVITY, story_and_questions.score_story_and_questions),
    (read_and_answer.ACTIVITY, read_and_answer.score_read_and_answer),
    (which_word.ACTIVITY, which_word.score_which_word),
    (how_does_she_feel.ACTIVITY, how_does_she_feel.score_how_does_she_feel),
    (what_would_you_do.ACTIVITY, what_would_you_do.score_what_would_you_do),
    (oops_try_again.ACTIVITY, oops_try_again.score_oops_try_again),
    (level_choice.ACTIVITY, level_choice.score_level_choice),
]

# Extractors whose confidence caps depend on the child's age band.
BAND_AWARE_EXTRACTORS: list[tuple[str, BandAwareExtractor]] = [
    (about_me.ACTIVITY, about_me.score_about_me),
]

# [DP] self_confidence facet weights by age band (report: 20/40/40 for 5-7, interpolated
# for 8-10, 33/33/33 for 11-12). Self-report is weighted least where it is least valid.
# Renormalised over the facets actually present; each facet stays visible in evidence.
SELF_CONFIDENCE_FACET_WEIGHTS: Final[dict[str, dict[str, float]]] = {
    "5_7": {"about_me": 0.2, "oops_try_again": 0.4, "level_choice": 0.4},
    "8_10": {"about_me": 0.27, "oops_try_again": 0.365, "level_choice": 0.365},
    "11_12": {"about_me": 1 / 3, "oops_try_again": 1 / 3, "level_choice": 1 / 3},
}
# Unknown band: the most conservative (lowest self-report) weighting.
DEFAULT_FACET_BAND = "5_7"


def combine_components(
    components: list[SkillScore], weights_by_activity: dict[str, float] | None = None
) -> SkillScore:
    """One score per dimension. Several tasks can feed a dimension (working_memory from
    copy_the_pattern + follow_instructions, auditory_comprehension from story_and_questions
    + follow_instructions, self_confidence from its three facets); writing them as separate
    rows left the plan engine reading whichever happened to sort last.

    [DP] Default: score = confidence-weighted mean of the components; confidence = the
    confidence-weighted mean of the component confidences, so it lies between the weakest
    and strongest component. `weights_by_activity` replaces the confidence weights with
    pre-declared ones (self_confidence facets). No Spearman-Brown gain is claimed across
    *different* tasks (they are not parallel forms); repeats of the same task already get
    it through pooled trials. Every component is kept in evidence (rule #7)."""
    if len(components) == 1:
        return components[0]

    first = components[0]
    if weights_by_activity is not None:
        raw = [weights_by_activity.get(str(c.evidence.get("activity")), 0.0) for c in components]
        method = "composite_v1_declared_weights"
    else:
        raw = [c.confidence for c in components]
        method = "composite_v1"
    total = sum(raw)
    weights = [w / total for w in raw] if total > 0 else [1 / len(components)] * len(components)

    score = sum(w * c.score for w, c in zip(weights, components, strict=True))
    confidence = sum(w * c.confidence for w, c in zip(weights, components, strict=True))
    return SkillScore(
        child_id=first.child_id,
        dimension=first.dimension,
        score=round(score, 1),
        confidence=round(confidence, 2),
        is_baseline=first.is_baseline,
        evidence={
            "method": method,
            "components": [
                {
                    "activity": c.evidence.get("activity"),
                    "score": c.score,
                    "confidence": c.confidence,
                    "weight": round(w, 3),
                    "evidence": c.evidence,
                }
                for w, c in zip(weights, components, strict=True)
            ],
        },
    )


def child_age_band(db: Session, child_id: uuid.UUID) -> str | None:
    child = db.get(Child, child_id)
    if child is None:
        return None
    return age_band(child.date_of_birth, datetime.now(UTC).date())


def recompute_scores(
    db: Session,
    child_id: uuid.UUID,
    is_baseline: bool = False,
    *,
    recheck_id: uuid.UUID | None = None,
) -> list[SkillScore]:
    band = child_age_band(db, child_id)

    def events_for(activity: str) -> list[SignalEvent]:
        return list(
            db.scalars(
                select(SignalEvent).where(
                    SignalEvent.child_id == child_id,
                    SignalEvent.activity == activity,
                    # Agent-sourced events are provisional (decision log 2026-09-29): they
                    # never feed a skill score until validated against human ratings.
                    SignalEvent.source == "game",
                    ~select(ActivityRun.id)
                    .where(
                        ActivityRun.id == SignalEvent.activity_run_id,
                        ActivityRun.assignment_id.is_not(None),
                    )
                    .exists(),
                )
            ).all()
        )

    low_mood = set(
        db.scalars(
            select(ChildSession.id).where(
                ChildSession.child_id == child_id,
                ChildSession.mood_before <= oops_try_again.LOW_MOOD,
            )
        ).all()
    )

    produced: list[tuple[str, SkillScore]] = []
    for activity, extractor in EXTRACTORS:
        if activity == oops_try_again.ACTIVITY:
            # Mood is context for this facet only (2026-10-19 report).
            scored = oops_try_again.score_oops_try_again(
                events_for(activity), child_id, is_baseline, low_mood_sessions=low_mood
            )
        else:
            scored = extractor(events_for(activity), child_id, is_baseline)
        produced += [(activity, s) for s in scored]
    for activity, band_extractor in BAND_AWARE_EXTRACTORS:
        produced += [
            (activity, s) for s in band_extractor(events_for(activity), child_id, is_baseline, band)
        ]

    by_dimension: dict[str, list[SkillScore]] = {}
    for activity, score in produced:
        if score.dimension not in SCORED_DIMENSIONS:
            raise ValueError(
                f"{activity} produced a score for {score.dimension!r}, which is not a "
                "scored dimension (app/scoring/dimensions.py)"
            )
        by_dimension.setdefault(score.dimension, []).append(score)

    facet_weights = SELF_CONFIDENCE_FACET_WEIGHTS[band or DEFAULT_FACET_BAND]
    new_scores = [
        combine_components(
            parts, weights_by_activity=facet_weights if dimension == "self_confidence" else None
        )
        for dimension, parts in by_dimension.items()
    ]
    for score in new_scores:
        score.recheck_id = recheck_id
    db.add_all(new_scores)
    db.flush()
    return new_scores
