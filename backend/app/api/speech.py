from datetime import UTC, datetime
from typing import Literal
from uuid import UUID

from fastapi import APIRouter, Depends, HTTPException, Request, Response
from pydantic import BaseModel
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.auth.access import Access, Principal, authorize_child, lock_child
from app.auth.deps import current_principal
from app.consent import active_consent
from app.db import get_db
from app.models import ActivityRun, MediaObject
from app.models.speech import SpeechAttempt
from app.speech.service import PROMPTS
from app.storage import read_object_bytes

router = APIRouter(tags=["speech"])
Rating = Literal["whole_line", "part_of_line", "unable_to_rate"]


class TranscriptOut(BaseModel):
    status: Literal["pending", "ready", "unavailable"]
    text: str | None


class RatingIn(BaseModel):
    rating: Rating


class SpeechReviewOut(BaseModel):
    media_id: UUID
    prompt: str
    prompt_locale: str
    recorded_at: datetime
    day_index: int | None
    rating: str | None
    reviewer_id: UUID | None
    reviewed_at: datetime | None


def _check_audio(db: Session, child_id: UUID) -> None:
    consent = active_consent(db, child_id)
    if consent is None or not consent.audio:
        raise HTTPException(status_code=403, detail="Audio consent is off")


def _attempt(db: Session, media_id: UUID, child_id: UUID) -> tuple[SpeechAttempt, MediaObject]:
    row = db.execute(
        select(SpeechAttempt, MediaObject)
        .join(MediaObject, MediaObject.id == SpeechAttempt.media_id)
        .where(
            MediaObject.child_id == child_id,
            MediaObject.id == media_id,
            SpeechAttempt.status != "cancelled",
        )
    ).one_or_none()
    if row is None:
        raise HTTPException(status_code=404, detail="Speech attempt not found")
    return row[0], row[1]


@router.get("/children/{child_id}/speech/{media_id}/transcript", response_model=TranscriptOut)
def get_transcript(
    child_id: UUID,
    media_id: UUID,
    request: Request,
    response: Response,
    principal: Principal = Depends(current_principal),
    db: Session = Depends(get_db),
) -> TranscriptOut:
    authorize_child(db, principal, child_id, Access.MANAGE, request, roles=("guardian",))
    _check_audio(db, child_id)
    attempt, _ = _attempt(db, media_id, child_id)
    response.headers["Cache-Control"] = "no-store"
    if attempt.status == "ready":
        return TranscriptOut(status="ready", text=attempt.transcript)
    if attempt.status == "pending":
        return TranscriptOut(status="pending", text=None)
    return TranscriptOut(status="unavailable", text=None)


@router.get("/children/{child_id}/speech/reviews", response_model=list[SpeechReviewOut])
def list_reviews(
    child_id: UUID,
    request: Request,
    response: Response,
    principal: Principal = Depends(current_principal),
    db: Session = Depends(get_db),
) -> list[SpeechReviewOut]:
    authorize_child(db, principal, child_id, Access.CLINICAL, request, roles=("therapist",))
    response.headers["Cache-Control"] = "no-store"
    consent = active_consent(db, child_id)
    if consent is None or not consent.audio:
        return []
    return [
        SpeechReviewOut(
            media_id=media.id,
            prompt=PROMPTS[attempt.prompt_locale],
            prompt_locale=attempt.prompt_locale,
            recorded_at=media.created_at,
            day_index=day_index,
            rating=attempt.rating,
            reviewer_id=attempt.reviewer_id,
            reviewed_at=attempt.reviewed_at,
        )
        for attempt, media, day_index in db.execute(
            select(SpeechAttempt, MediaObject, ActivityRun.day_index)
            .join(MediaObject, MediaObject.id == SpeechAttempt.media_id)
            .join(ActivityRun, ActivityRun.id == MediaObject.activity_run_id)
            .where(MediaObject.child_id == child_id, SpeechAttempt.status != "cancelled")
            .order_by(MediaObject.created_at.desc(), MediaObject.id)
            .limit(50)
        )
    ]


@router.get("/children/{child_id}/speech/{media_id}/audio")
def get_review_audio(
    child_id: UUID,
    media_id: UUID,
    request: Request,
    principal: Principal = Depends(current_principal),
    db: Session = Depends(get_db),
) -> Response:
    authorize_child(db, principal, child_id, Access.CLINICAL, request, roles=("therapist",))
    _check_audio(db, child_id)
    _, media = _attempt(db, media_id, child_id)
    return Response(
        read_object_bytes(media.storage_key),
        media_type="audio/wav",
        headers={"Cache-Control": "no-store"},
    )


@router.put("/children/{child_id}/speech/{media_id}/rating", status_code=204)
def rate_recording(
    child_id: UUID,
    media_id: UUID,
    body: RatingIn,
    request: Request,
    principal: Principal = Depends(current_principal),
    db: Session = Depends(get_db),
) -> None:
    authorize_child(db, principal, child_id, Access.CLINICAL, request, roles=("therapist",))
    lock_child(db, child_id)
    _check_audio(db, child_id)
    _attempt(db, media_id, child_id)
    attempt = db.get(SpeechAttempt, media_id, with_for_update=True, populate_existing=True)
    if attempt is None:
        raise HTTPException(status_code=404, detail="Speech attempt not found")
    if attempt.rating is not None:
        if attempt.rating == body.rating and attempt.reviewer_id == principal.user_id:
            return
        raise HTTPException(status_code=409, detail="Speech attempt is already rated")
    attempt.rating = body.rating
    attempt.reviewer_id = principal.user_id
    attempt.reviewed_at = datetime.now(UTC)
    db.commit()
