"""B2 tests for versioned activity/stimulus catalog and content_version pinning."""

from copy import deepcopy
from datetime import UTC, datetime
from uuid import UUID, uuid5

import pytest
from fastapi.testclient import TestClient

from app.catalog import manifests
from app.main import app
from app.week1.schedule import SCHEDULE, TOWER_MINI_GAME
from tests.fixtures.auth import world

pytestmark = pytest.mark.auth
client = TestClient(app)


def test_catalog_lists_and_reads_current_manifests() -> None:
    with world(client) as w:
        auth = w.h("parent_a")
        listed = client.get("/catalog/activities", headers=auth)
        assert listed.status_code == 200
        by_activity = {item["activity"]: item for item in listed.json()}
        scheduled = {activity for day in SCHEDULE.values() for activity in day}
        assert set(by_activity) == scheduled
        assert len(by_activity) == len(listed.json())
        assert set(TOWER_MINI_GAME) <= scheduled
        published = {
            key for key, item in by_activity.items() if item["content_version"] is not None
        }
        assert published == {
            "stars_not_clouds",
            "watch_the_pond",
            "which_word",
            "copy_the_pattern",
        }
        assert by_activity["follow_instructions"]["activity_version"] == "1.1.0"
        assert by_activity["story_and_questions"]["activity_version"] == "1.1.0"
        assert by_activity["oops_try_again"]["activity_version"] == "1.1.0"
        for key in scheduled - published:
            item = by_activity[key]
            assert item["availability"] == "catalog_only"
            assert item["review_status"] == "unpublished"
            assert item["locales"] == []
            assert item["requires_audio_consent"] == (
                key in {"speak_this_line", "name_the_picture", "retell_the_story"}
            )
            detail = client.get(f"/catalog/activities/{key}", headers=auth)
            assert detail.status_code == 200
            assert detail.json() == item
            versioned = client.get(
                f"/catalog/activities/{key}",
                params={"content_version": "2026.12.1"},
                headers=auth,
            )
            assert versioned.status_code == 404

        word = client.get("/catalog/activities/which_word", headers=auth)
        assert word.status_code == 200
        body = word.json()
        assert body["activity_version"] == "1.0.0"
        assert body["content_version"] == "2026.12.1"
        assert body["locales"] == ["en", "ur", "ur-Latn"]
        assert len(body["assets"]["pairs"]) == 5
        assert body["timing"]["replay_allowed"] is True

        copy = client.get("/catalog/activities/copy_the_pattern", headers=auth)
        assert copy.status_code == 200
        copy_body = copy.json()
        assert copy_body["activity_version"] == "1.0.0"
        assert copy_body["content_version"] == "2026.12.1"
        assert copy_body["review_status"] == "provisional_pending_content_review"
        assert copy_body["locales"] == ["en", "ur", "ur-Latn"]
        assert copy_body["timing"]["trial_count"] == 10
        assert copy_body["timing"]["grid_size"] == 9
        assert copy_body["timing"]["lengths"] == [2, 2, 3, 3, 4, 4, 5, 5, 6, 6]
        assert copy_body["trial_schema"]["response_fields"] == {
            "sequence_length": "int",
            "correct_order": "bool",
        }

        missing = client.get("/catalog/activities/unknown_activity", headers=auth)
        assert missing.status_code == 404

        for version in ("9999.0.0", ""):
            missing_version = client.get(
                "/catalog/activities/which_word",
                params={"content_version": version},
                headers=auth,
            )
            assert missing_version.status_code == 404


