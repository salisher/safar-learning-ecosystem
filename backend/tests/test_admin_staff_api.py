from collections.abc import Iterator
from concurrent.futures import ThreadPoolExecutor
from datetime import timedelta
from threading import Barrier
from uuid import UUID, uuid4

import pytest
from fastapi.testclient import TestClient
from sqlalchemy import delete, select

from app.config import settings
from app.db import SessionLocal
from app.main import app
from app.models import AdminAction, RefreshToken, SafetyFlag, SupportSignal, User
from tests.fixtures.auth import auth, make_user, purge, unique_phone, world

pytestmark = pytest.mark.auth
client = TestClient(app)


@pytest.fixture
def staff() -> Iterator[tuple[str, list[UUID], list[str]]]:
    user_id, token, phone = make_user("admin")
    ids, phones = [user_id], [phone]
    try:
        yield token, ids, phones
    finally:
        with SessionLocal.begin() as db:
            db.execute(delete(AdminAction).where(AdminAction.admin_id.in_(ids)))
        purge([], ids, phones)


def login(phone: str) -> dict:
    code = client.post("/auth/otp/request", json={"phone": phone})
    assert code.status_code == 200
    response = client.post(
        "/auth/otp/verify", json={"phone": phone, "code": code.json()["dev_code"]}
    )
    assert response.status_code == 200, response.text
    return response.json()


def create(staff: tuple[str, list[UUID], list[str]], role: str, name: str) -> dict:
    token, ids, phones = staff
    phone = unique_phone()
    phones.append(phone)
    response = client.post(
        "/users",
        headers=auth(token),
        json={"name": f"  {name}  ", "role": role, "phone": f"0{phone[3:7]}-{phone[7:]}"},
    )
    assert response.status_code == 201, response.text
    account = response.json()
    ids.append(UUID(account["id"]))
    assert account["phone"] == phone and account["name"] == name
    return account


def test_directory_creation_validation_and_details(staff, monkeypatch) -> None:
    monkeypatch.setattr(settings, "env", "development")
    token, ids, phones = staff
    session = login(phones[0])
    assert session["role"] == "admin"
    assert client.get("/auth/me", headers=auth(session["access_token"])).json()["id"] == str(ids[0])
    tag = f"B04 {uuid4().hex[:8]}"
    accounts = [create(staff, role, f"{tag} {role}") for role in ("teacher", "therapist", "admin")]
    guardian_id, _, guardian_phone = make_user("guardian")
    ids.append(guardian_id)
    phones.append(guardian_phone)
    with SessionLocal.begin() as db:
        db.get(User, guardian_id).name = tag

    request = {"name": "New staff", "phone": accounts[0]["phone"], "role": "teacher"}
    assert client.post("/users", headers=auth(token), json=request).status_code == 409
    for change in ({"phone": "123"}, {"role": "guardian"}, {"name": "  "}):
        response = client.post("/users", headers=auth(token), json=request | change)
        assert response.status_code == 422

    def directory(**params):
        response = client.get("/admin/staff", headers=auth(token), params=params)
        assert response.status_code == 200
        return response.json()

    first = directory(search=tag.lower(), limit=2)
    second = directory(search=tag, limit=2, offset=2)
    assert first["total"] == second["total"] == 3
    assert len(first["items"]) == 2 and len(second["items"]) == 1
    assert directory(search=tag, limit=2) == first
    assert {row["id"] for row in first["items"] + second["items"]} == {a["id"] for a in accounts}
    teacher = directory(search=f"0{accounts[0]['phone'][3:]}", role="teacher", status="active")
    assert teacher["items"][0]["role"] == "teacher"
    assert teacher["total"] == 1
    assert directory(search=tag, status="deactivated")["items"] == []
    assert directory(search=tag, offset=50)["items"] == []
    summary = client.get("/admin/staff/summary", headers=auth(token))
    assert summary.status_code == 200
    assert summary.json()["active"] >= 4
    assert client.get(f"/admin/staff/{guardian_id}", headers=auth(token)).status_code == 404
    assert client.get("/admin/staff/not-a-uuid", headers=auth(token)).status_code == 422
    for account in accounts:
        details = client.get(f"/admin/staff/{account['id']}", headers=auth(token)).json()
        assert details["created_at"] and details["deactivated_at"] is None
        assert details["can_deactivate"] is True
        assert "guardian_id" not in details and "access_token" not in details
    with SessionLocal() as db:
        actions = db.scalars(select(AdminAction).where(AdminAction.admin_id == ids[0])).all()
        assert {a.target_id for a in actions} == {UUID(a["id"]) for a in accounts}
        assert all(a.action == "staff_created" and a.new_status == "active" for a in actions)


