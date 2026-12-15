"""Login (phone OTP), roles, per-child access and the audit log. Runs with real tokens."""

import uuid

import pytest
from fastapi.testclient import TestClient
from sqlalchemy import select

from app.config import settings
from app.db import SessionLocal
from app.main import app
from app.models import AccessLog, Plan, User
from tests.fixtures.auth import auth, onboarding_payload, purge, unique_phone, world
from tests.fixtures.events import make_api_event

pytestmark = pytest.mark.auth
client = TestClient(app)


# --- login -------------------------------------------------------------------------


def test_otp_login_creates_a_guardian_who_can_onboard_their_own_child() -> None:
    phone = unique_phone()
    child_ids: list[uuid.UUID] = []
    try:
        sent = client.post("/auth/otp/request", json={"phone": phone})
        assert sent.status_code == 200
        code = sent.json()["dev_code"]
        assert code and len(code) == 6

        token = client.post("/auth/otp/verify", json={"phone": phone, "code": code}).json()
        assert token["role"] == "guardian"
        h = auth(token["access_token"])
        assert client.get("/auth/me", headers=h).json()["guardian_id"] is None

        onboarded = client.post("/onboarding", json=onboarding_payload(phone), headers=h)
        assert onboarded.status_code == 200
        child_ids.append(uuid.UUID(onboarded.json()["child_id"]))
        assert client.get("/auth/me", headers=h).json()["guardian_id"] == (
            onboarded.json()["guardian_id"]
        )
        assert client.get(f"/children/{child_ids[0]}/profile", headers=h).status_code == 200

        # The code is single use.
        again = client.post("/auth/otp/verify", json={"phone": phone, "code": code})
        assert again.status_code == 401
    finally:
        purge(child_ids, [], [phone])


def test_wrong_codes_run_out_and_requests_are_rate_limited() -> None:
    phone = unique_phone()
    try:
        code = client.post("/auth/otp/request", json={"phone": phone}).json()["dev_code"]
        wrong = "000000" if code != "000000" else "111111"
        for _ in range(settings.otp_max_attempts):
            bad = client.post("/auth/otp/verify", json={"phone": phone, "code": wrong})
            assert bad.status_code == 401
        # Attempts used up: even the right code no longer works.
        right = client.post("/auth/otp/verify", json={"phone": phone, "code": code})
        assert right.status_code == 401

        for _ in range(settings.otp_max_requests - 1):
            assert client.post("/auth/otp/request", json={"phone": phone}).status_code == 200
        assert client.post("/auth/otp/request", json={"phone": phone}).status_code == 429
    finally:
        purge([], [], [phone])


def test_requests_without_a_valid_token_are_refused() -> None:
    child = uuid.uuid4()
    assert client.get(f"/children/{child}/profile").status_code == 401
    bad = {"Authorization": "Bearer not-a-token"}
    assert client.get(f"/children/{child}/profile", headers=bad).status_code == 401


def test_cannot_onboard_with_someone_elses_phone() -> None:
    with world(client) as w:
        response = client.post(
            "/onboarding", json=onboarding_payload(unique_phone()), headers=w.h("parent_a")
        )
        assert response.status_code == 403
        staff = client.post(
            "/onboarding", json=onboarding_payload(w.phones["teacher"]), headers=w.h("teacher")
        )
        assert staff.status_code == 403


def test_deactivated_user_is_locked_out_at_once() -> None:
    with world(client) as w:
        db = SessionLocal()
        try:
            user = db.get(User, w.users["parent_a"])
            assert user is not None
            user.is_active = False
            db.commit()
        finally:
            db.close()
        path = f"/children/{w.children['child_a']}/profile"
        assert client.get(path, headers=w.h("parent_a")).status_code == 401


# --- guardians ---------------------------------------------------------------------


