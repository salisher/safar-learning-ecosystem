import os
import subprocess
import sys
from io import BytesIO
from pathlib import Path
from uuid import UUID
from wave import open as open_wave

import pytest
from fastapi.testclient import TestClient
from sqlalchemy import func, select

from app.db import SessionLocal
from app.main import app
from app.models import SignalEvent, SkillScore, SpeechAttempt
from app.speech.worker import run_one
from app.storage import delete_object_quietly
from tests.fixtures.auth import world

pytestmark = pytest.mark.auth


def _wav() -> bytes:
    if filename := os.getenv("SAFAR_SPEECH_TEST_WAV"):
        return Path(filename).read_bytes()
    output = BytesIO()
    with open_wave(output, "wb") as wav:
        wav.setparams((1, 2, 16_000, 0, "NONE", "not compressed"))
        wav.writeframes(bytes(32_000))
    return output.getvalue()


def test_speak_this_line_upload_transcript_manual_rating_and_consent() -> None:
    with TestClient(app) as client, world(client) as w:
        child = w.children["child_a"]
        parent, therapist = w.h("parent_a"), w.h("therapist")
        path = f"/children/{child}"
        consent = {"version": "v1", "audio": True, "video": False, "teacher_share": True}
        run_session = client.post("/sessions", headers=parent, json={"child_id": str(child)})
        run = client.post(
            "/activity-runs",
            headers=parent,
            json={
                "session_id": run_session.json()["id"],
                "activity": "speak_this_line",
                "activity_version": "2.0.0",
                "day_index": 4,
            },
        )
        assert run.status_code == 201, run.text
        run_id = run.json()["id"]
        ticket_body = {
            "child_id": str(child),
            "activity_run_id": run_id,
            "kind": "audio",
            "content_type": "audio/wav",
            "clip_key": "speak-this-line",
        }
        assert client.post("/media/upload-url", headers=parent, json=ticket_body).status_code == 403
        assert client.post(f"{path}/consent", headers=parent, json=consent).status_code == 200
        assert (
            client.post(
                f"{path}/care-team",
                headers=parent,
                json={
                    "phone": w.phones["therapist"],
                    "role": "therapist",
                },
            ).status_code
            == 201
        )
        ticket = client.post("/media/upload-url", headers=parent, json=ticket_body)
        assert ticket.status_code == 201, ticket.text
        media = ticket.json()["media_object_id"]
        storage_key = ticket.json()["storage_key"]
        wav = _wav()
        try:
            upload = client.put(
                f"/media/{media}/content",
                headers={**parent, "Content-Type": "audio/wav"},
                content=wav,
            )
            assert upload.status_code == 200, upload.text
            for _ in range(2):
                attach = client.post(
                    f"/media/{media}/attach",
                    headers=parent,
                    json={"prompt_locale": "en"},
                )
                assert attach.status_code == 200, attach.text

            with SessionLocal() as db:
                events = list(
                    db.scalars(
                        select(SignalEvent).where(
                            SignalEvent.child_id == child,
                            SignalEvent.event_type == "audio_captured",
                        )
                    )
                )
                assert len(events) == 1
                assert events[0].payload["media_object_id"] == media
                assert "storage_key" not in events[0].payload

            speech = f"{path}/speech/{media}"
            before = client.get(f"{speech}/transcript", headers=parent)
            assert before.json() == {"status": "pending", "text": None}
            assert client.get(f"{speech}/transcript", headers=w.h("parent_b")).status_code == 403
            assert client.get(f"{speech}/audio", headers=parent).status_code == 403
            assert client.get(f"{speech}/audio", headers=therapist).content == wav
            reviews = client.get(f"{path}/speech/reviews", headers=therapist).json()
            assert reviews[0]["prompt"] == "The sun is bright today."
            assert reviews[0]["day_index"] == 4
            assert "transcript" not in reviews[0]
            for _ in range(2):
                rating = client.put(
                    f"{speech}/rating",
                    headers=therapist,
                    json={"rating": "whole_line"},
                )
                assert rating.status_code == 204, rating.text
            assert (
                client.get(f"{path}/speech/reviews", headers=therapist).json()[0]["rating"]
                == "whole_line"
            )

            if os.getenv("SAFAR_SPEECH_TEST_WAV"):
                subprocess.run(
                    [sys.executable, "-m", "app.speech.worker", "--once"], check=True, timeout=120
                )
            else:

                def transcribe(data: bytes, language: str) -> str:
                    assert data == wav
                    assert language == "en"
                    return "The sun is bright today."

                assert run_one(transcribe, "test-whisper")
            result = client.get(f"{speech}/transcript", headers=parent).json()
            assert result["status"] == "ready", result
            assert {"sun", "today"} <= set(result["text"].lower().replace(".", "").split()), result
            with SessionLocal() as db:
                assert (
                    db.scalar(
                        select(func.count())
                        .select_from(SkillScore)
                        .where(SkillScore.child_id == child)
                    )
                    == 0
                )
            assert (
                client.post(
                    f"{path}/consent",
                    headers=parent,
                    json={
                        **consent,
                        "audio": False,
                    },
                ).status_code
                == 200
            )
            assert client.get(f"{speech}/transcript", headers=parent).status_code == 403
            assert client.get(f"{speech}/audio", headers=therapist).status_code == 403
            assert client.get(f"{path}/speech/reviews", headers=therapist).json() == []
            with SessionLocal() as db:
                attempt = db.get(SpeechAttempt, UUID(media))
                assert attempt and attempt.transcript is None and attempt.status == "cancelled"
        finally:
            delete_object_quietly(storage_key)
