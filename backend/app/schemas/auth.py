from datetime import datetime
from typing import Literal
from uuid import UUID

from pydantic import BaseModel, ConfigDict, Field, field_validator

from app.onboarding.validation import normalize_phone


class PhoneIn(BaseModel):
    phone: str

    @field_validator("phone")
    @classmethod
    def phone_is_valid(cls, value: str) -> str:
        return normalize_phone(value)


class OtpRequestOut(BaseModel):
    sent: bool
    # Development only: the code, so the app can be tried without an SMS provider.
    dev_code: str | None = None


class OtpVerifyIn(PhoneIn):
    code: str = Field(pattern=r"^\d{6}$")


class TokenOut(BaseModel):
    access_token: str
    token_type: Literal["bearer"] = "bearer"
    # Keep this in secure storage and trade it for a new pair at POST /auth/refresh
    # before (or when) the access token expires. It changes every time it is used.
    refresh_token: str
    expires_in: int  # access-token lifetime, seconds
    user_id: UUID
    role: str


class RefreshIn(BaseModel):
    refresh_token: str = Field(min_length=20, max_length=200)


class UserOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: UUID
    role: str
    phone: str
    name: str | None
    guardian_id: UUID | None
    is_active: bool


class GuardianProfileOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    name: str
    relationship: str


class StaffUserIn(PhoneIn):
    """POST /users (admin only): teacher, therapist and admin accounts."""

    name: str = Field(min_length=1, max_length=200)
    role: Literal["teacher", "therapist", "admin"]

    @field_validator("name")
    @classmethod
    def clean_name(cls, value: str) -> str:
        cleaned = value.strip()
        if not cleaned:
            raise ValueError("name is required")
        return cleaned


class StaffDeactivateIn(BaseModel):
    """POST /users/{user_id}/deactivate (admin only): mandatory written reason."""

    reason: str = Field(min_length=1, max_length=500)

    @field_validator("reason")
    @classmethod
    def clean_reason(cls, value: str) -> str:
        cleaned = value.strip()
        if not cleaned:
            raise ValueError("deactivation reason is required")
        return cleaned


class StaffAuditOut(BaseModel):
    id: UUID
    target_user_id: UUID
    actor_user_id: UUID | None
    actor_name: str | None
    action: Literal["created", "deactivated"]
    reason: str | None
    created_at: datetime


class StaffDirectoryItemOut(BaseModel):
    id: UUID
    role: Literal["teacher", "therapist", "admin"]
    phone: str
    name: str | None
    is_active: bool
    created_at: datetime
    deactivated_at: datetime | None = None
    deactivated_by: UUID | None = None
    deactivated_by_name: str | None = None
    deactivated_reason: str | None = None


class StaffDirectoryPageOut(BaseModel):
    items: list[StaffDirectoryItemOut]
    total: int
    limit: int
    offset: int
    has_more: bool


class CareTeamGrantIn(PhoneIn):
    """Give a teacher or therapist access to this child, by their registered phone."""

    role: Literal["teacher", "therapist"]


class CareTeamGrantOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: UUID
    child_id: UUID
    user_id: UUID
    role: str
    granted_by: UUID
    granted_at: datetime
    revoked_at: datetime | None


class CareTeamMemberOut(CareTeamGrantOut):
    staff_name: str | None
    access_active: bool


class AccessLogOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    user_id: UUID | None
    role: str
    access: str
    method: str
    path: str
    granted: bool
    at: datetime
