import uuid
from datetime import UTC, datetime, timedelta
from typing import Literal
from uuid import UUID

from fastapi import APIRouter, Depends, HTTPException, Request
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.auth.access import Access, Principal, authorize_child, lock_child
from app.auth.deps import current_principal, require_roles
from app.catalog.week1 import CATALOG_ONLY
from app.consent import active_consent as _active_consent
from app.db import get_db
from app.models import ActivityRun, Child, ChildSession, Consent, MediaObject
from app.schemas.media import (
    AudioConsentStatusOut,
    MediaAttachIn,
    MediaAttachmentOut,
    MediaCleanupOut,
    MediaStatus,
    MediaUploadContentOut,
    MediaUploadUrlIn,
    MediaUploadUrlOut,
)
from app.speech.service import ACTIVITY, VERSION, register_attempt, wav_duration_ms
from app.storage import (
    delete_object_quietly,
    head_object_size,
    presigned_upload_url,
    put_object_bytes,
    read_object_bytes,
)

router = APIRouter(tags=["media"])

# Universal Whisper-compatible default format: 16 kHz mono WAV.
DEFAULT_AUDIO_CONTENT_TYPE = "audio/wav"
ALLOWED_AUDIO_CONTENT_TYPES = frozenset(
    {
        "audio/wav",
        "audio/x-wav",
        "audio/wave",
        "audio/mp4",
        "audio/m4a",
        "audio/webm",
        "audio/ogg",
    }
)
MAX_AUDIO_BYTES = 10 * 1024 * 1024  # 10 MB cap per clip
MAX_DURATION_MS = 120_000  # 2 minutes cap per clip
PENDING_UPLOAD_TTL = timedelta(minutes=15)

AUDIO_CAPTURE_ACTIVITIES = frozenset(
    key for key, entry in CATALOG_ONLY.items() if entry.requires_audio_consent
)


def _has_kind_consent(consent: Consent | None, kind: str) -> bool:
    if consent is None:
        return False
    return consent.audio if kind == "audio" else consent.video


def _normalize_audio_content_type(raw: str | None) -> str:
    if raw is None:
        return DEFAULT_AUDIO_CONTENT_TYPE
    base = raw.split(";", 1)[0].strip().lower()
    if base not in ALLOWED_AUDIO_CONTENT_TYPES:
        raise HTTPException(
            status_code=422,
            detail=f"Unsupported audio content type: {base or 'empty'}",
        )
    return base


def _media_status(value: str) -> MediaStatus:
    if value == "attached":
        return "attached"
    if value == "abandoned":
        return "abandoned"
    return "pending"


def _media_kind(value: str) -> Literal["audio", "video"]:
    return "video" if value == "video" else "audio"


def _attachment_out(media: MediaObject) -> MediaAttachmentOut:
    return MediaAttachmentOut(
        media_object_id=media.id,
        child_id=media.child_id,
        activity_run_id=media.activity_run_id,
        kind=_media_kind(media.kind),
        storage_key=media.storage_key,
        clip_key=media.clip_key,
        status=_media_status(media.status),
        content_type=media.content_type,
        byte_size=media.byte_size,
        duration_ms=media.duration_ms,
        attached_at=media.attached_at,
    )


@router.get("/children/{child_id}/audio-consent", response_model=AudioConsentStatusOut)
def get_audio_consent_status(
    child_id: UUID,
    request: Request,
    principal: Principal = Depends(current_principal),
    db: Session = Depends(get_db),
) -> AudioConsentStatusOut:
    """B05: Live server-side check of whether audio capture is permitted for this child."""
    if db.get(Child, child_id) is None:
        raise HTTPException(status_code=404, detail="Child not found")
    authorize_child(db, principal, child_id, Access.PLAY, request)
    consent = _active_consent(db, child_id)
    return AudioConsentStatusOut(
        child_id=child_id,
        audio_consent_active=bool(consent is not None and consent.audio),
        allowed_activities=sorted(AUDIO_CAPTURE_ACTIVITIES),
        default_content_type=DEFAULT_AUDIO_CONTENT_TYPE,
        max_bytes=MAX_AUDIO_BYTES,
        max_duration_ms=MAX_DURATION_MS,
    )