def test_guardian_sees_only_their_own_child() -> None:
    with world(client) as w:
        a, b = w.children["child_a"], w.children["child_b"]
        assert client.get(f"/children/{a}/profile", headers=w.h("parent_a")).status_code == 200
        assert client.get(f"/children/{b}/profile", headers=w.h("parent_a")).status_code == 403
        assert (
            client.patch(f"/children/{b}", json={"name": "x"}, headers=w.h("parent_a")).status_code
            == 403
        )


def test_events_for_another_child_are_rejected() -> None:
    with world(client) as w:
        mine = make_api_event(w.children["child_a"])
        theirs = make_api_event(w.children["child_b"])
        body = {"events": [mine, theirs]}
        result = client.post("/events/batch", json=body, headers=w.h("parent_a")).json()
        assert (result["accepted"], result["rejected"]) == (1, 1)
        assert result["rejected_events"] == [
            {"event_id": theirs["event_id"], "reason": "no_access"}
        ]


def test_guardian_cannot_override_a_plan_or_recompute_scores() -> None:
    with world(client) as w:
        a = w.children["child_a"]
        plan = {"modules": [{"module": "focus_attention", "weight": 1.0}], "rationale": {}}
        assert (
            client.put(f"/children/{a}/plan", json=plan, headers=w.h("parent_a")).status_code == 403
        )
        assert client.post(f"/children/{a}/score", headers=w.h("parent_a")).status_code == 403


# --- teachers and therapists --------------------------------------------------------


def test_teacher_needs_a_grant_and_teacher_share_consent() -> None:
    with world(client) as w:
        a = w.children["child_a"]
        profile = f"/children/{a}/profile"
        assert client.get(profile, headers=w.h("teacher")).status_code == 403

        grant = client.post(
            f"/children/{a}/care-team",
            json={"phone": w.phones["teacher"], "role": "teacher"},
            headers=w.h("parent_a"),
        )
        assert grant.status_code == 201
        assert client.get(profile, headers=w.h("teacher")).status_code == 200
        session = client.post("/sessions", json={"child_id": str(a)}, headers=w.h("teacher"))
        assert session.status_code == 201
        # Still no access to a child they weren't given.
        b_profile = f"/children/{w.children['child_b']}/profile"
        assert client.get(b_profile, headers=w.h("teacher")).status_code == 403

        # The guardian turns teacher sharing off: access stops without touching the grant.
        consent = {"version": "1.0", "audio": False, "video": False, "teacher_share": False}
        assert (
            client.post(f"/children/{a}/consent", json=consent, headers=w.h("parent_a")).status_code
            == 200
        )
        assert client.get(profile, headers=w.h("teacher")).status_code == 403


def test_teacher_grant_is_refused_without_teacher_share() -> None:
    with world(client, teacher_share=False) as w:
        grant = client.post(
            f"/children/{w.children['child_a']}/care-team",
            json={"phone": w.phones["teacher"], "role": "teacher"},
            headers=w.h("parent_a"),
        )
        assert grant.status_code == 409


def test_revoked_grant_ends_access() -> None:
    with world(client) as w:
        a = w.children["child_a"]
        grant = client.post(
            f"/children/{a}/care-team",
            json={"phone": w.phones["therapist"], "role": "therapist"},
            headers=w.h("parent_a"),
        ).json()
        assert client.get(f"/children/{a}/profile", headers=w.h("therapist")).status_code == 200
        revoked = client.delete(f"/children/{a}/care-team/{grant['id']}", headers=w.h("parent_a"))
        assert revoked.json()["revoked_at"] is not None
        assert client.get(f"/children/{a}/profile", headers=w.h("therapist")).status_code == 403


