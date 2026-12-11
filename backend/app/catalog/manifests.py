"""Versioned activity and stimulus catalog manifests (B2).

Each playable activity has an immutable manifest keyed by `(activity, content_version)`.
When a new content version is published, older versions stay in `MANIFESTS` so any
in-progress `ActivityRun` pinned to an older `content_version` continues to resume with
its original stimuli, assets, and timing.

Review status tags follow the Dec 4 handoff notes:
- `stars_not_clouds` uses symbolic Star/Cloud stimuli (approved baseline).
- `watch_the_pond` and `which_word` carry `provisional_pending_content_review` until the
  content team signs off on approved picture/audio contrasts and Pond timing/distractors
  (see `docs/content-review-checklist.md`).
"""

from __future__ import annotations

from copy import deepcopy
from typing import Any

from sqlalchemy import select
from sqlalchemy.orm import Session

from app.models.content import ActivityContentVersion
from app.schemas.catalog import ActivityManifestOut

CURRENT_CONTENT_VERSIONS: dict[str, str] = {
    "stars_not_clouds": "2026.12.1",
    "watch_the_pond": "2026.12.1",
    "which_word": "2026.12.1",
    "copy_the_pattern": "2026.12.1",
}

MANIFESTS: dict[tuple[str, str], dict[str, Any]] = {
    ("stars_not_clouds", "2026.12.1"): {
        "activity": "stars_not_clouds",
        "activity_version": "2.0.0",
        "content_version": "2026.12.1",
        "review_status": "approved",
        "locales": ["en", "ur", "ur-Latn"],
        "timing": {
            "trial_count": 80,
            "go_count": 60,
            "nogo_count": 20,
            "stimulus_ms_by_age_band": {"5_7": 750, "8_10": 500, "11_12": 500},
            "inter_trial_gap_ms": 350,
            "pause_allowed": True,
        },
        "assets": {
            "go_stimulus": {"key": "star", "kind": "vector_icon"},
            "nogo_stimulus": {"key": "cloud", "kind": "vector_icon"},
        },
        "trial_schema": {
            "event_types": ["response", "quit", "skip"],
            "response_fields": {
                "trial_type": "go|nogo",
                "responded": "bool",
                "reaction_ms": "int|null",
            },
            "deterministic_id_namespace": "run_id",
            "response_id_template": "stars_not_clouds:response:{index}",
            "quit_id_template": "stars_not_clouds:quit",
        },
    },
    ("watch_the_pond", "2026.12.1"): {
        "activity": "watch_the_pond",
        "activity_version": "2.0.0",
        "content_version": "2026.12.1",
        "review_status": "provisional_pending_content_review",
        "locales": ["en", "ur", "ur-Latn"],
        "timing": {
            "trial_count": 120,
            "buckets": 2,
            "targets_per_bucket": 15,
            "nontargets_per_bucket": 45,
            "stimulus_ms": 1200,
            "inter_trial_gap_ms": 400,
            "distractor_interval": 10,
            "set_a_seed": 379,
            "set_a_distractor_offset": 3,
            "set_b_seed": 821,
            "set_b_distractor_offset": 7,
            "second_set_min_day": 6,
            "pause_allowed": True,
        },
        "assets": {
            "target": {"key": "fish", "kind": "styled_card"},
            "nontarget": {"key": "leaf", "kind": "styled_card"},
            "distractor": {"key": "bird", "kind": "visual_popup"},
        },
        "trial_schema": {
            "event_types": ["response", "quit", "skip"],
            "response_fields": {
                "trial_type": "target|nontarget",
                "responded": "bool",
                "reaction_ms": "int|null",
                "time_bucket": "int",
                "distractor": "bool",
            },
            "deterministic_id_namespace": "run_id",
            "response_id_template": "watch_the_pond:response:{index}",
            "quit_id_template": "watch_the_pond:quit",
        },
    },
    ("which_word", "2026.12.1"): {
        "activity": "which_word",
        "activity_version": "1.0.0",
        "content_version": "2026.12.1",
        "review_status": "provisional_pending_content_review",
        "locales": ["en", "ur", "ur-Latn"],
        "timing": {
            "trial_count": 20,
            "rounds": 4,
            "prompt_locale": "en",
            "replay_allowed": True,
            "pause_allowed": True,
        },
        "assets": {
            "audio_base_path": "assets/which_word",
            "pairs": [
                {
                    "first": "cat",
                    "second": "bat",
                    "contrast": "k/b_initial",
                    "first_audio": "assets/which_word/cat.wav",
                    "second_audio": "assets/which_word/bat.wav",
                },
                {
                    "first": "coat",
                    "second": "goat",
                    "contrast": "k/g_voicing",
                    "first_audio": "assets/which_word/coat.wav",
                    "second_audio": "assets/which_word/goat.wav",
                },
                {
                    "first": "bear",
                    "second": "pear",
                    "contrast": "b/p_voicing",
                    "first_audio": "assets/which_word/bear.wav",
                    "second_audio": "assets/which_word/pear.wav",
                },
                {
                    "first": "chair",
                    "second": "hair",
                    "contrast": "ch/h_initial",
                    "first_audio": "assets/which_word/chair.wav",
                    "second_audio": "assets/which_word/hair.wav",
                },
                {
                    "first": "light",
                    "second": "kite",
                    "contrast": "l/k_initial",
                    "first_audio": "assets/which_word/light.wav",
                    "second_audio": "assets/which_word/kite.wav",
                },
            ],
        },
        "trial_schema": {
            "event_types": ["response", "quit", "skip"],
            "response_fields": {
                "target": "str",
                "selected": "str",
                "reaction_ms": "int",
            },
            "deterministic_id_namespace": "run_id",
            "response_id_template": "which_word:response:{index}",
            "quit_id_template": "which_word:quit",
        },
    },
    ("copy_the_pattern", "2026.12.1"): {
        "activity": "copy_the_pattern",
        "activity_version": "1.0.0",
        "content_version": "2026.12.1",
        "review_status": "provisional_pending_content_review",
        "locales": ["en", "ur", "ur-Latn"],
        "timing": {
            "trial_count": 10,
            "grid_size": 9,
            "lengths": [2, 2, 3, 3, 4, 4, 5, 5, 6, 6],
            "highlight_ms": 650,
            "inter_step_gap_ms": 250,
            "set_a_seed": 419,
            "set_b_seed": 733,
            "second_set_min_day": 7,
            "pause_allowed": True,
        },
        "assets": {
            "grid_cols": 3,
            "grid_rows": 3,
            "tile_kind": "styled_block",
        },
        "trial_schema": {
            "event_types": ["response", "quit", "skip"],
            "response_fields": {
                "sequence_length": "int",
                "correct_order": "bool",
            },
            "deterministic_id_namespace": "run_id",
            "response_id_template": "copy_the_pattern:response:{index}",
            "quit_id_template": "copy_the_pattern:quit",
        },
    },
}


