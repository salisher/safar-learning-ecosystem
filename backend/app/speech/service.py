from datetime import UTC, datetime
from io import BytesIO
from uuid import UUID, uuid5
from wave import Error as WaveError
from wave import open as open_wave

from sqlalchemy import select, update
from sqlalchemy.dialects.postgresql import insert
from sqlalchemy.orm import Session

from app.models import ActivityRun, MediaObject, SignalEvent
from app.models.speech import SpeechAttempt

ACTIVITY = "speak_this_line"
VERSION = "2.0.0"
PROMPTS = {
    "en": "The sun is bright today.",
    "ur": "آج سورج چمک رہا ہے۔",
    "ur-Latn": "Aaj sooraj chamak raha hai.",
}


def wav_duration_ms(data: bytes) -> int:
    try:
        with open_wave(BytesIO(data)) as wav:
            frames = wav.getnframes()
            if (
                wav.getframerate() != 16_000
                or wav.getnchannels() != 1
                or wav.getsampwidth() != 2
                or not 16 <= frames <= 120 * 16_000
                or len(wav.readframes(frames)) != frames * 2
            ):
                raise ValueError("Expected a complete 16 kHz mono PCM WAV")
    except (EOFError, WaveError) as error:
        raise ValueError("Expected a complete 16 kHz mono PCM WAV") from error
    return round(frames / 16)


def register_attempt(db: Session, media: MediaObject, run: ActivityRun, locale: str) -> None:
    now = datetime.now(UTC)
    db.add(
        SpeechAttempt(media_id=media.id, prompt_locale=locale, status="pending", available_at=now)
    )
    # The media ticket supplies the stable ID. An attach replay adds neither another
    # attempt nor another capture event.
    db.execute(
        insert(SignalEvent)
        .values(
            event_id=uuid5(media.id, "speak_this_line:audio_captured"),
            child_id=media.child_id,
            session_id=run.session_id,
            activity_run_id=run.id,
            activity=ACTIVITY,
            activity_version=VERSION,
            event_type="audio_captured",
            ts_client=now,
            payload={"media_object_id": str(media.id), "duration_ms": media.duration_ms},
            source="game",
        )
        .on_conflict_do_nothing(index_elements=[SignalEvent.event_id])
    )


def withdraw_audio(db: Session, child_id: UUID) -> None:
    db.execute(
        update(SpeechAttempt)
        .where(
            SpeechAttempt.media_id.in_(
                select(MediaObject.id).where(MediaObject.child_id == child_id)
            )
        )
        .values(status="cancelled", transcript=None)
    )
