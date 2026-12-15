"""Run the optional local transcription worker with python -m app.speech.worker."""

import argparse
import logging
import time
from collections.abc import Callable
from datetime import UTC, datetime, timedelta
from io import BytesIO
from uuid import UUID
from wave import open as open_wave

from sqlalchemy import select

from app.auth.access import lock_child
from app.consent import active_consent
from app.db import SessionLocal
from app.models import MediaObject
from app.models.speech import SpeechAttempt
from app.storage import read_object_bytes

logger = logging.getLogger(__name__)
MAX_ATTEMPTS = 3
LEASE = timedelta(minutes=5)
RETRY_DELAY = timedelta(seconds=15)


def _claim() -> tuple[UUID, UUID, str, str, int] | None:
    with SessionLocal.begin() as db:
        now = datetime.now(UTC)
        row = db.execute(
            select(SpeechAttempt, MediaObject)
            .join(MediaObject, MediaObject.id == SpeechAttempt.media_id)
            .where(SpeechAttempt.status == "pending", SpeechAttempt.available_at <= now)
            .order_by(SpeechAttempt.available_at, SpeechAttempt.media_id)
            .limit(1)
            .with_for_update(of=SpeechAttempt, skip_locked=True)
        ).first()
        if row is None:
            return None
        attempt, media = row
        consent = active_consent(db, media.child_id)
        if consent is None or not consent.audio or media.status != "attached":
            attempt.status = "cancelled"
            return None
        if attempt.attempts >= MAX_ATTEMPTS:
            attempt.status = "unavailable"
            return None
        attempt.attempts += 1
        attempt.available_at = now + LEASE
        language = "en" if attempt.prompt_locale == "en" else "ur"
        return media.id, media.child_id, media.storage_key, language, attempt.attempts


def run_one(transcribe: Callable[[bytes, str], str], model: str) -> bool:
    claim = _claim()
    if claim is None:
        return False
    media_id, child_id, storage_key, language, number = claim
    transcript = None
    failed = False
    try:
        transcript = transcribe(read_object_bytes(storage_key), language).strip()
    except Exception as error:  # noqa: BLE001 - isolate a failed clip from the worker
        # The exception text can contain storage paths or model inputs.
        logger.warning("Transcription attempt failed (%s)", type(error).__name__)
        failed = True

    with SessionLocal.begin() as db:
        lock_child(db, child_id)
        attempt = db.get(SpeechAttempt, media_id, with_for_update=True)
        if attempt is None or attempt.status != "pending" or attempt.attempts != number:
            return True
        consent = active_consent(db, child_id)
        if consent is None or not consent.audio:
            attempt.status = "cancelled"
        elif failed and number < MAX_ATTEMPTS:
            attempt.available_at = datetime.now(UTC) + RETRY_DELAY
        else:
            attempt.status = "ready" if transcript else "unavailable"
            attempt.transcript = transcript[:4000] if transcript else None
            attempt.model = model
    return True


def main() -> None:
    import numpy as np
    from faster_whisper import WhisperModel

    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--model", default="base")
    parser.add_argument("--once", action="store_true")
    args = parser.parse_args()
    logging.basicConfig(level=logging.INFO)
    whisper = WhisperModel(args.model, device="cpu", compute_type="int8", local_files_only=True)

    def transcribe(data: bytes, language: str) -> str:
        with open_wave(BytesIO(data)) as wav:
            samples = np.frombuffer(wav.readframes(wav.getnframes()), dtype="<i2")
        audio = samples.astype(np.float32) / 32768.0
        segments, _ = whisper.transcribe(
            audio,
            language=language,
            beam_size=1,
            condition_on_previous_text=False,
            vad_filter=True,
        )
        return " ".join(segment.text.strip() for segment in segments)

    logger.info("Local speech worker ready")
    while True:
        worked = run_one(transcribe, f"faster-whisper:{args.model}"[:100])
        if args.once:
            return
        if not worked:
            time.sleep(2)


if __name__ == "__main__":
    main()
