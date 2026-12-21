"""School options must use real bearer authentication, including the initial load."""

import uuid
from collections.abc import Callable, Iterator

import pytest
from fastapi.testclient import TestClient
from pydantic import ValidationError
from sqlalchemy import delete

from app.config import Settings, settings
from app.db import SessionLocal
from app.main import app
from app.models import School
from tests.fixtures.auth import auth, make_user, purge

pytestmark = pytest.mark.auth
client = TestClient(app)
URL = "/onboarding/options"
Search = tuple[str, Callable[[str | None], list[str]]]


@pytest.mark.parametrize(
    ("key", "value"),
    [
        ("SCHOOL_SEARCH_MIN_LENGTH", "2"),
        ("SCHOOL_SEARCH_MIN_LENGTH", "abc"),
        ("SCHOOL_SEARCH_LIMIT", "0"),
        ("SCHOOL_SEARCH_LIMIT", "21"),
        ("SCHOOL_SEARCH_LIMIT", "1.5"),
    ],
)
def test_invalid_school_policy(key: str, value: str, monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.setenv(key, value)
    with pytest.raises(ValidationError) as exc:
        Settings()
    assert (key.lower(),) in [error["loc"] for error in exc.value.errors()]


@pytest.mark.parametrize(("minimum", "limit"), [(3, 20), (4, 1)])
def test_valid_school_policy(minimum: int, limit: int, monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.setenv("SCHOOL_SEARCH_MIN_LENGTH", str(minimum))
    monkeypatch.setenv("SCHOOL_SEARCH_LIMIT", str(limit))
    policy = Settings()
    assert (policy.school_search_min_length, policy.school_search_limit) == (minimum, limit)


@pytest.mark.parametrize("params", [{}, {"q": "abc"}])
@pytest.mark.parametrize("headers", [{}, auth("invalid")])
def test_options_require_authentication(params: dict[str, str], headers: dict[str, str]) -> None:
    assert client.get(URL, params=params, headers=headers).status_code == 401


@pytest.fixture
def search() -> Iterator[Search]:
    uid, token, phone = make_user("guardian")
    prefix = uuid.uuid4().hex[:10]
    names = [f"{prefix} School {i:02}" for i in range(23)]
    names += [f"{prefix}{suffix}" for suffix in ("%X", "_X", "AX", "/X")]
    with SessionLocal() as db:
        db.add_all(School(name=name, area="karachi") for name in names)
        db.commit()

    def options(q: str | None) -> list[str]:
        response = client.get(URL, headers=auth(token), params={} if q is None else {"q": q})
        assert response.status_code == 200
        body = response.json()
        assert "karachi" in body["areas"]
        return [s["name"] for s in body["schools"]]

    try:
        yield prefix, options
    finally:
        with SessionLocal() as db:
            db.execute(delete(School).where(School.name.in_(names)))
            db.commit()
        purge([], [uid], [phone])


@pytest.mark.parametrize("query", [None, "", "   ", " Sc ", " S ", "Sc", "S"])
def test_short_search_returns_only_general_options(search: Search, query: str | None) -> None:
    _, options = search
    assert options(query) == []


def test_school_search_is_trimmed_case_insensitive_and_bounded(search: Search) -> None:
    prefix, options = search
    assert options(f"{prefix} School") == [f"{prefix} School {i:02}" for i in range(20)]
    assert options(f"  {prefix.upper()} school  ") == [f"{prefix} School {i:02}" for i in range(20)]
    assert len(options(" Sch ")) == 20


def test_configurable_policy(search: Search, monkeypatch: pytest.MonkeyPatch) -> None:
    _, options = search
    monkeypatch.setattr(settings, "school_search_min_length", 4)
    monkeypatch.setattr(settings, "school_search_limit", 2)
    assert options(" Sch ") == []
    assert len(options(" Scho ")) == 2


@pytest.mark.parametrize("literal", ["%", "_", "/"])
def test_school_search_escapes_like_patterns(search: Search, literal: str) -> None:
    prefix, options = search
    name = f"{prefix}{literal}X"
    assert options(name) == [name]