def test_active_run_resumes_original_content_after_newer_catalog_published(
    monkeypatch: pytest.MonkeyPatch,
) -> None:
    with world(client) as w:
        child_id = str(w.children["child_a"])
        auth = w.h("parent_a")

        session_id = client.post("/sessions", json={"child_id": child_id}, headers=auth).json()[
            "id"
        ]

        # Start an active run while catalog is at 2026.12.1.
        start_key = "pin-content-version-key"
        started = client.post(
            "/activity-runs",
            headers={**auth, "Idempotency-Key": start_key},
            json={
                "session_id": session_id,
                "activity": "which_word",
                "activity_version": "1.0.0",
                "day_index": 1,
            },
        )
        assert started.status_code == 201
        run_id = started.json()["id"]
        assert started.json()["content_version"] == "2026.12.1"

        # Publish a newer catalog version (2026.12.2) with updated pairs/review status.
        newer = deepcopy(manifests.MANIFESTS[("which_word", "2026.12.1")])
        newer["content_version"] = "2026.12.2"
        newer["review_status"] = "approved"
        newer["assets"]["pairs"] = [
            {
                "first": "sun",
                "second": "bun",
                "contrast": "s/b_initial",
                "first_audio": "assets/which_word/sun.wav",
                "second_audio": "assets/which_word/bun.wav",
            }
        ]
        monkeypatch.setitem(manifests.MANIFESTS, ("which_word", "2026.12.2"), newer)
        monkeypatch.setitem(manifests.CURRENT_CONTENT_VERSIONS, "which_word", "2026.12.2")

        # Latest catalog endpoint serves 2026.12.2.
        latest = client.get("/catalog/activities/which_word", headers=auth)
        assert latest.status_code == 200
        assert latest.json()["content_version"] == "2026.12.2"
        assert latest.json()["assets"]["pairs"][0]["first"] == "sun"

        # Resuming the existing active run still returns its original pinned content_version!
        today = client.get(f"/children/{child_id}/today", headers=auth)
        assert today.status_code == 200
        resumable = today.json()["resumable_run"]
        assert resumable["run_id"] == run_id
        assert resumable["content_version"] == "2026.12.1"

        # Fetching the pinned version serves the original 5 pairs unchanged.
        pinned = client.get(
            "/catalog/activities/which_word",
            params={"content_version": resumable["content_version"]},
            headers=auth,
        )
        assert pinned.status_code == 200
        assert pinned.json()["content_version"] == "2026.12.1"
        assert pinned.json()["assets"]["pairs"][0]["first"] == "cat"

        # Retrying the original idempotent start (without content_version) still returns the original run.
        retried = client.post(
            "/activity-runs",
            headers={**auth, "Idempotency-Key": start_key},
            json={
                "session_id": session_id,
                "activity": "which_word",
                "activity_version": "1.0.0",
                "day_index": 1,
            },
        )
        assert retried.status_code == 201
        assert retried.json()["id"] == run_id
        assert retried.json()["content_version"] == "2026.12.1"

        # A brand-new run automatically binds to the new 2026.12.2 catalog version.
        fresh = client.post(
            "/activity-runs",
            headers=auth,
            json={
                "session_id": session_id,
                "activity": "which_word",
                "activity_version": "1.0.0",
                "day_index": 1,
            },
        )
        assert fresh.status_code == 201
        assert fresh.json()["id"] != run_id
        assert fresh.json()["content_version"] == "2026.12.2"


def test_unknown_content_version_is_rejected() -> None:
    with world(client) as w:
        child_id = str(w.children["child_a"])
        auth = w.h("parent_a")
        session_id = client.post("/sessions", json={"child_id": child_id}, headers=auth).json()[
            "id"
        ]
        bad = client.post(
            "/activity-runs",
            headers=auth,
            json={
                "session_id": session_id,
                "activity": "which_word",
                "activity_version": "1.0.0",
                "content_version": "9999.0.0",
                "day_index": 1,
            },
        )
        assert bad.status_code == 422

        draft = client.post(
            "/activity-runs",
            headers=auth,
            json={
                "session_id": session_id,
                "activity": "level_choice",
                "activity_version": "1.0.0",
                "day_index": 3,
            },
        )
        assert draft.status_code == 201
        assert draft.json()["content_version"] is None


