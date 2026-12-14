import uuid
from datetime import UTC, date, datetime, timedelta

import pytest
from botocore.exceptions import EndpointConnectionError
from fastapi.testclient import TestClient

from app.api import media as media_api
from app.api.media import cleanup_unlinked_media
from app.db import SessionLocal
from app.main import app
from app.models import ActivityRun, Child, ChildSession, Consent, Guardian, MediaObject
from app.storage import delete_object_quietly, head_object_size
from tests.fixtures.auth import world

client = TestClient(app)


def _make_child(db) -> Child:
    guardian = Guardian(
        name="Test Guardian", relationship="mother", phone=f"+92300{uuid.uuid4().int % 10**7:07d}"
    )
    db.add(guardian)
    db.flush()
    child = Child(
        guardian_id=guardian.id,
        name="Test Child",
        date_of_birth=date(2020, 1, 1),
        area="karachi",
        schooling="home_school",
        home_languages=["urdu"],
    )
    db.add(child)
    db.flush()
    return child


def _make_activity_run(db, child_id: uuid.UUID) -> ActivityRun:
    session = ChildSession(child_id=child_id)
    db.add(session)
    db.flush()
    run = ActivityRun(session_id=session.id, activity="speak_this_line", activity_version="1.0.0")
    db.add(run)
    db.flush()
    return run


def _make_consent(db, child: Child, audio: bool, video: bool) -> Consent:
    consent = Consent(
        child_id=child.id,
        guardian_id=child.guardian_id,
        version="v1",
        audio=audio,
        video=video,
    )
    db.add(consent)
    db.flush()
    return consent


def _cleanup(child_id: uuid.UUID) -> None:
    db = SessionLocal()
    try:
        db.query(MediaObject).filter_by(child_id=child_id).delete()
        db.query(Consent).filter_by(child_id=child_id).delete()
        # Deleting the session cascades to its activity_runs (FK ondelete=CASCADE, #11).
        db.query(ChildSession).filter_by(child_id=child_id).delete()
        db.commit()
        child = db.get(Child, child_id)
        if child is not None:
            guardian_id = child.guardian_id
            db.delete(child)
            db.commit()
            guardian = db.get(Guardian, guardian_id)
            if guardian is not None:
                db.delete(guardian)
                db.commit()
    finally:
        db.close()


def test_upload_url_requires_existing_child() -> None:
    response = client.post(
        "/media/upload-url",
        json={
            "child_id": str(uuid.uuid4()),
            "activity_run_id": str(uuid.uuid4()),
            "kind": "audio",
        },
    )
    assert response.status_code == 404


def test_upload_url_requires_activity_run_belonging_to_this_child() -> None:
    db = SessionLocal()
    child = _make_child(db)
    other_child = _make_child(db)
    db.commit()
    child_id, other_child_id = child.id, other_child.id
    run = _make_activity_run(db, other_child_id)
    db.commit()
    run_id = run.id
    db.close()

    try:
        # run_id genuinely exists, but under a different child - must not be usable to
        # attach media to child_id's record.
        response = client.post(
            "/media/upload-url",
            json={"child_id": str(child_id), "activity_run_id": str(run_id), "kind": "audio"},
        )
        assert response.status_code == 404
    finally:
        _cleanup(child_id)
        _cleanup(other_child_id)


def test_upload_url_requires_consent() -> None:
    db = SessionLocal()
    child = _make_child(db)
    db.commit()
    child_id = child.id
    run = _make_activity_run(db, child_id)
    db.commit()
    run_id = run.id
    db.close()

    try:
        response = client.post(
            "/media/upload-url",
            json={"child_id": str(child_id), "activity_run_id": str(run_id), "kind": "audio"},
        )
        assert response.status_code == 403
    finally:
        _cleanup(child_id)


def test_upload_url_checks_the_kind_specific_consent_flag() -> None:
    db = SessionLocal()
    child = _make_child(db)
    db.commit()
    run = _make_activity_run(db, child.id)
    _make_consent(db, child, audio=True, video=False)
    db.commit()
    child_id, run_id = child.id, run.id
    db.close()

    try:
        video_response = client.post(
            "/media/upload-url",
            json={"child_id": str(child_id), "activity_run_id": str(run_id), "kind": "video"},
        )
        assert video_response.status_code == 403

        audio_response = client.post(
            "/media/upload-url",
            json={"child_id": str(child_id), "activity_run_id": str(run_id), "kind": "audio"},
        )
        assert audio_response.status_code == 201
    finally:
        _cleanup(child_id)


