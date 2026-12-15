"""TH01 & TH02 tests: therapist practice goals/follow-ups and guardian practice notes."""

import uuid
from concurrent.futures import ThreadPoolExecutor
from datetime import UTC, datetime, timedelta
from threading import Barrier

import pytest
from fastapi.testclient import TestClient
from sqlalchemy import select

from app.db import SessionLocal
from app.main import app
from app.models import Recheck
from tests.fixtures.auth import World, unique_phone, world

pytestmark = pytest.mark.auth
client = TestClient(app)


def _grant_role(w: World, guardian_key: str, child_key: str, role: str, phone: str) -> str:
    child_id = str(w.children[child_key])
    res = client.post(
        f"/children/{child_id}/care-team",
        headers=w.h(guardian_key),
        json={"phone": phone, "role": role},
    )
    assert res.status_code == 201
    return str(res.json()["id"])


def test_th01_practice_goals_reopen_recheck_unchanged_and_grant_isolation() -> None:
    with world(client) as w:
        child_a = str(w.children["child_a"])
        child_b = str(w.children["child_b"])
        therapist = w.h("therapist")
        parent_a = w.h("parent_a")

        grant_id = _grant_role(w, "parent_a", "child_a", "therapist", w.phones["therapist"])

        # Seed a recheck row on child_a to prove TH01 never alters automated 6-week rechecks.
        recheck_created = datetime.now(UTC) - timedelta(days=5)
        recheck_due = recheck_created + timedelta(days=42)
        with SessionLocal() as db:
            recheck = Recheck(
                child_id=w.children["child_a"],
                sequence=1,
                due_at=recheck_due,
                created_at=recheck_created,
            )
            db.add(recheck)
            db.commit()
            recheck_id = recheck.id

        # Create a second therapist without a grant on child_a.
        other_phone = unique_phone()
        created_other = client.post(
            "/users",
            headers=w.h("admin"),
            json={"name": "Ungranted Therapist", "phone": other_phone, "role": "therapist"},
        )
        assert created_other.status_code == 201
        w.users["other_therapist"] = uuid.UUID(created_other.json()["id"])
        w.phones["other_therapist"] = other_phone
        code = client.post("/auth/otp/request", json={"phone": other_phone}).json()["dev_code"]
        other_token = client.post(
            "/auth/otp/verify", json={"phone": other_phone, "code": code}
        ).json()["access_token"]
        other_therapist = {"Authorization": f"Bearer {other_token}"}

        follow_up = (datetime.now(UTC).date() + timedelta(days=7)).isoformat()

        # Unpublished activity and blank title rejected (422).
        assert (
            client.post(
                f"/children/{child_a}/practice-goals",
                headers=therapist,
                json={"title": "   "},
            ).status_code
            == 422
        )
        assert (
            client.post(
                f"/children/{child_a}/practice-goals",
                headers=therapist,
                json={"title": "Calm listening", "suggested_activity": "not_a_real_game"},
            ).status_code
            == 422
        )

        # Authorized therapist creates a goal.
        created = client.post(
            f"/children/{child_a}/practice-goals",
            headers=therapist,
            json={
                "title": "Practise repeating short visual patterns twice a week",
                "suggested_activity": "copy_the_pattern",
                "follow_up_date": follow_up,
                "note": "Start with calm mode enabled",
            },
        )
        assert created.status_code == 201
        goal = created.json()
        goal_id = goal["id"]
        assert goal["status"] == "open"
        assert goal["suggested_activity"] == "copy_the_pattern"
        assert goal["follow_up_date"] == follow_up
        assert goal["created_by_name"] is not None
        assert goal["updated_by_name"] == goal["created_by_name"]
        assert [ev["action"] for ev in goal["history"]] == ["created"]

        # Mark reviewed, then reopen — history remains intact.
        reviewed = client.patch(
            f"/children/{child_a}/practice-goals/{goal_id}",
            headers=therapist,
            json={"status": "reviewed", "note": "Child completed smoothly this week"},
        )
        assert reviewed.status_code == 200
        assert reviewed.json()["status"] == "reviewed"
        assert reviewed.json()["reviewed_at"] is not None
        assert [ev["action"] for ev in reviewed.json()["history"]] == ["reviewed", "created"]

        reopened = client.patch(
            f"/children/{child_a}/practice-goals/{goal_id}",
            headers=therapist,
            json={"status": "open", "note": "Keep practising for one more week"},
        )
        assert reopened.status_code == 200
        assert reopened.json()["status"] == "open"
        assert reopened.json()["reviewed_at"] is None
        assert [ev["action"] for ev in reopened.json()["history"]] == [
            "reopened",
            "reviewed",
            "created",
        ]

        # Automated 6-week recheck date is completely untouched.
        with SessionLocal() as db:
            row = db.scalar(select(Recheck).where(Recheck.id == recheck_id))
            assert row is not None
            assert row.due_at == recheck_due
            assert row.created_at == recheck_created
            assert row.completed_at is None

        # Cross-child IDOR check: goal_id under child_b fails (403 without grant on child_b).
        assert (
            client.patch(
                f"/children/{child_b}/practice-goals/{goal_id}",
                headers=therapist,
                json={"status": "reviewed"},
            ).status_code
            == 403
        )

        # Ungranted therapist, guardian, teacher, and admin are denied (403); unauthed 401.
        for headers in (other_therapist, parent_a, w.h("teacher"), w.h("admin")):
            assert (
                client.get(f"/children/{child_a}/practice-goals", headers=headers).status_code
                == 403
            )
            assert (
                client.patch(
                    f"/children/{child_a}/practice-goals/{goal_id}",
                    headers=headers,
                    json={"status": "reviewed"},
                ).status_code
                == 403
            )
        assert client.get(f"/children/{child_a}/practice-goals").status_code == 401

        # Revoking the therapist's grant immediately blocks reading and editing.
        assert (
            client.delete(f"/children/{child_a}/care-team/{grant_id}", headers=parent_a).status_code
            == 200
        )
        assert (
            client.get(f"/children/{child_a}/practice-goals", headers=therapist).status_code == 403
        )
        assert (
            client.patch(
                f"/children/{child_a}/practice-goals/{goal_id}",
                headers=therapist,
                json={"status": "reviewed"},
            ).status_code
            == 403
        )


