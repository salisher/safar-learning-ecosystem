from datetime import datetime
from typing import Literal
from uuid import UUID

from pydantic import BaseModel, Field, field_validator

MediaStatus = Literal["pending", "attached", "abandoned"]


class AudioConsentStatusOut(BaseModel):
    child_id: UUID
    audio_consent_active: bool
    allowed_activities: list[str]
    default_content_type: str
    max_bytes: int
    max_duration_ms: int


class MediaUploadUrlIn(BaseModel):
    child_id: UUID
    activity_run_id: UUID
    kind: Literal["audio", "video"]
    clip_key: str | None = Field(default=None, min_length=1, max_length=128)
    content_type: str | None = Field(default=None, max_length=64)

    @field_validator("clip_key", "content_type")
    @classmethod
    def clean_optional(cls, value: str | None) -> str | None:
        if value is None:
            return None
        cleaned = value.strip()
        return cleaned or None


class MediaUploadUrlOut(BaseModel):
    media_object_id: UUID
    upload_url: str
    storage_key: str
    status: MediaStatus = "pending"
    already_attached: bool = False
    content_type: str | None = None
    expires_at: datetime | None = None


class MediaUploadContentOut(BaseModel):
    media_object_id: UUID
    storage_key: str
    byte_size: int
    content_type: str
    status: MediaStatus


class MediaAttachIn(BaseModel):
    duration_ms: int | None = Field(default=None, ge=1, le=120_000)
    prompt_locale: Literal["en", "ur", "ur-Latn"] | None = None


class MediaAttachmentOut(BaseModel):
    media_object_id: UUID
    child_id: UUID
    activity_run_id: UUID
    kind: Literal["audio", "video"]
    storage_key: str
    clip_key: str | None = None
    status: MediaStatus
    content_type: str | None = None
    byte_size: int | None = None
    duration_ms: int | None = None
    attached_at: datetime | None = None


class MediaCleanupOut(BaseModel):
    abandoned_count: int
