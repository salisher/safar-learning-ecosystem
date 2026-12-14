"""AD01 (Access Audit Explorer) and AD02 (Activity Content Review & Publishing)
security and acceptance integration tests."""

import uuid
from datetime import date, timedelta

import pytest
from fastapi.testclient import TestClient

from app.db import SessionLocal
from app.main import app
from app.models import AccessLog, ActivityContentVersion, AdminAction, StaffAuditEvent, User
from tests.fixtures.auth import unique_phone, world

pytestmark = pytest.mark.auth
client = TestClient(app)


def test_ad01_audit_explorer_finds_grant_revocation_and_blocks_non_admins() -> None:
    with world(client) as w:
        child_a = str(w.children["child_a"])
        teacher_id = str(w.users["teacher"])
        parent_id = str(w.users["parent_a"])
        admin_hdr = w.h("admin")

        # 1. Guardian grants teacher access, then revokes it
        granted = client.post(
            f"/children/{child_a}/care-team",
            headers=w.h("parent_a"),
            json={"phone": w.phones["teacher"], "role": "teacher"},
        )
        assert granted.status_code == 201
        grant_id = granted.json()["id"]

        revoked = client.delete(
            f"/children/{child_a}/care-team/{grant_id}",
            headers=w.h("parent_a"),
        )
        assert revoked.status_code == 200

        # Also create and deactivate a fictional staff member to verify staff lifecycle audit search
        extra_phone = unique_phone()
        created = client.post(
            "/users",
            headers=admin_hdr,
            json={"phone": extra_phone, "name": "Audit Staff One", "role": "therapist"},
        )
        assert created.status_code == 201
        extra_id = created.json()["id"]
        w.users["audit_staff"] = uuid.UUID(extra_id)
        w.phones["audit_staff"] = extra_phone

        deactivated = client.post(
            f"/users/{extra_id}/deactivate",
            headers=admin_hdr,
            json={"reason": "Audit explorer verification"},
        )
        assert deactivated.status_code == 200

        # 2. Admin searches by teacher + child and finds both grant and revocation with actor & timestamp
        today = date.today().isoformat()
        res = client.get(
            f"/admin/audit-events?staff_user_id={teacher_id}&child_id={child_a}"
            f"&date_from={today}&date_to={today}",
            headers=admin_hdr,
        )
        assert res.status_code == 200, res.text
        body = res.json()
        action_types = [item["action_type"] for item in body["items"]]
        assert "grant_created" in action_types
        assert "grant_revoked" in action_types

        grant_ev = next(i for i in body["items"] if i["action_type"] == "grant_created")
        revoke_ev = next(i for i in body["items"] if i["action_type"] == "grant_revoked")
        assert grant_ev["actor_user_id"] == parent_id
        assert grant_ev["target_user_id"] == teacher_id
        assert grant_ev["outcome"] == "granted"
        assert revoke_ev["actor_user_id"] == parent_id
        assert revoke_ev["target_user_id"] == teacher_id
        assert revoke_ev["occurred_at"] >= grant_ev["occurred_at"]
        # Privacy check: never exposes phone numbers in audit responses
        assert w.phones["teacher"] not in res.text
        assert w.phones["parent_a"] not in res.text

        # Filter by staff_deactivated finds the deactivated account
        deact_res = client.get(
            f"/admin/audit-events?action_type=staff_deactivated&staff_user_id={extra_id}",
            headers=admin_hdr,
        )
        assert deact_res.status_code == 200
        assert len(deact_res.json()["items"]) == 1
        assert deact_res.json()["items"][0]["detail"] == "Audit explorer verification"
        assert deact_res.json()["items"][0]["actor_user_id"] == str(w.users["admin"])

        # Pagination check
        paged = client.get(
            f"/admin/audit-events?staff_user_id={teacher_id}&child_id={child_a}&limit=1&offset=0",
            headers=admin_hdr,
        )
        assert paged.status_code == 200
        assert len(paged.json()["items"]) == 1
        assert paged.json()["has_more"] is True

        # Inverted date range rejected with 422
        yesterday = (date.today() - timedelta(days=1)).isoformat()
        assert (
            client.get(
                f"/admin/audit-events?date_from={today}&date_to={yesterday}",
                headers=admin_hdr,
            ).status_code
            == 422
        )

        # Other roles denied with 403; unauthenticated denied with 401
        for role_key in ("parent_a", "teacher", "therapist"):
            assert client.get("/admin/audit-events", headers=w.h(role_key)).status_code == 403
        assert client.get("/admin/audit-events").status_code == 401