def test_deactivation_sessions_history_and_repeated_request(staff, monkeypatch) -> None:
    monkeypatch.setattr(settings, "env", "development")
    token, ids, _ = staff
    teacher = create(staff, "teacher", "Fictional Teacher")
    path = f"/admin/staff/{teacher['id']}/deactivate"
    first, second = login(teacher["phone"]), login(teacher["phone"])
    spent = first["refresh_token"]
    rotated = client.post("/auth/refresh", json={"refresh_token": spent})
    assert rotated.status_code == 200
    old_code = client.post("/auth/otp/request", json={"phone": teacher["phone"]}).json()["dev_code"]
    for invalid in ({}, {"reason": "  \t\n"}):
        assert client.post(path, headers=auth(token), json=invalid).status_code == 422
    assert (
        client.post(
            f"/admin/staff/{uuid4()}/deactivate", headers=auth(token), json={"reason": "Test"}
        ).status_code
        == 404
    )
    response = client.post(path, headers=auth(token), json={"reason": "  Fictional reassignment  "})
    assert response.status_code == 200, response.text
    detail = response.json()
    assert not detail["is_active"] and not detail["can_deactivate"]
    assert detail["deactivated_by"] == str(ids[0])
    assert detail["deactivation_reason"] == "Fictional reassignment"
    assert client.post(path, headers=auth(token), json={"reason": "Repeated"}).json() == detail
    assert client.get(f"/admin/staff/{teacher['id']}", headers=auth(token)).json() == detail
    filtered = client.get(
        "/admin/staff",
        headers=auth(token),
        params={
            "status": "deactivated",
            "search": teacher["phone"],
        },
    ).json()
    assert filtered["total"] == 1 and filtered["items"][0]["id"] == teacher["id"]
    for pair in (first, second, rotated.json()):
        for protected in ("/auth/me", "/me/children", "/classes", "/admin/staff"):
            assert client.get(protected, headers=auth(pair["access_token"])).status_code == 401
        assert (
            client.post("/auth/refresh", json={"refresh_token": pair["refresh_token"]}).status_code
            == 401
        )
    assert (
        client.post(
            "/auth/otp/verify",
            json={
                "phone": teacher["phone"],
                "code": old_code,
            },
        ).status_code
        == 401
    )
    assert (
        client.post("/auth/otp/request", json={"phone": teacher["phone"]}).json()["dev_code"]
        is None
    )
    with SessionLocal() as db:
        action = db.scalars(
            select(AdminAction).where(
                AdminAction.target_id == UUID(teacher["id"]),
                AdminAction.action == "staff_deactivated",
            )
        ).one()
        assert action.admin_id == ids[0] and action.at.utcoffset() == timedelta()
        assert (action.previous_status, action.new_status, action.reason) == (
            "active",
            "deactivated",
            "Fictional reassignment",
        )
        tokens = db.scalars(
            select(RefreshToken).where(RefreshToken.user_id == UUID(teacher["id"]))
        ).all()
        assert len(tokens) == 3 and all(t.revoked_at is not None for t in tokens)


def test_last_and_self_admin_and_reciprocal_deactivation(staff) -> None:
    token, ids, _ = staff
    self_path = f"/admin/staff/{ids[0]}/deactivate"
    with SessionLocal() as db:
        admins = db.scalars(select(User.id).where(User.role == "admin", User.is_active)).all()
    assert admins == [ids[0]], "run this suite against a fresh isolated test database"
    last = client.post(self_path, headers=auth(token), json={"reason": "Test"})
    assert last.status_code == 409 and "last active" in last.json()["detail"]
    peer_id, peer_token, peer_phone = make_user("admin")
    staff[1].append(peer_id)
    staff[2].append(peer_phone)
    self_response = client.post(self_path, headers=auth(token), json={"reason": "Test"})
    assert self_response.status_code == 409 and "own account" in self_response.json()["detail"]

    barrier = Barrier(2)

    def deactivate(caller: str, target: UUID) -> int:
        barrier.wait(timeout=5)
        return client.post(
            f"/admin/staff/{target}/deactivate",
            headers=auth(caller),
            json={"reason": "Test"},
        ).status_code

    with ThreadPoolExecutor(max_workers=2) as pool:
        a = pool.submit(deactivate, token, peer_id)
        b = pool.submit(deactivate, peer_token, ids[0])
        assert sorted([a.result(timeout=10), b.result(timeout=10)]) == [200, 401]
    with SessionLocal() as db:
        assert len(db.scalars(select(User).where(User.role == "admin", User.is_active)).all()) == 1


