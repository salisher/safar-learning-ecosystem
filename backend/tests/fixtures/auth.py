"""A small world of real users and children for the authorization tests."""

import uuid
from collections.abc import Iterator
from contextlib import contextmanager
from dataclasses import dataclass, field

from fastapi.testclient import TestClient
from sqlalchemy import delete, or_

from app.auth.tokens import issue_token
from app.db import SessionLocal
from app.models import (
    AccessLog,
    ActivityRun,
    AdminAction,
    CareTeamGrant,
    Child,
    ChildSession,
    Consent,
    Guardian,
    OtpCode,
    Plan,
    PlanModule,
    SafetyFlag,
    SignalEvent,
    SkillScore,
    SupportSignal,
    User,
    Week1Progress,
)


def unique_phone() -> str:
    return f"+9231{uuid.uuid4().int % 10**8:08d}"


def auth(token: str) -> dict[str, str]:
    return {"Authorization": f"Bearer {token}"}


def onboarding_payload(phone: str, teacher_share: bool = True) -> dict:
    return {
        "guardian_name": "Test Guardian",
        "guardian_relationship": "mother",
        "guardian_phone": phone,
        "locale": "en",
        "child_name": "Test Child",
        "date_of_birth": "2018-01-01",
        "area": "karachi",
        "schooling": "home_school",
        "home_languages": ["urdu"],
        "consent": {
            "terms": True,
            "audio": False,
            "video": False,
            "teacher_share": teacher_share,
        },
    }


@dataclass
class World:
    client: TestClient
    tokens: dict[str, str] = field(default_factory=dict)
    users: dict[str, uuid.UUID] = field(default_factory=dict)
    phones: dict[str, str] = field(default_factory=dict)
    children: dict[str, uuid.UUID] = field(default_factory=dict)

    def h(self, who: str) -> dict[str, str]:
        return auth(self.tokens[who])


def make_user(role: str, phone: str | None = None) -> tuple[uuid.UUID, str, str]:
    phone = phone or unique_phone()
    db = SessionLocal()
    try:
        user = User(role=role, phone=phone, name=f"Test {role}")
        db.add(user)
        db.commit()
        return user.id, issue_token(user.id), phone
    finally:
        db.close()


@contextmanager
def world(client: TestClient, teacher_share: bool = True) -> Iterator[World]:
    """Two guardians with one child each (onboarded through the API with their own
    tokens), plus a teacher, a therapist and an admin with no grants yet."""
    w = World(client=client)
    try:
        for name in ("parent_a", "parent_b", "teacher", "therapist", "admin"):
            role = "guardian" if name.startswith("parent") else name
            w.users[name], w.tokens[name], w.phones[name] = make_user(role)
        for parent, child in (("parent_a", "child_a"), ("parent_b", "child_b")):
            response = client.post(
                "/onboarding",
                json=onboarding_payload(w.phones[parent], teacher_share),
                headers=w.h(parent),
            )
            assert response.status_code == 200, response.text
            w.children[child] = uuid.UUID(response.json()["child_id"])
        yield w
    finally:
        purge(list(w.children.values()), list(w.users.values()), list(w.phones.values()))


def purge(child_ids: list[uuid.UUID], user_ids: list[uuid.UUID], phones: list[str]) -> None:
    db = SessionLocal()
    try:
        db.execute(delete(AdminAction).where(AdminAction.admin_id.in_(user_ids)))
        db.execute(
            delete(AccessLog).where(
                or_(AccessLog.child_id.in_(child_ids), AccessLog.user_id.in_(user_ids))
            )
        )
        db.execute(delete(CareTeamGrant).where(CareTeamGrant.child_id.in_(child_ids)))
        plan_ids = [p.id for p in db.query(Plan).filter(Plan.child_id.in_(child_ids))]
        db.execute(delete(PlanModule).where(PlanModule.plan_id.in_(plan_ids)))
        for model in (Plan, SkillScore, SafetyFlag, SupportSignal, Week1Progress, SignalEvent):
            db.execute(delete(model).where(model.child_id.in_(child_ids)))
        session_ids = [
            s.id for s in db.query(ChildSession).filter(ChildSession.child_id.in_(child_ids))
        ]
        db.execute(delete(ActivityRun).where(ActivityRun.session_id.in_(session_ids)))
        db.execute(delete(ChildSession).where(ChildSession.child_id.in_(child_ids)))
        guardian_ids = [c.guardian_id for c in db.query(Child).filter(Child.id.in_(child_ids))]
        db.execute(delete(Consent).where(Consent.child_id.in_(child_ids)))
        db.execute(delete(Child).where(Child.id.in_(child_ids)))
        db.execute(delete(User).where(User.id.in_(user_ids)))
        db.execute(delete(User).where(User.phone.in_(phones)))
        db.execute(delete(Guardian).where(Guardian.id.in_(guardian_ids)))
        db.execute(delete(Guardian).where(Guardian.phone.in_(phones)))
        db.execute(delete(OtpCode).where(OtpCode.phone.in_(phones)))
        db.commit()
    finally:
        db.close()