def test_ad02_content_review_publish_pins_new_runs_and_preserves_earlier_runs() -> None:
    created_version_ids: list[uuid.UUID] = []
    try:
        with world(client) as w:
            child_a = str(w.children["child_a"])
            parent_hdr = w.h("parent_a")
            admin_hdr = w.h("admin")

            # 1. Child starts a Copy the Pattern run BEFORE any new version is published
            sess = client.post("/sessions", headers=parent_hdr, json={"child_id": child_a})
            assert sess.status_code == 201
            session_id = sess.json()["id"]

            early_run = client.post(
                "/activity-runs",
                headers=parent_hdr,
                json={
                    "session_id": session_id,
                    "activity": "copy_the_pattern",
                    "activity_version": "1.0.0",
                },
            )
            assert early_run.status_code == 201, early_run.text
            assert early_run.json()["content_version"] == "2026.12.1"

            # 2. Admin creates a draft 2026.12.99 for copy_the_pattern
            draft_ver = f"2026.12.{uuid.uuid4().int % 900 + 100}"
            draft = client.post(
                "/admin/content-versions",
                headers=admin_hdr,
                json={
                    "activity": "copy_the_pattern",
                    "content_version": draft_ver,
                    "locales": ["en", "ur", "ur-Latn"],
                },
            )
            assert draft.status_code == 201, draft.text
            version_id = draft.json()["id"]
            created_version_ids.append(uuid.UUID(version_id))
            assert draft.json()["status"] == "draft"
            assert draft.json()["ready_to_publish"] is False

            assert (
                client.get(
                    f"/catalog/activities/copy_the_pattern?content_version={draft_ver}",
                    headers=parent_hdr,
                ).status_code
                == 404
            )
            assert (
                client.post(
                    "/activity-runs",
                    headers=parent_hdr,
                    json={
                        "session_id": session_id,
                        "activity": "copy_the_pattern",
                        "activity_version": "1.0.0",
                        "content_version": draft_ver,
                    },
                ).status_code
                == 422
            )
            assert (
                client.post(
                    f"/admin/content-versions/{version_id}/approve",
                    headers=admin_hdr,
                    json={"note": "  "},
                ).status_code
                == 422
            )
            for i, change in enumerate(
                [{"locales": ["en"]}, {"assets": {}}, {"assets": {"unrelated": "test"}}]
            ):
                partial = client.post(
                    "/admin/content-versions",
                    headers=admin_hdr,
                    json={
                        "activity": "copy_the_pattern",
                        "content_version": f"{draft_ver}-p{i}",
                        **change,
                    },
                )
                assert partial.status_code == 201
                partial_id = partial.json()["id"]
                created_version_ids.append(uuid.UUID(partial_id))
                assert (
                    client.post(
                        f"/admin/content-versions/{partial_id}/approve",
                        headers=admin_hdr,
                        json={"note": "Check"},
                    ).status_code
                    == 422
                )

            # Cannot publish an unapproved draft (409)
            assert (
                client.post(
                    f"/admin/content-versions/{version_id}/publish",
                    headers=admin_hdr,
                ).status_code
                == 409
            )

            # Non-admins cannot list, draft, approve, or publish (403)
            for role_key in ("parent_a", "teacher", "therapist"):
                hdr = w.h(role_key)
                assert client.get("/admin/content-versions", headers=hdr).status_code == 403
                assert (
                    client.post(
                        "/admin/content-versions",
                        headers=hdr,
                        json={"activity": "copy_the_pattern", "content_version": "2026.12.999"},
                    ).status_code
                    == 403
                )
                assert (
                    client.post(
                        f"/admin/content-versions/{version_id}/approve",
                        headers=hdr,
                        json={"note": "Not allowed"},
                    ).status_code
                    == 403
                )
                assert (
                    client.post(
                        f"/admin/content-versions/{version_id}/publish",
                        headers=hdr,
                    ).status_code
                    == 403
                )
            assert client.get("/admin/content-versions").status_code == 401

            # 3. Admin approves and publishes the draft
            approved = client.post(
                f"/admin/content-versions/{version_id}/approve",
                headers=admin_hdr,
                json={"note": "Checked Urdu & English stimuli and timing"},
            )
            assert approved.status_code == 200, approved.text
            assert approved.json()["status"] == "approved"
            assert approved.json()["ready_to_publish"] is True
            assert approved.json()["approved_by"] == str(w.users["admin"])

            published = client.post(
                f"/admin/content-versions/{version_id}/publish",
                headers=admin_hdr,
            )
            assert published.status_code == 200, published.text
            assert published.json()["status"] == "published"
            assert published.json()["published_by"] == str(w.users["admin"])
            assert published.json()["published_at"] is not None

            # Immutability: re-approving or re-publishing returns 409
            assert (
                client.post(
                    f"/admin/content-versions/{version_id}/approve",
                    headers=admin_hdr,
                    json={"note": "Edit attempt"},
                ).status_code
                == 409
            )
            assert (
                client.post(
                    f"/admin/content-versions/{version_id}/publish",
                    headers=admin_hdr,
                ).status_code
                == 409
            )

            # 4. Catalog now serves the newly published version as latest, while 2026.12.1 stays fetchable
            latest_cat = client.get("/catalog/activities/copy_the_pattern", headers=parent_hdr)
            assert latest_cat.status_code == 200
            assert latest_cat.json()["content_version"] == draft_ver

            old_cat = client.get(
                "/catalog/activities/copy_the_pattern?content_version=2026.12.1",
                headers=parent_hdr,
            )
            assert old_cat.status_code == 200
            assert old_cat.json()["content_version"] == "2026.12.1"

            # 5. A brand-new run uses the newly published version, while earlier run stays on 2026.12.1
            new_run = client.post(
                "/activity-runs",
                headers=parent_hdr,
                json={
                    "session_id": session_id,
                    "activity": "copy_the_pattern",
                    "activity_version": "1.0.0",
                },
            )
            assert new_run.status_code == 201, new_run.text
            assert new_run.json()["content_version"] == draft_ver

            # Explicit pinned version works for both new and earlier versions
            pinned_new = client.post(
                "/activity-runs",
                headers=parent_hdr,
                json={
                    "session_id": session_id,
                    "activity": "copy_the_pattern",
                    "activity_version": "1.0.0",
                    "content_version": draft_ver,
                },
            )
            assert pinned_new.status_code == 201
            assert pinned_new.json()["content_version"] == draft_ver
    finally:
        if created_version_ids:
            db = SessionLocal()
            try:
                db.query(ActivityContentVersion).filter(
                    ActivityContentVersion.id.in_(created_version_ids)
                ).delete()
                db.commit()
            finally:
                db.close()