@router.post("/media/upload-url", response_model=MediaUploadUrlOut, status_code=201)
def create_media_upload_url(
    payload: MediaUploadUrlIn,
    request: Request,
    principal: Principal = Depends(current_principal),
    db: Session = Depends(get_db),
) -> MediaUploadUrlOut:
    if db.get(Child, payload.child_id) is None:
        raise HTTPException(status_code=404, detail="Child not found")
    authorize_child(db, principal, payload.child_id, Access.PLAY, request)

    # The activity_run must actually belong to a session for THIS child - otherwise a
    # client could attach media to another child's activity run just by guessing its id.
    run = db.scalar(
        select(ActivityRun)
        .join(ChildSession, ActivityRun.session_id == ChildSession.id)
        .where(
            ActivityRun.id == payload.activity_run_id,
            ChildSession.child_id == payload.child_id,
        )
    )
    if run is None:
        raise HTTPException(status_code=404, detail="Activity run not found for this child")

    # B05: Audio capture is strictly limited to catalog activities that require audio consent.
    if payload.kind == "audio" and run.activity not in AUDIO_CAPTURE_ACTIVITIES:
        raise HTTPException(
            status_code=422,
            detail="This activity does not accept audio recordings.",
        )

    content_type = (
        _normalize_audio_content_type(payload.content_type)
        if payload.kind == "audio"
        else payload.content_type
    )

    # Rule #6: consent is checked server-side against the child's active grant, never
    # trusted from the client.
    consent = _active_consent(db, payload.child_id)
    if not _has_kind_consent(consent, payload.kind) or consent is None:
        raise HTTPException(
            status_code=403, detail=f"No active {payload.kind} consent for this child"
        )

    now = datetime.now(UTC)
    expires_at = now + PENDING_UPLOAD_TTL

    # B05: Idempotent retry by (activity_run_id, clip_key) never creates a second attachment.
    if payload.clip_key is not None:
        existing = db.scalar(
            select(MediaObject)
            .where(
                MediaObject.activity_run_id == payload.activity_run_id,
                MediaObject.clip_key == payload.clip_key,
            )
            .with_for_update()
        )
        if existing is not None:
            if existing.child_id != payload.child_id or existing.kind != payload.kind:
                raise HTTPException(
                    status_code=409,
                    detail="This clip key is already used for a different upload.",
                )
            if existing.status == "attached":
                return MediaUploadUrlOut(
                    media_object_id=existing.id,
                    upload_url=presigned_upload_url(
                        existing.storage_key, content_type=existing.content_type
                    ),
                    storage_key=existing.storage_key,
                    status="attached",
                    already_attached=True,
                    content_type=existing.content_type,
                    expires_at=existing.expires_at,
                )
            existing.status = "pending"
            existing.consent_id = consent.id
            existing.content_type = content_type
            existing.expires_at = expires_at
            upload_url = presigned_upload_url(existing.storage_key, content_type=content_type)
            db.commit()
            return MediaUploadUrlOut(
                media_object_id=existing.id,
                upload_url=upload_url,
                storage_key=existing.storage_key,
                status="pending",
                already_attached=False,
                content_type=content_type,
                expires_at=expires_at,
            )

    media_id = uuid.uuid4()
    storage_key = f"{payload.kind}/{media_id}"
    # Signed locally (no network call) - computed before the insert so a signing failure
    # never leaves behind a media_objects row with no usable URL.
    upload_url = presigned_upload_url(storage_key, content_type=content_type)

    db.add(
        MediaObject(
            id=media_id,
            child_id=payload.child_id,
            activity_run_id=payload.activity_run_id,
            kind=payload.kind,
            storage_key=storage_key,
            consent_id=consent.id,
            clip_key=payload.clip_key,
            status="pending",
            content_type=content_type,
            expires_at=expires_at,
        )
    )
    db.commit()

    return MediaUploadUrlOut(
        media_object_id=media_id,
        upload_url=upload_url,
        storage_key=storage_key,
        status="pending",
        already_attached=False,
        content_type=content_type,
        expires_at=expires_at,
    )


@router.put("/media/{media_object_id}/content", response_model=MediaUploadContentOut)
async def upload_media_content(
    media_object_id: UUID,
    request: Request,
    principal: Principal = Depends(current_principal),
    db: Session = Depends(get_db),
) -> MediaUploadContentOut:
    """B05: Consent-checked direct proxy upload into MinIO/S3 (raw bytes never touch Postgres)."""
    row = db.get(MediaObject, media_object_id)
    if row is None:
        raise HTTPException(status_code=404, detail="Media upload not found")
    child_id = row.child_id
    authorize_child(db, principal, child_id, Access.PLAY, request)

    media = db.scalar(
        select(MediaObject).where(MediaObject.id == media_object_id).with_for_update()
    )
    if media is None:
        raise HTTPException(status_code=404, detail="Media upload not found")

    # Rule #6 double check: verify live consent before accepting any bytes.
    consent = _active_consent(db, media.child_id)
    if not _has_kind_consent(consent, media.kind):
        media.status = "abandoned"
        delete_object_quietly(media.storage_key)
        db.commit()
        raise HTTPException(
            status_code=403, detail=f"No active {media.kind} consent for this child"
        )

    if media.status == "attached":
        return MediaUploadContentOut(
            media_object_id=media.id,
            storage_key=media.storage_key,
            byte_size=media.byte_size or 0,
            content_type=media.content_type or DEFAULT_AUDIO_CONTENT_TYPE,
            status="attached",
        )

    raw_ct = request.headers.get("content-type") or media.content_type
    content_type = (
        _normalize_audio_content_type(raw_ct)
        if media.kind == "audio"
        else (raw_ct or "application/octet-stream")
    )

    body = await request.body()
    if not body:
        raise HTTPException(status_code=422, detail="Audio clip cannot be empty.")
    if len(body) > MAX_AUDIO_BYTES:
        raise HTTPException(
            status_code=413,
            detail=f"Audio clip exceeds the {MAX_AUDIO_BYTES // (1024 * 1024)} MB limit.",
        )

    put_object_bytes(media.storage_key, body, content_type)
    media.content_type = content_type
    media.byte_size = len(body)
    media.status = "pending"
    db.commit()

    return MediaUploadContentOut(
        media_object_id=media.id,
        storage_key=media.storage_key,
        byte_size=len(body),
        content_type=content_type,
        status="pending",
    )