def test_upload_url_succeeds_and_persists_a_media_object() -> None:
    db = SessionLocal()
    child = _make_child(db)
    db.commit()
    run = _make_activity_run(db, child.id)
    consent = _make_consent(db, child, audio=True, video=True)
    db.commit()
    child_id, run_id, consent_id = child.id, run.id, consent.id
    db.close()

    try:
        response = client.post(
            "/media/upload-url",
            json={"child_id": str(child_id), "activity_run_id": str(run_id), "kind": "video"},
        )
        assert response.status_code == 201
        body = response.json()
        assert body["storage_key"].startswith("video/")
        assert body["media_object_id"] == body["storage_key"].split("/", 1)[1]
        assert "upload_url" in body and body["upload_url"].startswith("http")

        db = SessionLocal()
        try:
            media = db.get(MediaObject, uuid.UUID(body["media_object_id"]))
            assert media is not None
            assert media.child_id == child_id
            assert media.activity_run_id == run_id
            assert media.consent_id == consent_id
            assert media.kind == "video"
        finally:
            db.close()
    finally:
        _cleanup(child_id)


def test_upload_url_ignores_a_revoked_consent() -> None:
    db = SessionLocal()
    child = _make_child(db)
    db.commit()
    run = _make_activity_run(db, child.id)
    consent = _make_consent(db, child, audio=True, video=True)
    db.commit()
    consent.revoked_at = datetime.now(UTC)
    db.commit()
    child_id, run_id = child.id, run.id
    db.close()

    try:
        response = client.post(
            "/media/upload-url",
            json={"child_id": str(child_id), "activity_run_id": str(run_id), "kind": "audio"},
        )
        assert response.status_code == 403
    finally:
        _cleanup(child_id)


def _minimal_wav_bytes() -> bytes:
    # Valid 44-byte RIFF/WAVE header + 160 bytes of 16 kHz mono silence (5 ms).
    pcm = b"\x00\x00" * 80
    data_size = len(pcm)
    return (
        b"RIFF"
        + (36 + data_size).to_bytes(4, "little")
        + b"WAVEfmt "
        + (16).to_bytes(4, "little")
        + (1).to_bytes(2, "little")
        + (1).to_bytes(2, "little")
        + (16000).to_bytes(4, "little")
        + (32000).to_bytes(4, "little")
        + (2).to_bytes(2, "little")
        + (16).to_bytes(2, "little")
        + b"data"
        + data_size.to_bytes(4, "little")
        + pcm
    )


def test_b05_rejects_non_audio_activity_and_invalid_content_type() -> None:
    db = SessionLocal()
    child = _make_child(db)
    db.commit()
    session = ChildSession(child_id=child.id)
    db.add(session)
    db.flush()
    stars_run = ActivityRun(
        session_id=session.id, activity="stars_not_clouds", activity_version="2.0.0"
    )
    speak_run = ActivityRun(
        session_id=session.id, activity="speak_this_line", activity_version="1.0.0"
    )
    db.add_all([stars_run, speak_run])
    _make_consent(db, child, audio=True, video=False)
    db.commit()
    child_id, stars_id, speak_id = child.id, stars_run.id, speak_run.id
    db.close()

    try:
        bad_activity = client.post(
            "/media/upload-url",
            json={
                "child_id": str(child_id),
                "activity_run_id": str(stars_id),
                "kind": "audio",
                "clip_key": "trial-0",
            },
        )
        assert bad_activity.status_code == 422

        bad_mime = client.post(
            "/media/upload-url",
            json={
                "child_id": str(child_id),
                "activity_run_id": str(speak_id),
                "kind": "audio",
                "clip_key": "trial-0",
                "content_type": "application/pdf",
            },
        )
        assert bad_mime.status_code == 422
    finally:
        _cleanup(child_id)