def test_copy_the_pattern_pins_content_deduplicates_replays_and_completes_assignment(
    monkeypatch: pytest.MonkeyPatch,
) -> None:
    with world(client) as w:
        child_id = str(w.children["child_a"])
        guardian = w.h("parent_a")
        teacher = w.h("teacher")

        grant = client.post(
            f"/children/{child_id}/care-team",
            headers=guardian,
            json={"phone": w.phones["teacher"], "role": "teacher"},
        )
        assert grant.status_code == 201

        assigned = client.post(
            f"/children/{child_id}/assignments",
            headers=teacher,
            json={"activity": "copy_the_pattern", "due_date": "2027-02-01"},
        )
        assert assigned.status_code == 201
        assignment = assigned.json()
        assert assignment["content_version"] == "2026.12.1"

        session_id = client.post("/sessions", headers=guardian, json={"child_id": child_id}).json()[
            "id"
        ]
        started = client.post(
            "/activity-runs",
            headers=guardian,
            json={
                "session_id": session_id,
                "activity": "copy_the_pattern",
                "activity_version": "1.0.0",
                "assignment_id": assignment["id"],
            },
        )
        assert started.status_code == 201
        run_id = started.json()["id"]
        assert started.json()["content_version"] == "2026.12.1"

        # Publish a newer copy_the_pattern manifest while the run is active.
        newer = deepcopy(manifests.MANIFESTS[("copy_the_pattern", "2026.12.1")])
        newer["content_version"] = "2026.12.2"
        newer["review_status"] = "approved"
        newer["timing"]["lengths"] = [2, 2, 3, 3, 4, 4, 5, 5, 6, 6, 7, 7]
        newer["timing"]["trial_count"] = 12
        monkeypatch.setitem(manifests.MANIFESTS, ("copy_the_pattern", "2026.12.2"), newer)
        monkeypatch.setitem(manifests.CURRENT_CONTENT_VERSIONS, "copy_the_pattern", "2026.12.2")

        # The active run still pins 2026.12.1 (10 trials), not the newly published 12-trial version.
        pinned = client.get(
            "/catalog/activities/copy_the_pattern",
            params={"content_version": "2026.12.1"},
            headers=guardian,
        )
        assert pinned.status_code == 200
        assert pinned.json()["timing"]["trial_count"] == 10

        lengths = [2, 2, 3, 3, 4, 4, 5, 5, 6, 6]
        events = [
            {
                "event_id": str(uuid5(UUID(run_id), f"copy_the_pattern:response:{index}")),
                "child_id": child_id,
                "session_id": session_id,
                "activity_run_id": run_id,
                "activity": "copy_the_pattern",
                "activity_version": "1.0.0",
                "event_type": "response",
                "ts_client": datetime.now(UTC).isoformat(),
                "payload": {"sequence_length": length, "correct_order": index < 6},
            }
            for index, length in enumerate(lengths)
        ]
        first = client.post("/events/batch", headers=guardian, json={"events": events[:4]})
        assert first.status_code == 200
        assert first.json()["accepted"] == 4

        # Assigned response IDs let the client resume cleanly after an offline break.
        synced_ids = client.get(
            f"/activity-runs/{run_id}/assigned-response-ids", headers=guardian
        ).json()
        assert len(synced_ids) == 4

        # Replaying the first 4 events alongside the remaining 6 stores each event only once.
        replay = client.post("/events/batch", headers=guardian, json={"events": events})
        assert replay.status_code == 200
        assert replay.json()["accepted"] == 6
        assert replay.json()["duplicates"] == 4
        assert replay.json()["rejected"] == 0

        # Completing the run completes the assignment without advancing Week 1.
        done = client.patch(
            f"/activity-runs/{run_id}", headers=guardian, json={"status": "completed"}
        )
        assert done.status_code == 200
        listed = client.get(f"/children/{child_id}/assignments", headers=teacher).json()
        assert listed[0]["status"] == "completed"
        progress = client.get(f"/children/{child_id}/week1-progress", headers=guardian).json()
        assert progress["completed_day_indices"] == []