def test_th02_practice_notes_draft_privacy_share_and_cross_role_isolation() -> None:
    with world(client) as w:
        child_a = str(w.children["child_a"])
        therapist = w.h("therapist")
        parent_a = w.h("parent_a")
        parent_b = w.h("parent_b")
        teacher = w.h("teacher")

        _grant_role(w, "parent_a", "child_a", "therapist", w.phones["therapist"])
        # Even a teacher with an active teacher grant on child_a must NOT read therapist notes.
        _grant_role(w, "parent_a", "child_a", "teacher", w.phones["teacher"])

        # Create a draft note.
        draft_res = client.post(
            f"/children/{child_a}/practice-notes",
            headers=therapist,
            json={
                "activity": "which_word",
                "what_helped": "Taking a short pause before listening to each pair of words.",
                "try_next": "Play one short round in a quiet room before homework.",
            },
        )
        assert draft_res.status_code == 201
        draft = draft_res.json()
        note_id = draft["id"]
        assert draft["status"] == "draft"
        assert draft["shared_at"] is None
        assert [ev["action"] for ev in draft["history"]] == ["created"]

        # Draft stays strictly out of guardian view (both dedicated route and learning history).
        assert (
            client.get(f"/children/{child_a}/shared-practice-notes", headers=parent_a).json() == []
        )
        hist_before = client.get(f"/children/{child_a}/learning-history", headers=parent_a).json()
        assert hist_before["shared_notes"] == []

        # Therapist refines the draft before sharing.
        edited = client.patch(
            f"/children/{child_a}/practice-notes/{note_id}",
            headers=therapist,
            json={
                "try_next": "Play 5 calm minutes together and let your child replay any word.",
            },
        )
        assert edited.status_code == 200
        assert edited.json()["status"] == "draft"
        assert [ev["action"] for ev in edited.json()["history"]] == ["updated", "created"]

        # Explicitly share the note with the guardian.
        shared = client.post(
            f"/children/{child_a}/practice-notes/{note_id}/share", headers=therapist
        )
        assert shared.status_code == 200
        shared_body = shared.json()
        assert shared_body["status"] == "shared"
        assert shared_body["shared_at"] is not None
        assert shared_body["shared_by_name"] is not None
        assert [ev["action"] for ev in shared_body["history"]] == ["shared", "updated", "created"]

        # Once shared, editing or re-sharing is rejected (409).
        assert (
            client.patch(
                f"/children/{child_a}/practice-notes/{note_id}",
                headers=therapist,
                json={"try_next": "Edited after sharing"},
            ).status_code
            == 409
        )
        assert (
            client.post(
                f"/children/{child_a}/practice-notes/{note_id}/share", headers=therapist
            ).status_code
            == 409
        )

        # Intended guardian reads the shared note via both endpoints.
        g_notes = client.get(f"/children/{child_a}/shared-practice-notes", headers=parent_a)
        assert g_notes.status_code == 200
        assert len(g_notes.json()) == 1
        assert g_notes.json()[0]["id"] == note_id
        assert g_notes.json()[0]["activity"] == "which_word"
        assert "replay any word" in g_notes.json()[0]["try_next"]
        # No internal history or safety/tutor fields leaked to guardian.
        assert "history" not in g_notes.json()[0]

        hist_after = client.get(f"/children/{child_a}/learning-history", headers=parent_a).json()
        assert [n["id"] for n in hist_after["shared_notes"]] == [note_id]

        # Another family, teacher (even with grant), therapist, and admin are denied on guardian route.
        for headers in (parent_b, teacher, therapist, w.h("admin")):
            assert (
                client.get(
                    f"/children/{child_a}/shared-practice-notes", headers=headers
                ).status_code
                == 403
            )
        # Teacher, parent_a, parent_b, and admin are denied on therapist note routes.
        for headers in (parent_a, parent_b, teacher, w.h("admin")):
            assert (
                client.get(f"/children/{child_a}/practice-notes", headers=headers).status_code
                == 403
            )
        assert client.get(f"/children/{child_a}/shared-practice-notes").status_code == 401
        assert client.get(f"/children/{child_a}/practice-notes").status_code == 401


