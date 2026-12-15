# Speak This Line

## Try the game

1. Open the Flutter debug app and sign in as a fictional guardian. Select a child and enable audio consent under their sharing settings.
2. Open **Settings → Try Speak This Line**. Read the displayed line and select **Start recording**, **Stop**, then **Save recording**. **Listen back** is available before saving.
3. If the optional local worker is running, select **Check transcript** to retrieve its result. The preview does not change Week 1 progress.
4. To try the scheduled activity, open the child’s **Today** screen on Day 4. The activity can finish as soon as the recording attaches. If consent or the microphone is unavailable, skip and continue.

## Manual review

Sign in as a therapist with an active grant for the child. Open **Speech review**, listen to the original recording, and choose **Whole line heard**, **Part of the line heard**, or **Unable to rate**. Practice recordings are marked separately from scheduled recordings. A rating stores the reviewer and time and stays separate from skill scores. A therapist may rate the recording before transcription finishes or with the worker stopped.

Audio consent is checked before capture, upload, attachment, playback and transcript retrieval. Turning audio consent off cancels the child’s attempts and clears their stored transcripts. The existing media retention policy applies to attached raw audio.

## Start the optional transcription worker

From the backend directory, use the same local PostgreSQL and MinIO configuration as the API. Apply the new migration with `alembic upgrade head`. Install the optional dependency and download the model once before starting the worker.

```powershell
.\.venv\Scripts\python.exe -m pip install -e ".[speech]"
.\.venv\Scripts\python.exe -c "from faster_whisper.utils import download_model; download_model('base')"
.\.venv\Scripts\python.exe -m app.speech.worker
```

The worker runs locally and reads attached WAVs from MinIO. The English prompt uses English transcription. The Urdu and Roman Urdu prompts use Urdu transcription. Urdu model output may be in Urdu script even when the prompt is shown in Roman Urdu. The model can be omitted for manual review. For a different cached model or a local model directory, use `--model`.

## API

- `GET /children/{id}/speech/{media_id}/transcript` returns the guardian’s transcript status and any available text.
- `GET /children/{id}/speech/reviews` lists the latest 50 reviewable clips for a therapist with an active grant.
- `GET /children/{id}/speech/{media_id}/audio` returns the protected WAV to an authorized therapist.
- `PUT /children/{id}/speech/{media_id}/rating` records a manual rating. An identical retry by the same reviewer succeeds.
