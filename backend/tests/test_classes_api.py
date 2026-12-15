"""B02 tests for teacher classes, rosters, privacy-safe revocation, and idempotent group assignments."""

import pytest
from fastapi.testclient import TestClient

from app.main import app
from tests.fixtures.auth import World, world

pytestmark = pytest.mark.auth
client = TestClient(app)


def _grant_teacher(w: World, guardian_key: str, child_key: str) -> str:
    child_id = str(w.children[child_key])
    response = client.post(
        f"/children/{child_id}/care-team",
        headers=w.h(guardian_key),
        json={"phone": w.phones["teacher"], "role": "teacher"},
    )
    assert response.status_code == 201
    return str(response.json()["id"])


def test_group_assignment_two_learners_retry_revocation_and_individual_assignments() -> None:
    with world(client) as w:
        child_a = str(w.children["child_a"])
        child_b = str(w.children["child_b"])
        teacher = w.h("teacher")

        # Share both children with the teacher.
        _grant_teacher(w, "parent_a", "child_a")
        grant_b = _grant_teacher(w, "parent_b", "child_b")

        # Teacher creates a class and adds both eligible learners.
        created_class = client.post("/classes", headers=teacher, json={"name": "Morning Group"})
        assert created_class.status_code == 201
        class_id = created_class.json()["id"]
        assert created_class.json()["eligible_count"] == 0
        assert created_class.json()["unavailable_count"] == 0

        m_a = client.post(
            f"/classes/{class_id}/members", headers=teacher, json={"child_id": child_a}
        )
        m_b = client.post(
            f"/classes/{class_id}/members", headers=teacher, json={"child_id": child_b}
        )
        assert m_a.status_code == 201
        assert m_b.status_code == 201
        assert m_a.json()["access_available"] is True
        assert m_b.json()["access_available"] is True
        member_b_id = m_b.json()["id"]

        # Adding an already-added child is idempotent.
        m_a_again = client.post(
            f"/classes/{class_id}/members", headers=teacher, json={"child_id": child_a}
        )
        assert m_a_again.status_code == 201
        assert m_a_again.json()["id"] == m_a.json()["id"]

        # Create a group assignment for both eligible learners with an Idempotency-Key.
        batch_key = "group-assign-copy-pattern-001"
        payload = {
            "activity": "copy_the_pattern",
            "child_ids": [child_a, child_b],
            "due_date": "2027-03-01",
        }
        first = client.post(
            f"/classes/{class_id}/assignments",
            headers={**teacher, "Idempotency-Key": batch_key},
            json=payload,
        )
        assert first.status_code == 201
        body = first.json()
        assert body["replayed"] is False
        assert body["created_count"] == 2
        assert len(body["assignments"]) == 2

        # Each child received exactly one assignment visible on their Today screen.
        today_a = client.get(f"/children/{child_a}/today", headers=w.h("parent_a")).json()
        today_b = client.get(f"/children/{child_b}/today", headers=w.h("parent_b")).json()
        assert len(today_a["assignments"]) == 1
        assert len(today_b["assignments"]) == 1
        assert today_a["assignments"][0]["activity"] == "copy_the_pattern"
        assert today_b["assignments"][0]["activity"] == "copy_the_pattern"

        # Retry with the same Idempotency-Key leaves assignment counts unchanged.
        retry = client.post(
            f"/classes/{class_id}/assignments",
            headers={**teacher, "Idempotency-Key": batch_key},
            json=payload,
        )
        assert retry.status_code == 201
        assert retry.json()["replayed"] is True
        assert retry.json()["created_count"] == 0
        assert {item["assignment"]["id"] for item in retry.json()["assignments"]} == {
            item["assignment"]["id"] for item in body["assignments"]
        }
        assert len(client.get(f"/children/{child_a}/assignments", headers=teacher).json()) == 1
        assert len(client.get(f"/children/{child_b}/assignments", headers=teacher).json()) == 1

        # Reusing the same Idempotency-Key with a different payload returns 409.
        conflict = client.post(
            f"/classes/{class_id}/assignments",
            headers={**teacher, "Idempotency-Key": batch_key},
            json={**payload, "activity": "which_word"},
        )
        assert conflict.status_code == 409

        # A late retry compares the original payload but reports the current state.
        by_child = {item["child_id"]: item["assignment"]["id"] for item in body["assignments"]}
        assert (
            client.patch(
                f"/teacher/assignments/{by_child[child_a]}",
                headers=teacher,
                json={"due_date": None},
            ).status_code
            == 200
        )
        assert (
            client.post(
                f"/teacher/assignments/{by_child[child_b]}/cancel", headers=teacher
            ).status_code
            == 200
        )
        replay = client.post(
            f"/classes/{class_id}/assignments",
            headers={**teacher, "Idempotency-Key": batch_key},
            json=payload,
        )
        assert replay.status_code == 201 and replay.json()["created_count"] == 0
        states = {row["child_id"]: row["assignment"] for row in replay.json()["assignments"]}
        assert states[child_a]["due_date"] is None and states[child_b]["status"] == "cancelled"
        assert (
            client.post(
                f"/classes/{class_id}/assignments",
                headers={**teacher, "Idempotency-Key": batch_key},
                json={**payload, "due_date": None},
            ).status_code
            == 409
        )

        # Revoking child_b's grant blocks further access & masks child_b's private data on the roster.
        revoked = client.delete(f"/children/{child_b}/care-team/{grant_b}", headers=w.h("parent_b"))
        assert revoked.status_code == 200

        listed = client.get("/classes", headers=teacher).json()
        assert listed[0]["eligible_count"] == 1
        assert listed[0]["unavailable_count"] == 1

        detail = client.get(f"/classes/{class_id}", headers=teacher).json()
        available = [m for m in detail["members"] if m["access_available"]]
        unavailable = [m for m in detail["members"] if not m["access_available"]]
        assert len(available) == 1
        assert available[0]["child_id"] == child_a
        assert len(available[0]["assignments"]) == 1
        assert len(unavailable) == 1
        assert unavailable[0]["id"] == member_b_id
        assert unavailable[0]["unavailable_reason"] == "access_unavailable"
        assert unavailable[0]["child_id"] is None
        assert unavailable[0]["child_name"] is None
        assert unavailable[0]["age_band"] is None
        assert unavailable[0]["avatar"] is None
        assert unavailable[0]["assignments"] == []

        # Assigning to a revoked learner is denied with 403.
        blocked = client.post(
            f"/classes/{class_id}/assignments",
            headers={**teacher, "Idempotency-Key": "group-assign-after-revoke"},
            json={"activity": "which_word", "child_ids": [child_a, child_b]},
        )
        assert blocked.status_code == 403

        # Teacher can remove the unavailable member slot cleanly.
        removed = client.delete(f"/classes/{class_id}/members/{member_b_id}", headers=teacher)
        assert removed.status_code == 204
        assert len(client.get(f"/classes/{class_id}", headers=teacher).json()["members"]) == 1

        # Existing individual assignments still work alongside class assignments.
        indiv = client.post(
            f"/children/{child_a}/assignments",
            headers=teacher,
            json={"activity": "which_word"},
        )
        assert indiv.status_code == 201
        assert len(client.get(f"/children/{child_a}/assignments", headers=teacher).json()) == 2


