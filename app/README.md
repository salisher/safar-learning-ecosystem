# Safar app (Flutter)

One codebase serves the Android tablet app and Flutter web dashboards. Contract: the backend's `/openapi.json` and `docs/activity-signal-map.md`.

## Run

```bash
flutter pub get
flutter gen-l10n
flutter run -d <device> --dart-define=API_DEV_PORT=8000      # debug: http://10.0.2.2:<port> on the emulator, localhost on web
flutter run -d <device> --dart-define=API_BASE_URL=https://...  # any other backend
```

## Test

For a short manual pass across all four dashboards, offline recovery, and voice capture, use the [checkpoint smoke test](../docs/checkpoint-smoke-test.md).

```bash
flutter analyze && dart format --set-exit-if-changed lib test integration_test test_e2e
flutter test                                                   # unit + widget tests, no backend
flutter test test_e2e --dart-define=E2E_API_BASE_URL=http://127.0.0.1:8000   # host, real backend
flutter test integration_test/foundations_test.dart -d <emulator> --dart-define=API_DEV_PORT=8000
```

## Admin dashboard

Sign in as a seeded development administrator to open Staff directory, Create staff account, Review workspace, Access history or Content review. Teachers can open [Calendar and Practice coverage](../docs/teacher-workflow.md). The [Admin workflow guide](../docs/admin-workflow.md) covers local setup, role checks, deactivation and testing against an isolated API.

## Session and activity smoke checks

Use a development API with the migrations applied to a disposable PostgreSQL database and the development SMS provider. Check both `GET /health` and `GET /openapi.json`.

1. Run `flutter run -d chrome --dart-define=API_DEV_PORT=8000`. In Chrome DevTools Network, preserve the log and filter for `/auth/otp/`. Use a fictional guardian and the code shown by the debug build. Check the POST status separately from the CORS preflight. If the POST stalls or fails, compare it with a direct POST to the same host. Confirm that the spinner clears, an error appears, and the button can send again. After verification, complete the first onboarding or select an existing child.
2. Open **Add a child** with a guardian profile already saved. Check the prefill and repeat with a slowed `GET /me/guardian-profile` while editing the fields. A fresh guardian can enter both fields. In a test fixture, return the onboarding codes `age_out_of_range`, `school_required` and `school_not_found` and verify the corresponding steps and draft. Use children with no completed days and days 1 and 3 completed to check guardian progress. Compare Today against the server's activity list and re-offers. Complete the last Week 1 day and finish the session to load the practice plan. Use a fixture with a due recheck to see the recheck activities.
3. In Which Word?, play a prompt, select a picture, and stop. In Watch the Pond, withhold a tap on at least one trial. Check the event batch for Which Word? v1 (`target`, `selected`, `reaction_ms`) and Pond v2 (`trial_type`, `responded`, `reaction_ms`, `time_bucket`, `distractor`). Withholding should send `false` and `null` for the response and reaction time. Replay a captured fictional batch and confirm that its accepted events report as duplicates. Exercise a rejected event and check that its reason stays in local storage. Switch to Urdu script to check right-to-left controls and to Roman Urdu to check left-to-right controls.
4. Use a local test proxy to drop the response after the API commits a session start, then repeat for a run start. Check that a retry sends the same body and `Idempotency-Key` and receives the original ID. Repeating a key with a changed body in a direct API check should return 409. Start a fresh operation to check that it has a new key. Block API calls during Stars play, answer some trials, and reopen Safar. Unblock the API, retry the child list if needed, and select **Continue**. Check that the run and its trial order match Today, the game resumes at the next unanswered trial, and queued events are each delivered once. The child list, Today and new starts require access to the API after a cold launch.
5. On an Android tablet emulator, repeat sign-in, play, and outage recovery with `flutter run -d <emulator> --dart-define=API_DEV_PORT=8000`. For a physical device, use `--dart-define=API_BASE_URL=http://<development-host>:8000` with an API address reachable from the device. Listen to the Which Word? audio on the device and check the SQLite queue after reopening.

Watch the Pond uses fixed trial sets for the two scheduled runs. Its current stimuli use platform emoji and a visual distractor. Which Word? uses provisional English picture pairs and locally synthesized English prompts so the listening flow can be tested offline in an open game. Before release, replace these prompts and pictures with approved stimuli, validate word familiarity and the audio contrasts for the intended languages, and review the Pond presentation and timing with the content team.

## Layout

- `lib/api/`: dio client and typed models.
- `lib/auth/`: phone OTP sign-in state, token in secure storage.
- `lib/events/`: the offline event queue (SQLite on the tablet and secure browser storage on web), synced to `POST /events/batch`.
- `lib/l10n/`: ARB files for `en`, `ur` (Urdu script, right-to-left) and `ur_Latn` (Roman Urdu, left-to-right). Generated code is in `lib/l10n/gen/`.
- `lib/ui/`: screens.