def test_otp_and_refresh_racing_deactivation_cannot_leave_a_live_session(
    staff, monkeypatch
) -> None:
    monkeypatch.setattr(settings, "env", "development")
    token, _, _ = staff
    teacher = create(staff, "teacher", "Fictional Race Test")
    phone, teacher_id = teacher["phone"], teacher["id"]
    session = login(phone)
    code = client.post("/auth/otp/request", json={"phone": phone}).json()["dev_code"]
    barrier = Barrier(3)

    def post(path: str, body: dict, headers: dict | None = None):
        barrier.wait(timeout=8)
        return client.post(path, headers=headers, json=body)

    with ThreadPoolExecutor(max_workers=3) as pool:
        otp = pool.submit(post, "/auth/otp/verify", {"phone": phone, "code": code})
        refresh = pool.submit(post, "/auth/refresh", {"refresh_token": session["refresh_token"]})
        deactivate = pool.submit(
            post, f"/admin/staff/{teacher_id}/deactivate", {"reason": "Race test"}, auth(token)
        )
        assert deactivate.result(timeout=10).status_code == 200
        for request in (otp, refresh):
            response = request.result(timeout=10)
            assert response.status_code in (200, 401)
            if response.status_code == 200:
                assert (
                    client.get(
                        "/auth/me", headers=auth(response.json()["access_token"])
                    ).status_code
                    == 401
                )
    with SessionLocal() as db:
        assert not db.scalars(
            select(RefreshToken).where(
                RefreshToken.user_id == UUID(teacher_id), RefreshToken.revoked_at.is_(None)
            )
        ).all()


def test_review_permissions_and_administrative_audit() -> None:
    with world(client) as scenario:
        try:
            admin = scenario.h("admin")
            target = scenario.users["teacher"]
            body = {"reason": "Fictional test"}
            paths = [
                ("GET", "/admin/staff", None),
                ("GET", f"/admin/staff/{target}", None),
                ("GET", "/admin/staff/summary", None),
                ("POST", f"/admin/staff/{target}/deactivate", body),
                ("POST", "/users", {"name": "Sample", "phone": unique_phone(), "role": "teacher"}),
                ("GET", "/admin/reviews/queues", None),
                ("GET", "/safety-flags", None),
                ("GET", "/support-signals", None),
            ]
            for verb, path, data in paths:
                assert client.request(verb, path, json=data).status_code == 401
                for role in ("parent_a", "teacher", "therapist"):
                    assert (
                        client.request(verb, path, json=data, headers=scenario.h(role)).status_code
                        == 403
                    )
            assert client.get("/admin/reviews/queues", headers=admin).json() == {"queues": []}
            with SessionLocal.begin() as db:
                child_id = scenario.children["child_a"]
                flag = SafetyFlag(child_id=child_id, rule="test", evidence={}, status="open")
                signal = SupportSignal(
                    child_id=child_id,
                    kind="speech_concern",
                    origin="teacher",
                    status="pending_review",
                    evidence={},
                )
                db.add_all([flag, signal])
                db.flush()
                flag_id, signal_id = flag.id, signal.id
            for path, status in (
                (f"/safety-flags/{flag_id}", "reviewed"),
                (f"/support-signals/{signal_id}", "dismissed"),
            ):
                assert client.patch(path, headers=admin, json={"status": status}).status_code == 200
                assert client.patch(path, headers=admin, json={"status": status}).status_code == 409
            with SessionLocal() as db:
                actions = db.scalars(
                    select(AdminAction).where(
                        AdminAction.admin_id == scenario.users["admin"],
                    )
                ).all()
                assert {
                    (a.target_id, a.action, a.previous_status, a.new_status) for a in actions
                } == {
                    (flag_id, "safety_flag_reviewed", "open", "reviewed"),
                    (signal_id, "support_signal_reviewed", "pending_review", "dismissed"),
                }
        finally:
            with SessionLocal.begin() as db:
                db.execute(
                    delete(AdminAction).where(AdminAction.admin_id == scenario.users["admin"])
                )