def test_classes_enforce_roles_teacher_consent_and_validation() -> None:
    with world(client) as w:
        child_a = str(w.children["child_a"])
        child_b = str(w.children["child_b"])
        teacher = w.h("teacher")

        # Non-teachers cannot access /classes.
        for role_key in ("parent_a", "therapist", "admin"):
            assert client.get("/classes", headers=w.h(role_key)).status_code == 403
            assert (
                client.post("/classes", headers=w.h(role_key), json={"name": "Nope"}).status_code
                == 403
            )

        class_id = client.post("/classes", headers=teacher, json={"name": "Grade 2"}).json()["id"]

        # Unshared child cannot be added to a class.
        assert (
            client.post(
                f"/classes/{class_id}/members", headers=teacher, json={"child_id": child_b}
            ).status_code
            == 403
        )

        # Grant child_a, add to class, then turn teacher_share consent off -> roster masks child_a & blocks assign.
        _grant_teacher(w, "parent_a", "child_a")
        assert (
            client.post(
                f"/classes/{class_id}/members", headers=teacher, json={"child_id": child_a}
            ).status_code
            == 201
        )
        # Unpublished activity is rejected with 422.
        assert (
            client.post(
                f"/classes/{class_id}/assignments",
                headers=teacher,
                json={"activity": "level_choice", "child_ids": [child_a]},
            ).status_code
            == 422
        )
        # Child not in class is rejected with 422.
        assert (
            client.post(
                f"/classes/{class_id}/assignments",
                headers=teacher,
                json={"activity": "which_word", "child_ids": [child_b]},
            ).status_code
            == 422
        )

        consent_off = client.post(
            f"/children/{child_a}/consent",
            headers=w.h("parent_a"),
            json={"version": "1.0", "audio": True, "video": False, "teacher_share": False},
        )
        assert consent_off.status_code == 200
        detail = client.get(f"/classes/{class_id}", headers=teacher).json()
        assert detail["members"][0]["access_available"] is False
        assert detail["members"][0]["child_name"] is None
        assert (
            client.post(
                f"/classes/{class_id}/assignments",
                headers=teacher,
                json={"activity": "which_word", "child_ids": [child_a]},
            ).status_code
            == 403
        )