def test_b05_audio_upload_attach_retry_idempotency_and_cleanup() -> None:
    db = SessionLocal()
    child = _make_child(db)
    db.commit()
    run = _make_activity_run(db, child.id)
    _make_consent(db, child, audio=True, video=False)
    db.commit()
    child_id, run_id = child.id, run.id
    db.close()

    storage_keys: list[str] = []
    try:
        status_res = client.get(f"/children/{child_id}/audio-consent")
        assert status_res.status_code == 200
        status_body = status_res.json()
        assert status_body["audio_consent_active"] is True
        assert status_body["default_content_type"] == "audio/wav"
        assert "speak_this_line" in status_body["allowed_activities"]

        # Request upload URL twice with the same clip_key -> returns exact same media_object_id.
        first = client.post(
            "/media/upload-url",
            json={
                "child_id": str(child_id),
                "activity_run_id": str(run_id),
                "kind": "audio",
                "clip_key": "prompt-1",
                "content_type": "audio/wav",
            },
        )
        assert first.status_code == 201
        media_id = first.json()["media_object_id"]
        storage_key = first.json()["storage_key"]
        storage_keys.append(storage_key)

        retry_url = client.post(
            "/media/upload-url",
            json={
                "child_id": str(child_id),
                "activity_run_id": str(run_id),
                "kind": "audio",
                "clip_key": "prompt-1",
                "content_type": "audio/wav",
            },
        )
        assert retry_url.status_code == 201
        assert retry_url.json()["media_object_id"] == media_id
        assert retry_url.json()["storage_key"] == storage_key
        assert retry_url.json()["already_attached"] is False

        # Attaching before bytes are uploaded fails with 409.
        assert (
            client.post(f"/media/{media_id}/attach", json={"duration_ms": 1500}).status_code == 409
        )

        # Upload real WAV bytes via proxy endpoint -> stored in MinIO/S3.
        wav = _minimal_wav_bytes()
        put_res = client.put(
            f"/media/{media_id}/content",
            content=wav,
            headers={"Content-Type": "audio/wav"},
        )
        assert put_res.status_code == 200
        assert put_res.json()["byte_size"] == len(wav)
        assert head_object_size(storage_key) == len(wav)

        # Attach succeeds and retrying attach or upload-url does not create a second row.
        attached = client.post(f"/media/{media_id}/attach", json={"duration_ms": 1500})
        assert attached.status_code == 200
        assert attached.json()["status"] == "attached"
        assert attached.json()["byte_size"] == len(wav)
        assert attached.json()["duration_ms"] == 1500
        assert attached.json()["attached_at"] is not None

        attach_again = client.post(f"/media/{media_id}/attach", json={"duration_ms": 1500})
        assert attach_again.status_code == 200
        assert attach_again.json()["media_object_id"] == media_id

        url_after_attach = client.post(
            "/media/upload-url",
            json={
                "child_id": str(child_id),
                "activity_run_id": str(run_id),
                "kind": "audio",
                "clip_key": "prompt-1",
            },
        )
        assert url_after_attach.status_code == 201
        assert url_after_attach.json()["already_attached"] is True
        assert url_after_attach.json()["media_object_id"] == media_id

        with SessionLocal() as check_db:
            rows = check_db.query(MediaObject).filter_by(activity_run_id=run_id).all()
            assert len(rows) == 1

        # Expired unlinked upload is abandoned and purged from MinIO by cleanup_unlinked_media.
        unlinked = client.post(
            "/media/upload-url",
            json={
                "child_id": str(child_id),
                "activity_run_id": str(run_id),
                "kind": "audio",
                "clip_key": "prompt-stale",
            },
        ).json()
        stale_id = uuid.UUID(unlinked["media_object_id"])
        stale_key = unlinked["storage_key"]
        storage_keys.append(stale_key)
        assert (
            client.put(
                f"/media/{stale_id}/content",
                content=wav,
                headers={"Content-Type": "audio/wav"},
            ).status_code
            == 200
        )
        with SessionLocal() as stale_db:
            stale_row = stale_db.get(MediaObject, stale_id)
            assert stale_row is not None
            stale_row.expires_at = datetime.now(UTC) - timedelta(minutes=5)
            stale_db.commit()
            cleaned = cleanup_unlinked_media(stale_db)
            assert cleaned >= 1
            stale_db.refresh(stale_row)
            assert stale_row.status == "abandoned"
        assert head_object_size(stale_key) is None
        assert head_object_size(storage_key) == len(wav)
    finally:
        for key in storage_keys:
            delete_object_quietly(key)
        _cleanup(child_id)