def _manifest_from_db_row(row: ActivityContentVersion) -> ActivityManifestOut:
    return ActivityManifestOut.model_validate(
        {
            "activity": row.activity,
            "activity_version": row.activity_version,
            "content_version": row.content_version,
            "review_status": "approved",
            "locales": deepcopy(row.locales),
            "timing": deepcopy(row.timing),
            "assets": deepcopy(row.assets),
            "trial_schema": deepcopy(row.trial_schema),
        }
    )


def _latest_db_published(db: Session, activity: str) -> ActivityContentVersion | None:
    return db.scalar(
        select(ActivityContentVersion)
        .where(
            ActivityContentVersion.activity == activity,
            ActivityContentVersion.status == "published",
        )
        .order_by(
            ActivityContentVersion.published_at.desc(),
            ActivityContentVersion.created_at.desc(),
            ActivityContentVersion.id,
        )
        .limit(1)
    )


def current_content_version(activity: str, db: Session | None = None) -> str | None:
    if db is not None:
        row = _latest_db_published(db, activity)
        if row is not None:
            return row.content_version
    return CURRENT_CONTENT_VERSIONS.get(activity)


def is_known_content_version(
    activity: str, content_version: str, db: Session | None = None
) -> bool:
    if (activity, content_version) in MANIFESTS:
        return True
    if db is not None:
        exists = db.scalar(
            select(ActivityContentVersion.id).where(
                ActivityContentVersion.activity == activity,
                ActivityContentVersion.content_version == content_version,
                ActivityContentVersion.status == "published",
            )
        )
        return exists is not None
    return False


def get_manifest(
    activity: str, content_version: str | None = None, db: Session | None = None
) -> ActivityManifestOut | None:
    if db is not None:
        if content_version is None:
            row = _latest_db_published(db, activity)
            if row is not None:
                return _manifest_from_db_row(row)
        else:
            row = db.scalar(
                select(ActivityContentVersion).where(
                    ActivityContentVersion.activity == activity,
                    ActivityContentVersion.content_version == content_version,
                    ActivityContentVersion.status == "published",
                )
            )
            if row is not None:
                return _manifest_from_db_row(row)
    version = CURRENT_CONTENT_VERSIONS.get(activity) if content_version is None else content_version
    if version is None:
        return None
    raw = MANIFESTS.get((activity, version))
    if raw is None:
        return None
    return ActivityManifestOut.model_validate(deepcopy(raw))


def list_current_manifests(db: Session | None = None) -> list[ActivityManifestOut]:
    activities = list(CURRENT_CONTENT_VERSIONS.keys())
    if db is not None:
        extra = db.scalars(
            select(ActivityContentVersion.activity)
            .where(ActivityContentVersion.status == "published")
            .distinct()
        ).all()
        for act in extra:
            if act not in activities:
                activities.append(act)
    items: list[ActivityManifestOut] = []
    for activity in activities:
        manifest = get_manifest(activity, None, db=db)
        if manifest is not None:
            items.append(manifest)
    return items
