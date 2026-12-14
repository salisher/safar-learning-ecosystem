"""Scheduled event contracts that have no published play manifest yet."""

from sqlalchemy.orm import Session

from app.catalog.manifests import get_manifest, list_current_manifests
from app.schemas.catalog import CatalogEntryOut, CatalogOnlyActivityOut

CATALOG_ONLY = {
    item.activity: item
    for item in (
        CatalogOnlyActivityOut(
            activity="sensory_setup",
            activity_version="1.0.0",
            events={"setting_changed": {"setting": "str", "value": "str", "context?": "str"}},
            media_requirements="Comfort settings. No media capture.",
        ),
        CatalogOnlyActivityOut(
            activity="how_does_she_feel",
            activity_version="2.0.0",
            events={"response": {"target": "emotion", "selected": "emotion", "reaction_ms": "int"}},
            media_requirements="Illustrated faces in sets A and B.",
        ),
        CatalogOnlyActivityOut(
            activity="story_and_questions",
            activity_version="1.1.0",
            events={
                "response": {
                    "correct": "bool",
                    "question_type": "literal|inferential",
                    "social": "bool",
                    "after_replay": "bool",
                },
                "hint": {},
            },
            media_requirements="Story playback. A hint records the one allowed replay.",
        ),
        CatalogOnlyActivityOut(
            activity="copy_the_pattern",
            activity_version="1.0.0",
            events={"response": {"sequence_length": "int", "correct_order": "bool"}},
            media_requirements="Visual block sequences.",
        ),
        CatalogOnlyActivityOut(
            activity="follow_instructions",
            activity_version="1.1.0",
            events={
                "response (vocab_check)": {"phase": "vocab_check", "correct": "bool"},
                "response (trial)": {
                    "n_steps": "int",
                    "steps_followed": "int",
                    "reaction_ms": "int",
                },
                "hint": {},
            },
            media_requirements="Spoken instructions and vocabulary pre-check. Hint records a repeat request.",
        ),
        CatalogOnlyActivityOut(
            activity="oops_try_again",
            activity_version="1.1.0",
            events={
                "retry": {"setback_id": "str", "time_to_retry_ms": "int"},
                "quit": {"setback_id": "str"},
                "skip": {"setback_id": "str"},
            },
            media_requirements="Tower play with setbacks. No media capture.",
        ),
        CatalogOnlyActivityOut(
            activity="level_choice",
            activity_version="1.0.0",
            events={
                "response (round)": {
                    "phase": "round",
                    "level": "practice|fun|big_challenge",
                    "success": "bool",
                },
                "response (choice)": {
                    "phase": "choice",
                    "choice_point": "int",
                    "chosen_level": "practice|fun|big_challenge",
                    "door_position": "int",
                },
            },
            media_requirements="Tower rounds and choice doors. No media capture.",
        ),
        CatalogOnlyActivityOut(
            activity="speak_this_line",
            activity_version="1.0.0",
            events={
                "audio_captured": {
                    "storage_key": "str",
                    "duration_ms": "int",
                    "onset_latency_ms": "int",
                },
                "skip": {},
            },
            media_requirements="Sentence prompts and child audio. Offer a neutral skip without consent.",
            requires_audio_consent=True,
        ),
        CatalogOnlyActivityOut(
            activity="name_the_picture",
            activity_version="1.0.0",
            events={
                "response": {"item_id": "str", "reaction_ms": "int"},
                "audio_captured": {"storage_key": "str", "item_id": "str"},
            },
            media_requirements="Picture cards with target phonemes and child audio. Offer a neutral skip without consent.",
            requires_audio_consent=True,
        ),
        CatalogOnlyActivityOut(
            activity="what_would_you_do",
            activity_version="1.0.0",
            events={
                "response": {
                    "scene_id": "str",
                    "context_type": "str",
                    "chosen_function": "assertive_prosocial|help_seeking|withdraw|retaliate",
                    "intent?": "accident|on_purpose|dont_know",
                }
            },
            media_requirements="Social scenes. Published scenes and a reviewer-approved rubric are pending.",
        ),
        CatalogOnlyActivityOut(
            activity="about_me",
            activity_version="1.0.0",
            events={"response": {"item_id": "str", "choice": "a|b"}},
            media_requirements="Two-picture items. Authored items and reviewed choice keys are pending.",
        ),
        CatalogOnlyActivityOut(
            activity="read_and_answer",
            activity_version="2.0.0",
            events={
                "response (decoding_probe)": {
                    "phase": "decoding_probe",
                    "level": "none|letter|word|sentence|story",
                },
                "response (passage)": {
                    "phase": "passage",
                    "correct": "bool",
                    "time_on_task_ms": "int",
                },
                "hint": {},
            },
            media_requirements="Decoding probe, reading passages and tap-to-hear words.",
        ),
        CatalogOnlyActivityOut(
            activity="retell_the_story",
            activity_version="1.0.0",
            events={"audio_captured": {"storage_key": "str", "duration_ms": "int"}},
            media_requirements="Six story pictures and child audio. Offer a neutral skip without consent.",
            requires_audio_consent=True,
        ),
    )
}


def get_catalog_entry(
    activity: str, content_version: str | None, db: Session | None = None
) -> CatalogEntryOut | None:
    manifest = get_manifest(activity, content_version, db=db)
    if manifest is not None or content_version is not None:
        return manifest
    return CATALOG_ONLY.get(activity)


def list_catalog_entries(db: Session | None = None) -> list[CatalogEntryOut]:
    published = list_current_manifests(db=db)
    published_keys = {manifest.activity for manifest in published}
    return [*published, *(item for key, item in CATALOG_ONLY.items() if key not in published_keys)]