def test_audio_upload_recovers_after_object_storage_is_unreachable(
    monkeypatch: pytest.MonkeyPatch,
) -> None:
    with SessionLocal() as db:
        child = _make_child(db)
        run = _make_activity_run(db, child.id)
        _make_consent(db, child, audio=True, video=False)
        child_id, run_id = child.id, run.id
        db.commit()

    ticket_body = {
        "child_id": str(child_id),
        "activity_run_id": str(run_id),
        "kind": "audio",
        "clip_key": "storage-retry",
    }
    storage_key = None
    try:
        ticket = client.post("/media/upload-url", json=ticket_body)
        assert ticket.status_code == 201
        media_id = uuid.UUID(ticket.json()["media_object_id"])
        storage_key = ticket.json()["storage_key"]
        content_url = f"/media/{media_id}/content"
        attach_url = f"/media/{media_id}/attach"
        wav = _minimal_wav_bytes()
        headers = {"Content-Type": "audio/wav"}

        def storage_unavailable(*_args: object) -> None:
            raise EndpointConnectionError(endpoint_url="http://unavailable.test")

        with monkeypatch.context() as patch:
            patch.setattr(media_api, "put_object_bytes", storage_unavailable)
            with TestClient(app, raise_server_exceptions=False) as resilient_client:
                failed = resilient_client.put(content_url, content=wav, headers=headers)
            assert failed.status_code == 500

        assert head_object_size(storage_key) is None
        with SessionLocal() as db:
            media = db.get(MediaObject, media_id)
            assert media is not None
            assert media.status == "pending"
            assert media.byte_size is None

        retry = client.post("/media/upload-url", json=ticket_body)
        assert retry.status_code == 201
        assert retry.json()["media_object_id"] == str(media_id)
        assert retry.json()["storage_key"] == storage_key
        assert client.put(content_url, content=wav, headers=headers).status_code == 200

        attached = client.post(attach_url, json={"duration_ms": 100})
        assert attached.status_code == 200
        assert attached.json()["status"] == "attached"
        replay = client.post(attach_url, json={"duration_ms": 200})
        assert replay.status_code == 200
        assert replay.json() == attached.json()
        assert head_object_size(storage_key) == len(wav)
    finally:
        if storage_key is not None:
            delete_object_quietly(storage_key)
        _cleanup(child_id)


def test_b05_mid_upload_consent_revocation_blocks_attach_and_purges_blob() -> None:
    db = SessionLocal()
    child = _make_child(db)
    db.commit()
    run = _make_activity_run(db, child.id)
    _make_consent(db, child, audio=True, video=False)
    db.commit()
    child_id, run_id = child.id, run.id
    db.close()

    storage_key: str | None = None
    try:
        res = client.post(
            "/media/upload-url",
            json={
                "child_id": str(child_id),
                "activity_run_id": str(run_id),
                "kind": "audio",
                "clip_key": "prompt-revoke",
            },
        )
        assert res.status_code == 201
        media_id = res.json()["media_object_id"]
        storage_key = res.json()["storage_key"]

        wav = _minimal_wav_bytes()
        assert (
            client.put(
                f"/media/{media_id}/content",
                content=wav,
                headers={"Content-Type": "audio/wav"},
            ).status_code
            == 200
        )
        assert head_object_size(storage_key) == len(wav)

        # Guardian turns off audio consent before /attach completes.
        with SessionLocal() as revoke_db:
            c = revoke_db.query(Consent).filter_by(child_id=child_id).first()
            assert c is not None
            c.audio = False
            revoke_db.commit()

        denied = client.post(f"/media/{media_id}/attach", json={"duration_ms": 1200})
        assert denied.status_code == 403
        assert head_object_size(storage_key) is None

        with SessionLocal() as check_db:
            row = check_db.get(MediaObject, uuid.UUID(media_id))
            assert row is not None
            assert row.status == "abandoned"
    finally:
        if storage_key is not None:
            delete_object_quietly(storage_key)
        _cleanup(child_id)


@pytest.mark.auth
def test_b05_auth_isolation_for_audio_consent_and_cleanup() -> None:
    with world(client) as w:
        child_a = str(w.children["child_a"])
        # Guardian of child_a can check audio consent; other family, teacher, therapist, admin denied.
        assert (
            client.get(f"/children/{child_a}/audio-consent", headers=w.h("parent_a")).status_code
            == 200
        )
        for role_key in ("parent_b", "teacher", "therapist", "admin"):
            assert (
                client.get(f"/children/{child_a}/audio-consent", headers=w.h(role_key)).status_code
                == 403
            )
        assert client.get(f"/children/{child_a}/audio-consent").status_code == 401

        # Admin-only cleanup endpoint denies non-admins (403) and unauthed (401).
        for role_key in ("parent_a", "teacher", "therapist"):
            assert (
                client.post("/admin/media/cleanup-unlinked", headers=w.h(role_key)).status_code
                == 403
            )
        assert client.post("/admin/media/cleanup-unlinked").status_code == 401
        assert client.post("/admin/media/cleanup-unlinked", headers=w.h("admin")).status_code == 200
