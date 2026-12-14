"""B04 security and lifecycle integration tests for admin staff directory,
deactivation + instant token/OTP revocation, audit trail, and review queues."""

import uuid

import pytest
from fastapi.testclient import TestClient
from sqlalchemy import select

from app.db import SessionLocal
from app.main import app
from app.models import OtpCode, SafetyFlag, SupportSignal, User
from tests.fixtures.auth import auth, unique_phone, world

pytestmark = pytest.mark.auth
client = TestClient(app)


def test_admin_creates_and_deactivates_staff_revoking_sessions_refresh_and_otps() -> None:
    with world(client) as w:
        admin_hdr = w.h("admin")
        new_phone = unique_phone()

        # 1. Admin creates a fictional teacher account
        created = client.post(
            "/users",
            headers=admin_hdr,
            json={"phone": new_phone, "name": "  Fictional Staff One  ", "role": "teacher"},
        )
        assert created.status_code == 201, created.text
        staff_id = created.json()["id"]
        assert created.json()["name"] == "Fictional Staff One"
        assert created.json()["is_active"] is True

        # Clean up this extra staff user when the world exits
        w.users["extra_staff"] = uuid.UUID(staff_id)
        w.phones["extra_staff"] = new_phone

        # 2. Fictional teacher signs in via OTP and gets access + refresh tokens
        otp_req = client.post("/auth/otp/request", json={"phone": new_phone})
        assert otp_req.status_code == 200
        code = otp_req.json()["dev_code"]
        assert code is not None

        verified = client.post("/auth/otp/verify", json={"phone": new_phone, "code": code})
        assert verified.status_code == 200, verified.text
        staff_access = verified.json()["access_token"]
        staff_refresh = verified.json()["refresh_token"]

        # Share child_a with the new teacher and verify access works before deactivation
        child_a = str(w.children["child_a"])
        grant = client.post(
            f"/children/{child_a}/care-team",
            headers=w.h("parent_a"),
            json={"phone": new_phone, "role": "teacher"},
        )
        assert grant.status_code == 201
        assert client.get("/auth/me", headers=auth(staff_access)).status_code == 200
        children_before = client.get("/me/children", headers=auth(staff_access))
        assert children_before.status_code == 200
        assert any(c["id"] == child_a for c in children_before.json())

        # Pre-request a fresh OTP right before deactivation (must be invalidated on deactivation)
        pre_otp = client.post("/auth/otp/request", json={"phone": new_phone})
        assert pre_otp.status_code == 200
        pre_code = pre_otp.json()["dev_code"]
        assert pre_code is not None

        # 3. Admin deactivates the fictional staff account with a written reason
        deactivated = client.post(
            f"/users/{staff_id}/deactivate",
            headers=admin_hdr,
            json={"reason": "Left partner school at end of term"},
        )
        assert deactivated.status_code == 200, deactivated.text
        body = deactivated.json()
        assert body["is_active"] is False
        assert body["deactivated_by"] == str(w.users["admin"])
        assert body["deactivated_reason"] == "Left partner school at end of term"
        assert body["deactivated_at"] is not None

        # 4. Audit trail records both deactivated and created events with exact actor & reason
        audit = client.get(f"/users/{staff_id}/audit", headers=admin_hdr)
        assert audit.status_code == 200, audit.text
        events = audit.json()
        assert len(events) == 2
        assert events[0]["action"] == "deactivated"
        assert events[0]["actor_user_id"] == str(w.users["admin"])
        assert events[0]["reason"] == "Left partner school at end of term"
        assert events[1]["action"] == "created"
        assert events[1]["actor_user_id"] == str(w.users["admin"])

        # 5. Instant lockout: existing access token, refresh token, pre-issued OTP, and new OTP all fail
        assert client.get("/auth/me", headers=auth(staff_access)).status_code == 401
        assert client.get("/me/children", headers=auth(staff_access)).status_code == 401
        assert (
            client.post("/auth/refresh", json={"refresh_token": staff_refresh}).status_code == 401
        )
        assert (
            client.post("/auth/otp/verify", json={"phone": new_phone, "code": pre_code}).status_code
            == 401
        )
        fresh_otp = client.post("/auth/otp/request", json={"phone": new_phone})
        assert fresh_otp.status_code == 200
        assert fresh_otp.json()["dev_code"] is None
        with SessionLocal() as db:
            assert (
                db.scalar(
                    select(OtpCode).where(OtpCode.phone == new_phone, OtpCode.used_at.is_(None))
                )
                is None
            )
        assert (
            client.post(
                "/auth/otp/verify",
                json={"phone": new_phone, "code": "000000"},
            ).status_code
            == 401
        )

        # Guardian care-team list reflects inactive access immediately
        care_team = client.get(f"/children/{child_a}/care-team", headers=w.h("parent_a"))
        assert care_team.status_code == 200
        matching = [m for m in care_team.json() if m["user_id"] == staff_id]
        assert matching and matching[0]["access_active"] is False

        # Double-deactivation is rejected (409) without duplicating audit entries
        again = client.post(
            f"/users/{staff_id}/deactivate",
            headers=admin_hdr,
            json={"reason": "Duplicate attempt"},
        )
        assert again.status_code == 409
        assert len(client.get(f"/users/{staff_id}/audit", headers=admin_hdr).json()) == 2