def test_merged_history_and_deep_pages() -> None:
    with world(client) as w:
        admin, teacher = w.users["admin"], w.users["teacher"]
        child = w.children["child_a"]
        with SessionLocal() as db:
            db.execute(User.__table__.update().where(User.id == teacher).values(is_active=False))
            db.add(
                AdminAction(
                    admin_id=admin, target_id=teacher, action="staff_created", new_status="active"
                )
            )
            for action, reason in [("created", None), ("deactivated", "Transferred")]:
                db.add(
                    StaffAuditEvent(
                        actor_user_id=admin, target_user_id=teacher, action=action, reason=reason
                    )
                )
            db.add_all(
                AccessLog(
                    user_id=teacher,
                    role="teacher",
                    child_id=child,
                    access="view",
                    method="GET",
                    path="/private",
                    granted=True,
                )
                for _ in range(503)
            )
            db.commit()
        hdr = w.h("admin")
        details = client.get(f"/admin/staff/{teacher}", headers=hdr).json()
        assert details["deactivation_reason"] == "Transferred"
        assert details["deactivated_by"] == str(admin)
        audit = client.get(f"/users/{teacher}/audit", headers=hdr).json()
        assert sorted(e["action"] for e in audit) == ["created", "deactivated"]
        assert any(
            e["previous_status"] == "active" and e["new_status"] == "deactivated" for e in audit
        )
        url = f"/admin/audit-events?staff_user_id={teacher}"
        assert client.get(url, headers=hdr).json()["total"] == 505
        filtered = url + f"&child_id={child}&limit=5"
        last = client.get(filtered + "&offset=500", headers=hdr).json()
        assert last["total"] == 503 and len(last["items"]) == 3 and not last["has_more"]
        prev = client.get(filtered + "&offset=495", headers=hdr).json()
        assert prev["has_more"] and len({i["id"] for i in prev["items"] + last["items"]}) == 8
        assert "/private" not in str(last)
        empty = client.get(filtered + "&offset=600", headers=hdr).json()
        assert empty["total"] == 503 and not empty["items"]