def test_therapist_overrides_a_plan_and_is_named_in_it() -> None:
    with world(client) as w:
        a = w.children["child_a"]
        client.post(
            f"/children/{a}/care-team",
            json={"phone": w.phones["therapist"], "role": "therapist"},
            headers=w.h("parent_a"),
        )
        plan = {"modules": [{"module": "focus_attention", "weight": 1.0}], "rationale": {}}
        plan["rationale"] = {"reason": "Support a new practice routine"}
        response = client.put(f"/children/{a}/plan", json=plan, headers=w.h("therapist"))
        assert response.status_code == 200
        db = SessionLocal()
        try:
            row = db.scalars(select(Plan).where(Plan.child_id == a)).one()
            assert row.rationale["overridden_by"] == str(w.users["therapist"])
        finally:
            db.close()
        # A therapist reviews; they don't run play sessions.
        session = client.post("/sessions", json={"child_id": str(a)}, headers=w.h("therapist"))
        assert session.status_code == 403


def test_only_guardians_add_to_the_care_team() -> None:
    with world(client) as w:
        response = client.post(
            f"/children/{w.children['child_a']}/care-team",
            json={"phone": w.phones["therapist"], "role": "therapist"},
            headers=w.h("admin"),
        )
        assert response.status_code == 403


# --- support signals ----------------------------------------------------------------


def test_support_signal_origin_and_reviewer_come_from_the_caller() -> None:
    with world(client) as w:
        a = w.children["child_a"]
        as_teacher = client.post(
            f"/children/{a}/support-signals",
            json={"kind": "speech_concern", "origin": "teacher"},
            headers=w.h("parent_a"),
        )
        assert as_teacher.status_code == 403

        raised = client.post(
            f"/children/{a}/support-signals",
            json={"kind": "speech_concern", "origin": "guardian"},
            headers=w.h("parent_a"),
        ).json()
        assert raised["submitted_by"] == str(w.users["parent_a"])

        # The guardian can't confirm their own concern; the admin team can, as itself.
        path = f"/support-signals/{raised['id']}"
        body = {"status": "confirmed", "reviewer_id": str(uuid.uuid4())}
        assert client.patch(path, json=body, headers=w.h("parent_a")).status_code == 403
        reviewed = client.patch(path, json=body, headers=w.h("admin"))
        assert reviewed.status_code == 200
        assert reviewed.json()["reviewer_id"] == str(w.users["admin"])


# --- admin and staff accounts -------------------------------------------------------


def test_admin_views_any_child_but_cannot_edit_onboarding_or_consent() -> None:
    with world(client) as w:
        a = w.children["child_a"]
        assert client.get(f"/children/{a}/profile", headers=w.h("admin")).status_code == 200
        assert (
            client.patch(f"/children/{a}", json={"name": "x"}, headers=w.h("admin")).status_code
            == 403
        )


def test_only_admins_create_staff_accounts() -> None:
    with world(client) as w:
        phone = unique_phone()
        body = {"phone": phone, "name": "New Therapist", "role": "therapist"}
        assert client.post("/users", json=body, headers=w.h("parent_a")).status_code == 403
        created = client.post("/users", json=body, headers=w.h("admin"))
        assert created.status_code == 201
        w.phones["new"] = phone
        assert client.post("/users", json=body, headers=w.h("admin")).status_code == 409


# --- audit log ----------------------------------------------------------------------


def test_every_access_is_logged_including_refusals() -> None:
    with world(client) as w:
        a = w.children["child_a"]
        client.get(f"/children/{a}/profile", headers=w.h("admin"))
        client.get(f"/children/{a}/profile", headers=w.h("teacher"))  # refused

        log = client.get(f"/children/{a}/access-log", headers=w.h("parent_a"))
        assert log.status_code == 200
        entries = {(e["role"], e["granted"]) for e in log.json()}
        assert ("admin", True) in entries
        assert ("teacher", False) in entries

        db = SessionLocal()
        try:
            refused = db.scalars(
                select(AccessLog).where(
                    AccessLog.child_id == a, AccessLog.user_id == w.users["teacher"]
                )
            ).one()
            assert (refused.access, refused.method, refused.granted) == ("view", "GET", False)
        finally:
            db.close()

        # Only the guardian reads the log.
        assert client.get(f"/children/{a}/access-log", headers=w.h("admin")).status_code == 403
