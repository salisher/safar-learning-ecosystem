from typing import Any, Literal

from pydantic import BaseModel

ReviewStatus = Literal["approved", "provisional_pending_content_review"]


class ActivityManifestOut(BaseModel):
    activity: str
    activity_version: str
    content_version: str
    review_status: ReviewStatus
    locales: list[str]
    timing: dict[str, Any]
    assets: dict[str, Any]
    trial_schema: dict[str, Any]


class CatalogOnlyActivityOut(BaseModel):
    activity: str
    activity_version: str
    content_version: None = None
    review_status: Literal["unpublished"] = "unpublished"
    availability: Literal["catalog_only"] = "catalog_only"
    locales: list[str] = []
    events: dict[str, dict[str, str]]
    media_requirements: str
    requires_audio_consent: bool = False


CatalogEntryOut = ActivityManifestOut | CatalogOnlyActivityOut