@router.post("/media/{media_object_id}/attach", response_model=MediaAttachmentOut)
def attach_media_object(
    media_object_id: UUID,
    request: Request,
    body: MediaAttachIn | None = None,
    principal: Principal = Depends(current_principal),
    db: Session = Depends(get_db),
) -> MediaAttachmentOut:
    """B05: Re-verify live consent and object existence before linking a clip to its run."""
    row = db.get(MediaObject, media_object_id)
    if row is None:
        raise HTTPException(status_code=404, detail="Media upload not found")
    child_id = row.child_id
    authorize_child(db, principal, child_id, Access.PLAY, request)
    lock_child(db, child_id)

    media = db.scalar(
        select(MediaObject).where(MediaObject.id == media_object_id).with_for_update()
    )
    if media is None:
        raise HTTPException(status_code=404, detail="Media upload not found")

    # Rule #6 double check: if consent was disabled or revoked mid-upload, reject & purge blob.
    consent = _active_consent(db, media.child_id)
    if not _has_kind_consent(consent, media.kind):
        if media.status != "attached":
            media.status = "abandoned"
            delete_object_quietly(media.storage_key)
            db.commit()
        raise HTTPException(
            status_code=403, detail=f"No active {media.kind} consent for this child"
        )

    # Idempotent retry on an already-attached clip returns the same attachment without duplicating.
    if media.status == "attached":
        return _attachment_out(media)

    if media.status == "abandoned":
        raise HTTPException(status_code=409, detail="This upload expired. Please record again.")

    stored_size = head_object_size(media.storage_key)
    if stored_size is None or stored_size <= 0:
        raise HTTPException(
            status_code=409,
            detail="Uploaded audio file was not found in storage yet.",
        )
    if stored_size > MAX_AUDIO_BYTES:
        media.status = "abandoned"
        delete_object_quietly(media.storage_key)
        db.commit()
        raise HTTPException(
            status_code=413,
            detail=f"Audio clip exceeds the {MAX_AUDIO_BYTES // (1024 * 1024)} MB limit.",
        )

    media.status = "attached"
    media.byte_size = stored_size
    if body is not None and body.duration_ms is not None:
        media.duration_ms = body.duration_ms
    media.attached_at = datetime.now(UTC)
    run = db.get(ActivityRun, media.activity_run_id)
    if (
        media.kind == "audio"
        and run
        and run.activity == ACTIVITY
        and run.activity_version == VERSION
    ):
        if (
            body is None
            or body.prompt_locale is None
            or media.content_type != DEFAULT_AUDIO_CONTENT_TYPE
        ):
            raise HTTPException(
                status_code=422, detail="A prompt locale and WAV recording are required"
            )
        try:
            media.duration_ms = wav_duration_ms(read_object_bytes(media.storage_key))
        except ValueError as error:
            raise HTTPException(status_code=422, detail=str(error)) from error
        register_attempt(db, media, run, body.prompt_locale)
    db.commit()
    db.refresh(media)
    return _attachment_out(media)


def cleanup_unlinked_media(db: Session, *, now: datetime | None = None) -> int:
    """Abandon expired unlinked uploads and remove their unattached blobs from object storage."""
    cutoff = now or datetime.now(UTC)
    stale = list(
        db.scalars(
            select(MediaObject)
            .where(
                MediaObject.status == "pending",
                MediaObject.expires_at.is_not(None),
                MediaObject.expires_at < cutoff,
            )
            .with_for_update()
        ).all()
    )
    for media in stale:
        delete_object_quietly(media.storage_key)
        media.status = "abandoned"
    if stale:
        db.commit()
    return len(stale)


@router.post(
    "/admin/media/cleanup-unlinked",
    response_model=MediaCleanupOut,
    dependencies=[Depends(require_roles("admin"))],
)
def admin_cleanup_unlinked_media(db: Session = Depends(get_db)) -> MediaCleanupOut:
    """Admin-only maintenance trigger to purge expired unlinked uploads from MinIO/S3."""
    return MediaCleanupOut(abandoned_count=cleanup_unlinked_media(db))