def test_concurrent_share_requests_publish_one_practice_note() -> None:
    with world(client) as w:
        child_id = w.children["child_a"]
        _grant_role(w, "parent_a", "child_a", "therapist", w.phones["therapist"])
        therapist = w.h("therapist")
        notes_url = f"/children/{child_id}/practice-notes"
        draft = client.post(
            notes_url,
            headers=therapist,
            json={
                "activity": "which_word",
                "what_helped": "A short pause before listening.",
                "try_next": "Replay one word together.",
            },
        )
        assert draft.status_code == 201
        note_id = draft.json()["id"]
        share_url = f"{notes_url}/{note_id}/share"
        start = Barrier(2, timeout=10)

        def share() -> int:
            start.wait()
            return client.post(share_url, headers=therapist).status_code

        with ThreadPoolExecutor(max_workers=2) as pool:
            attempts = [pool.submit(share) for _ in range(2)]
            assert sorted(result.result(timeout=15) for result in attempts) == [200, 409]

        therapist_notes = client.get(notes_url, headers=therapist)
        assert therapist_notes.status_code == 200
        (saved,) = therapist_notes.json()
        assert saved["id"] == note_id
        assert [event["action"] for event in saved["history"]] == ["shared", "created"]

        guardian_notes = client.get(
            f"/children/{child_id}/shared-practice-notes", headers=w.h("parent_a")
        )
        assert guardian_notes.status_code == 200
        assert [note["id"] for note in guardian_notes.json()] == [note_id]