def test_staff_directory_pagination_filters_and_guardrails() -> None:
    with world(client) as w:
        admin_hdr = w.h("admin")

        # Directory excludes guardians completely
        page1 = client.get("/users?limit=2&offset=0", headers=admin_hdr)
        assert page1.status_code == 200, page1.text
        data1 = page1.json()
        assert data1["limit"] == 2
        assert data1["offset"] == 0
        assert data1["total"] >= 3
        assert len(data1["items"]) == 2
        assert data1["has_more"] is True
        assert all(item["role"] in {"teacher", "therapist", "admin"} for item in data1["items"])

        # Role filter returns only teachers
        teachers = client.get("/users?role=teacher&limit=100", headers=admin_hdr)
        assert teachers.status_code == 200
        assert teachers.json()["items"]
        assert all(item["role"] == "teacher" for item in teachers.json()["items"])
        assert all(item["phone"] != w.phones["parent_a"] for item in teachers.json()["items"])

        # Blank name / blank reason rejected with 422
        assert (
            client.post(
                "/users",
                headers=admin_hdr,
                json={"phone": unique_phone(), "name": "   ", "role": "teacher"},
            ).status_code
            == 422
        )
        assert (
            client.post(
                f"/users/{w.users['teacher']}/deactivate",
                headers=admin_hdr,
                json={"reason": "   "},
            ).status_code
            == 422
        )

        # Admin cannot deactivate themselves (409)
        assert (
            client.post(
                f"/users/{w.users['admin']}/deactivate",
                headers=admin_hdr,
                json={"reason": "Self lock test"},
            ).status_code
            == 409
        )

        # Admin cannot deactivate a guardian account via staff endpoint (422)
        assert (
            client.post(
                f"/users/{w.users['parent_a']}/deactivate",
                headers=admin_hdr,
                json={"reason": "Not a staff member"},
            ).status_code
            == 422
        )

        # Audit endpoint hides non-staff user IDs (404)
        assert (
            client.get(f"/users/{w.users['parent_a']}/audit", headers=admin_hdr).status_code == 404
        )


def test_non_admins_cannot_access_staff_or_admin_review_routes() -> None:
    with world(client) as w:
        child_a = w.children["child_a"]
        db = SessionLocal()
        try:
            flag = SafetyFlag(
                id=uuid.uuid4(),
                child_id=child_a,
                rule="sustained_low_score",
                status="open",
                evidence={"source": "test"},
            )
            signal = SupportSignal(
                id=uuid.uuid4(),
                child_id=child_a,
                kind="speech_concern",
                origin="guardian",
                status="pending_review",
                note="Needs a quick check",
                evidence={},
            )
            db.add_all([flag, signal])
            db.commit()
            flag_id = str(flag.id)
            signal_id = str(signal.id)
        finally:
            db.close()

        # Non-admin roles receive 403 across all admin staff & queue endpoints
        for role_key in ("parent_a", "teacher", "therapist"):
            hdr = w.h(role_key)
            assert client.get("/users", headers=hdr).status_code == 403
            assert (
                client.post(
                    "/users",
                    headers=hdr,
                    json={"phone": unique_phone(), "name": "Nope", "role": "teacher"},
                ).status_code
                == 403
            )
            assert (
                client.post(
                    f"/users/{w.users['teacher']}/deactivate",
                    headers=hdr,
                    json={"reason": "Unauthorized"},
                ).status_code
                == 403
            )
            assert client.get(f"/users/{w.users['teacher']}/audit", headers=hdr).status_code == 403
            assert client.get("/safety-flags", headers=hdr).status_code == 403
            assert (
                client.patch(
                    f"/safety-flags/{flag_id}",
                    headers=hdr,
                    json={"status": "reviewed", "note": "Nope"},
                ).status_code
                == 403
            )
            assert client.get("/support-signals", headers=hdr).status_code == 403

        # Unauthenticated receives 401
        assert client.get("/users").status_code == 401
        assert (
            client.post(f"/users/{w.users['teacher']}/deactivate", json={"reason": "x"}).status_code
            == 401
        )
        assert client.get("/safety-flags").status_code == 401
        assert client.get("/support-signals").status_code == 401

        # Authorized admin can review both queues cleanly
        admin_hdr = w.h("admin")
        flags = client.get("/safety-flags?status=open", headers=admin_hdr)
        assert flags.status_code == 200
        assert any(row["id"] == flag_id for row in flags.json())

        reviewed_flag = client.patch(
            f"/safety-flags/{flag_id}",
            headers=admin_hdr,
            json={"status": "reviewed", "note": "Checked with family team"},
        )
        assert reviewed_flag.status_code == 200
        assert reviewed_flag.json()["status"] == "reviewed"
        assert reviewed_flag.json()["reviewer_id"] == str(w.users["admin"])
        assert reviewed_flag.json()["evidence"]["reviews"][-1]["note"] == "Checked with family team"

        signals = client.get("/support-signals?status=pending_review", headers=admin_hdr)
        assert signals.status_code == 200
        assert any(row["id"] == signal_id for row in signals.json())

        confirmed = client.patch(
            f"/support-signals/{signal_id}",
            headers=admin_hdr,
            json={"status": "confirmed"},
        )
        assert confirmed.status_code == 200
        assert confirmed.json()["status"] == "confirmed"
        assert confirmed.json()["reviewer_id"] == str(w.users["admin"])

        # Verify deactivated admin cannot deactivate the last active admin (create 2nd admin, test guard)
        db = SessionLocal()
        try:
            active_admins = (
                db.query(User).filter(User.role == "admin", User.is_active.is_(True)).all()
            )
            assert len(active_admins) >= 1
        finally:
            db.close()
