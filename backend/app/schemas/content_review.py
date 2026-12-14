import re
from datetime import datetime
from typing import Any, Literal
from uuid import UUID

from pydantic import BaseModel, Field, field_validator

from app.schemas.events import REGISTERED_ACTIVITIES

APPROVED_LOCALES = frozenset({"en", "ur", "ur-Latn", "ur_Latn"})
_VERSION_RE = re.compile(r"^[0-9]{4}\.[0-9]{2}\.[0-9]+(-[a-z0-9]{1,12})?$")


class ContentDraftCreateIn(BaseModel):
    activity: str
    content_version: str = Field(min_length=6, max_length=32)
    activity_version: str | None = Field(default=None, min_length=1, max_length=32)
    locales: list[str] | None = None
    timing: dict[str, Any] | None = None
    assets: dict[str, Any] | None = None
    trial_schema: dict[str, Any] | None = None

    @field_validator("activity")
    @classmethod
    def valid_activity(cls, value: str) -> str:
        if value not in REGISTERED_ACTIVITIES:
            raise ValueError(f"unregistered activity: {value!r}")
        return value

    @field_validator("content_version")
    @classmethod
    def valid_version(cls, value: str) -> str:
        cleaned = value.strip()
        if not _VERSION_RE.match(cleaned):
            raise ValueError("content_version must match YYYY.MM.N (e.g. 2026.12.2)")
        return cleaned

    @field_validator("locales")
    @classmethod
    def valid_locales(cls, value: list[str] | None) -> list[str] | None:
        if value is None:
            return None
        cleaned = list(dict.fromkeys(v.strip() for v in value if v.strip()))
        invalid = [loc for loc in cleaned if loc not in APPROVED_LOCALES]
        if invalid:
            raise ValueError(f"unsupported locale(s): {', '.join(invalid)}")
        return cleaned


class ContentApproveIn(BaseModel):
    note: str = Field(min_length=1, max_length=500)

    @field_validator("note")
    @classmethod
    def clean_note(cls, value: str) -> str:
        cleaned = value.strip()
        if not cleaned:
            raise ValueError("approval note is required")
        return cleaned


class ContentVersionOut(BaseModel):
    id: UUID | None = None
    source: Literal["builtin", "database"]
    activity: str
    activity_version: str
    content_version: str
    status: Literal["draft", "approved", "published"]
    locales: list[str]
    timing: dict[str, Any]
    assets: dict[str, Any]
    has_approved_locales: bool
    has_assets: bool
    ready_to_publish: bool
    created_at: datetime | None = None
    approved_by: UUID | None = None
    approved_by_name: str | None = None
    approved_at: datetime | None = None
    approval_note: str | None = None
    published_by: UUID | None = None
    published_by_name: str | None = None
    published_at: datetime | None = None
