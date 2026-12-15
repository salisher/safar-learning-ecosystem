# Activity → signal → skill map

For each activity: the event types it emits, the shape of `payload` for each, and which skill dimension it feeds. This is the contract between the Flutter app, the events API and scoring (PROJECT.md §6 and §9).

**Status: rewritten 2026-10-19 for the adopted week-1 design** (`docs/activity-map-research.md`; decision log rows dated 2026-10-19). The research basis for every choice below is in that report. Every reliability figure, trial count and threshold is a placeholder tagged **[LIT]** (literature estimate from a different population), **[DP]** (design proposal) or **[CALC]** (illustrative calculation), until a test-retest pilot replaces it.

## When scores are recomputed

`POST /children/{id}/score` and completion of the last outstanding Week 1 day both run the same pipeline (`app/scoring/pipeline.py`):
1. Recompute scores.
2. Run the comfort-pattern detector.
3. Regenerate the plan.
4. Run `flag_serious_signals()`, which only queues a human review.

## How a score's confidence is computed

Every extractor uses `app/scoring/common.py`:

```
confidence = min(cap, SpearmanBrown(r0, n / n0)) × product(quality factors)
```

- `r0` is the task's reference reliability at `n0` trials (listed per activity below). `n` pools every run of the task, so a repeat run lengthens the test and raises the score's confidence.
- The quality factors are in [0, 1]:
  - `completion`: n / (n + Σ `trials_remaining` on `quit` events).
  - `fast_responses`: 1 − the share of responses under 200 ms [DP], where reaction times exist.
- Every component is stored in `skill_scores.evidence.confidence_components`.
- The plan engine's `confidence ≥ 0.5` gate therefore means "estimated reliability of at least .5".

When several tasks feed one dimension, `recompute_scores` writes **one** row per dimension. The score is the confidence-weighted mean of the tasks, and the confidence is the confidence-weighted mean of their confidences [DP]. Each task's result is kept in `evidence.components`. No Spearman–Brown gain is claimed across different tasks, because they are not parallel forms.

**Quits and skips** (rule #5): a score uses completed trials only. A quit lowers confidence through `completion` and is never turned into a low score. A `quit` event may carry `{"trials_remaining": int}`.

## Skill model (12 keys)

| Key | Week-1 status | Sources |
|---|---|---|
| `sustained_attention` | scored | watch_the_pond ×2 (clean trials) |
| `impulse_control` | scored | stars_not_clouds ×2 |
| `working_memory` | scored | copy_the_pattern ×2 (`wm_visuospatial`), follow_instructions (`wm_verbal`) |
| `auditory_comprehension` | scored | story_and_questions; follow_instructions only if the vocabulary check passed |
| `reading_comprehension` | scored for readers only | read_and_answer (decoding-gated) |
| `speech_perception` | scored (**new**) | which_word |
| `emotion_recognition` | scored | how_does_she_feel ×2 |
| `social_problem_solving` | scored (**new**) | what_would_you_do (once the reviewer-panel rubric exists) |
| `self_confidence` | scored (provisional composite) | oops_try_again ×3, level_choice ×6; about_me once its items are keyed. Facet weights by age band |
| `articulation` | captured, no week-1 score | name_the_picture audio |
| `expressive_language` | captured, no week-1 score | speak_this_line, name_the_picture, retell_the_story audio |
| `social_communication` | reserved | none in week 1 |

Not dimensions any more:
- `distractibility` is the `distractor_cost` evidence sub-score of `sustained_attention`.
- `sensory_regulation` is a comfort-preferences profile and is never scored.

The authoritative list is `app/scoring/dimensions.py`. `recompute_scores` raises an error if an extractor ever writes a dimension that isn't scored.

## Week-1 schedule

`app/week1/schedule.py`. The order is fixed, and so is each activity's position within its day. Attention tasks come first on the days they appear.

| Day | Activities |
|---|---|
| 1 | sensory_setup → stars_not_clouds → which_word |
| 2 | watch_the_pond (distractor set A) → how_does_she_feel (set A) → story_and_questions (stories 1–2) |
| 3 | copy_the_pattern → follow_instructions → tower mini-game (oops_try_again, level_choice) |
| 4 | stars_not_clouds → speak_this_line → name_the_picture |
| 5 | what_would_you_do → about_me → tower mini-game |
| 6 | watch_the_pond (distractor set B) → how_does_she_feel (set B) → story_and_questions (stories 3–4) |
| 7 | copy_the_pattern → read_and_answer → retell_the_story → tower mini-game |

- **The tower mini-game** is one game that logs two activity keys, each with its own activity run: `oops_try_again`, then `level_choice`.
- **Mood** is session-level. Send it as `mood_before` on `POST /sessions` and `mood_after` on `PATCH /sessions/{id}`.
  - It is an integer valence from −2 to +2 [DP], enforced by the API (422 otherwise) and by a DB check. Ages 5–7 see 2 faces (map happy → +1, not happy → −1), 8–10 see 5 faces, 11–12 see 5 faces plus an optional arousal choice. The app maps the face to the number.
  - Mood is never scored. It is a covariate and a delivery trigger.
- **Re-offers:** during week 1, `GET /children/{id}/today` also returns `reoffer`. That is a list of activities skipped on an earlier day, never completed, and not yet re-offered. Each is offered once, optionally, after the day's activities. Log the run with today's `day_index`. Re-offers never block the gate, and a quit is not re-offered.
- **Not in week 1:**
  - `wait_for_the_bell` and `chat_with_a_character` are deferred. They stay registered, but are not scheduled, scored or catalogued.
  - `distraction_garden` is gone; it is now a condition inside `watch_the_pond`.
  - `mood_check_in` is gone; mood is recorded at session level instead.

---

## `activity_version` strings (2026-11-03)

Every event carries `activity_version`, a semantic version for that activity's payload. A major version changes when an existing field changes meaning or a required field is added. A minor version adds optional fields that older scoring ignores. A patch changes nothing in the payload. Send exactly these strings:

| Activity | `activity_version` | Payload |
|---|---|---|
| `stars_not_clouds` | `2.0.0` | v2: one `response` per trial, with `trial_type`, `responded` and `reaction_ms` |
| `watch_the_pond` | `2.0.0` | v2: one `response` per trial, including `distractor` |
| `read_and_answer` | `2.0.0` | v2: the decoding probe first |
| `how_does_she_feel` | `2.0.0` | v2: `target` and `selected`; the server works out correctness |
| `oops_try_again` | `1.1.0` | adds `setback_id` |
| `follow_instructions` | `1.1.0` | adds `phase: "vocab_check"` |
| `story_and_questions` | `1.1.0` | adds the sub-score fields |
| `speak_this_line` | `2.0.0` | server-confirmed capture references the attached media UUID and validated duration |
| every other activity | `1.0.0` | as documented in its section |

Scoring decides which format an event uses from the payload's shape, not from this string, so a v1 payload still scores as v1. The string is still required: it is stored with every event, so a later payload change can be told apart in the data (rule #7). The app should never send a version that isn't in this table. If a payload has to change, update this table first.

## Week 1 catalog

The schedule contains 16 distinct keys. Tower accounts for two of them. The table shows current event versions. The activity sections below give payload shapes and retained legacy behavior. Catalog-only entries have no published content version or confirmed content locale keys. The five games marked playable have Flutter players.

| Activity | Event version | Content version and availability | Locale keys | Event types and media |
|---|---|---|---|---|
| `sensory_setup` | `1.0.0` | Catalog only | Pending | `setting_changed`. Comfort settings and no media capture. |
| `stars_not_clouds` | `2.0.0` | `2026.12.1`, playable, approved baseline | `en`, `ur`, `ur-Latn` | `response`, `quit`, `skip`. Star and cloud icons. |
| `which_word` | `1.0.0` | `2026.12.1`, playable, provisional | `en`, `ur`, `ur-Latn` UI, `en` prompts | `response`, `quit`, `skip`. Bundled prompt audio and picture choices. Playback requires no microphone or recording consent. |
| `watch_the_pond` | `2.0.0` | `2026.12.1`, playable, provisional | `en`, `ur`, `ur-Latn` | `response`, `quit`, `skip`. Fish, leaf and visual bird distractor. |
| `how_does_she_feel` | `2.0.0` | Catalog only | Pending | `response`. Illustrated faces, sets A and B. |
| `story_and_questions` | `1.1.0` | Catalog only | Pending | `response`, `hint`. Story playback and one replay. |
| `copy_the_pattern` | `1.0.0` | `2026.12.1`, playable, provisional | `en`, `ur`, `ur-Latn` | `response`, `quit`, `skip`. 3×3 styled block sequences (10 deterministic trials; Set A Day 3, Set B Day 7). |
| `follow_instructions` | `1.1.0` | Catalog only | Pending | `response`, `hint`. Spoken instructions, vocabulary pre-check and repeat. |
| `oops_try_again` | `1.1.0` | Catalog only | Pending | `retry`, `quit`, `skip` within Tower setbacks. No media capture. |
| `level_choice` | `1.0.0` | Catalog only | Pending | `response` for Tower rounds and choices. No media capture. |
| `speak_this_line` | `2.0.0` | Playable (bundled line) | en, ur, ur-Latn | `audio_captured` after attachment and `skip`. One localized line with consent-gated recording. |
| `name_the_picture` | `1.0.0` | Catalog only | Pending | `response`, `audio_captured`. Pictures with target phonemes and consent-gated audio capture. |
| `what_would_you_do` | `1.0.0` | Catalog only | Pending | `response`. Vignettes and reviewer rubric pending. |
| `about_me` | `1.0.0` | Catalog only | Pending | `response`. Two-picture items and reviewed choice keys pending. |
| `read_and_answer` | `2.0.0` | Catalog only | Pending | `response`, `hint`. Decoding probe, passages and tap-to-hear words. |
| `retell_the_story` | `1.0.0` | Catalog only | Pending | `audio_captured`. Six pictures and consent-gated audio capture. |

Use the neutral skip path without audio consent on Day 4 and for the retell. No Week 1 catalog entry requests video. The playable clients send `quit` with `trials_remaining` and Today sends `skip` with an empty payload. The audio-capture sections describe the intended event payloads; the recording clients still need a confirmed upload and media-reference contract before shipping.

For team confirmation before publishing the catalog-only entries, decide the locale keys and any separate prompt languages, final assets and reviewed items, run/recovery IDs and timing. Confirm the emotion vocabulary, Tower cross-run linkage and choice index conventions, and unrecorded-response/skip payloads for naming and retell.

## `stars_not_clouds` — scored, `app/scoring/stars_not_clouds.py`

Go/no-go, two runs (days 1 and 4).

| event_type | payload | feeds |
|---|---|---|
| `response` (**v2**, one per trial, withheld trials too) | `{"trial_type": "go"\|"nogo", "responded": bool, "reaction_ms": int\|null}` | `impulse_control` |
| `tap` (v1, legacy) | `{"target": "star"\|"cloud", "reaction_ms": int}` | `impulse_control` |

For resumable Week 1 play, send an ordered array of 60 `"go"` and 20 `"nogo"` entries as `trial_order` on `POST /activity-runs`. Save each response using UUIDv5 with the run UUID as namespace and `stars_not_clouds:response:<zero-based index>` as the name. For a quit, use `stars_not_clouds:quit` in the same namespace. The v2 event payload stays the same. On the current Week 1 day, `GET /children/{id}/today` gives callers with play access the open run's version, order, and accepted event IDs. Merge those IDs with pending local responses scoped to the same child, session, and run before selecting the next unanswered trial. Runs saved before `trial_order` was available have no recoverable sequence.

- **Score (v2):** d′ mapped onto 0–100. d′ 0 maps to 0 and d′ ≥ 3 maps to 100 [DP], with a log-linear correction. A child who never taps can't score high, which closes the v1 gap.
- **Evidence (v2):** commission rate per no-go trial (the most stable go/no-go measure, ICC .76 [LIT Hedge]), omission rate, and RT CV on hits (`go_rt_cv`). RT CV is a skill signal, never a marker.
- **Score (v1):** used only when no v2 trials exist. It is 100 × (1 − cloud taps / valid taps), with correctness taken from `target`.
- **Confidence:** r₀ .65 at n₀ 80 [LIT Clark et al. 2023, ages 5–6 ω], cap .85. Quality factors: completion and fast responses.

## `watch_the_pond` — scored, `app/scoring/watch_the_pond.py`

Rare-target CPT, two runs (days 2 and 6). It hosts the distractor condition.

| event_type | payload | feeds |
|---|---|---|
| `response` (**v2**, one per trial) | `{"trial_type": "target"\|"nontarget", "responded": bool, "reaction_ms": int\|null, "time_bucket": int, "distractor": bool}` | `sustained_attention` |
| `response` (v1, legacy) | `{"time_bucket": int, "correct": bool, "distractor": bool}` | `sustained_attention` |

- **v2:** correctness is worked out on the server (responded == is target). The score is d′ on clean trials mapped onto 0–100 [DP]. Omission rate (the largest CPT effect, δ 1.34 [LIT Huang-Pollock]) and commission rate go to evidence.
- **Distractors:** about 10% of trials [LIT Forster] carry a visual pop-up or novel sound (`distractor: true`). The schedule is fixed and the same for every child, with a different fixed set on each run.
- **Score (v1):** 100 × accuracy on clean trials only.
- **Evidence:**
  - `distractor_cost`: clean accuracy minus distractor accuracy, in points. Provisional; it replaces the old `distractibility` dimension.
  - `exploratory_half_decrement`: first half minus second half, per run. Logged only, because it rests on about 15 targets per half [CALC].
- **Confidence:** r₀ .65 at n₀ 80 [LIT Clark], cap .85.

## `follow_instructions` — scored, `app/scoring/follow_instructions.py`

Gathercole's following-instructions paradigm, day 3.

| event_type | payload | feeds |
|---|---|---|
| `response` (vocabulary pre-check) | `{"phase": "vocab_check", "correct": bool}` | gate for `auditory_comprehension` |
| `response` (trial) | `{"n_steps": int, "steps_followed": int, "reaction_ms": int}` | `working_memory` (`wm_verbal`), `auditory_comprehension` |
| `hint` | `{}` (repeat requested) | evidence only |

- **Score:** partial credit, 100 × steps followed / steps presented. `steps_followed` counts actions in the correct serial position.
- **`auditory_comprehension`** gets the same score only when every vocabulary check passed. A failed check is a language flag in evidence (`vocab_check`), not a score.
- **Repeat requests** are logged separately from errors and are no longer a penalty.
- **Confidence:** r₀ .6 at n₀ 10 [DP], cap .75.

## `copy_the_pattern` — scored, `app/scoring/copy_the_pattern.py`

Corsi block-tapping, two runs (days 3 and 7).

| event_type | payload | feeds |
|---|---|---|
| `response` | `{"sequence_length": int, "correct_order": bool}` | `working_memory` (`wm_visuospatial`) |

- **Score:** the longest correct length in each run (`span_per_run`), averaged across runs and scaled so a span of 10 is 100. The cap is a placeholder until it is checked against per-year Corsi norms.
- **Confidence:** r₀ .5 at n₀ 10 [DP: "at most ~.5 after one run"], cap .75.

## `story_and_questions` — scored, `app/scoring/story_and_questions.py`

Narrative listening comprehension, 4 stories (days 2 and 6).

| event_type | payload | feeds |
|---|---|---|
| `response` | `{"correct": bool, "question_type": "literal"\|"inferential", "social": bool, "after_replay": bool}` | `auditory_comprehension` |
| `hint` | `{}` (the one allowed replay) | evidence |

- **Score:** 100 × proportion correct on first-attempt answers.
- **Evidence:** answers given after a replay are scored separately (`after_replay_score`). Literal, inferential, social and non-social sub-scores are stored too.
- **Confidence:** r₀ .70 at n₀ 30 [LIT Santos et al. 2015], cap .85. That gives about .28 at 5 items and about .66 at 25 [CALC].

## `read_and_answer` — scored for readers only, `app/scoring/read_and_answer.py`

Decoding-gated reading, day 7. Payload v2: this is a breaking change from v1.

| event_type | payload | feeds |
|---|---|---|
| `response` (probe) | `{"phase": "decoding_probe", "level": "none"\|"letter"\|"word"\|"sentence"\|"story"}` | gate |
| `response` (passage) | `{"phase": "passage", "correct": bool, "time_on_task_ms": int}` | `reading_comprehension` |
| `hint` | `{}` (tap-to-hear a word) | evidence |

- **Gate:** the highest probe level must be `sentence` or above. Otherwise **no score is written** ("insufficient evidence"), never a low score. The app should end the task after the roughly 1-minute probe for non-readers.
- **Score:** passage accuracy.
- **Confidence:** r₀ .7 at n₀ 20 [DP], cap .85.
- **Follow-up:** gating and scoring separately per language.

## `which_word` — scored, `app/scoring/which_word.py`

Minimal-pair discrimination, day 1. It feeds `speech_perception`, **not** `articulation`.

| event_type | payload | feeds |
|---|---|---|
| `response` | `{"target": str, "selected": str, "reaction_ms": int}` | `speech_perception` |

- **Score:** chance-corrected, 100 × max(0, (p − .5) / .5). Correctness is `target == selected`, worked out on the server.
- **Confidence:** r₀ .6 at n₀ 20 [DP], cap .85. Quality factors: completion and fast responses.
- **Does not drive the plan:** low `speech_perception` never triggers `speech_need`.

## `how_does_she_feel` — scored, `app/scoring/how_does_she_feel.py`

Emotion labelling with illustrated South Asian faces, two runs (days 2 and 6, sets A and B). Payload v2.

| event_type | payload | feeds |
|---|---|---|
| `response` | `{"target": emotion, "selected": emotion, "reaction_ms": int}` | `emotion_recognition` |

- **Score:** one aggregate accuracy. Correctness is worked out on the server; any client `correct` flag is ignored.
- **Evidence:** per-emotion accuracy only.
- **Confidence:** r₀ .88 at n₀ 114 [LIT PMC8645551], cap .85. That gives about .49 for one 15-trial session and about .66 after both [CALC].

## `what_would_you_do` — built, scores once the rubric exists, `app/scoring/what_would_you_do.py`

SIP vignettes, 6–8 scenes on day 5. It feeds `social_problem_solving`.

| event_type | payload | feeds |
|---|---|---|
| `response` | `{"scene_id": str, "context_type": str, "chosen_function": "assertive_prosocial"\|"help_seeking"\|"withdraw"\|"retaliate", "intent"?: "accident"\|"on_purpose"\|"dont_know"}` | `social_problem_solving` |

- **Score:** 100 × the share of choices that are context-appropriate, among scenes the rubric covers.
- **Rubric:** `SCENE_RUBRIC` maps each scene to its appropriate functions and is set by a Pakistani reviewer panel.
  - It is **empty until the panel meets**, so production writes no score yet.
  - Help-seeking from an elder counts as competent in many scenes.
- **Evidence:** the response profile and intent answers. These are descriptive, never a penalty.
- **Confidence:** r₀ .5 at n₀ 8 [DP], cap .7.

## `oops_try_again` — scored, `app/scoring/oops_try_again.py`

Persistence after a setback, inside the tower mini-game, three setbacks (days 3, 5 and 7).

| event_type | payload | feeds |
|---|---|---|
| `retry` | `{"setback_id": str, "time_to_retry_ms": int}` | `self_confidence` (facet: persistence after difficulty) |
| `quit` / `skip` | `{"setback_id": str}` ("do something else") | `self_confidence` |

- **Score:** the persistence index, 100 × setbacks followed by at least one retry ÷ setbacks. Retries are counted up to 3 per setback.
- **"Do something else"** is a comfort signal and is rewarded the same as a retry. Events without a `setback_id` (v1) each count as their own setback.
- **Confidence:** r₀ .5 at n₀ 3 setbacks [DP], cap .7.
- **Low mood:** the existing scorer counts setbacks at half weight when the session starts at mood −1 or −2 [DP]. It uses the weights in the persistence ratio and the effective sample size for confidence.
- **Calm mode (pending):** the payload is defined under [`sensory_setup`](#sensory_setup--context-never-scored). Before changing persistence scoring, approve the calm-mode weight, whether it affects the ratio and confidence, and how it combines with the existing low-mood weight. Also decide how to associate a change with a setback, when the state resets, and how older events with no recorded setting should contribute.

## `level_choice` — scored, `app/scoring/level_choice.py`

Choice points inside the tower mini-game (days 3, 5 and 7, 2 per day). The tower's rounds are logged under this key too, so the server can work out the supported level itself.

| event_type | payload | feeds |
|---|---|---|
| `response` (round) | `{"phase": "round", "level": "practice"\|"fun"\|"big_challenge", "success": bool}` | supported level |
| `response` (choice) | `{"phase": "choice", "choice_point": int, "chosen_level": "practice"\|"fun"\|"big_challenge", "door_position": int}` | `self_confidence` (facet: challenge calibration) |

- **Supported level:** the highest level with ≥ 50% success [DP] among that run's rounds (that day's tower game). It is `practice` if there is none.
- **Score:** points per choice by distance (chosen − supported) [DP]. 0 or +1 scores 100, −1 scores 50, ±2 scores 0. The score is the average across choices.
- **Evidence:** every choice is listed. `same_door_every_time` flags a position streak (5–7-year-olds pick by position).
- **Confidence:** r₀ .5 at n₀ 6 [DP], cap .7.

## `about_me` — built, scores once items are keyed, `app/scoring/about_me.py`

6–8 original two-picture behaviour items, half of them reverse-keyed, on day 5.

| event_type | payload | feeds |
|---|---|---|
| `response` | `{"item_id": str, "choice": "a"\|"b"}` | `self_confidence` (facet: self-perception) |

- **Score:** the share of confidence-keyed choices.
- **Item keys:** `ITEM_KEYS` maps each item to its confidence-keyed choice. It is **empty until the items are authored and reviewed**, so production writes no score yet.
- **Confidence:** r₀ .6 at n₀ 8 [DP], capped by age band at .3 / .5 / .7 for 5–7 / 8–10 / 11–12. An unknown band gets .3. It is halved when every answer picks the same side (acquiescence), given at least 4 items.

## `self_confidence` composite

The facets are combined with pre-declared weights by age band [DP]. The facets present are renormalised, and each stays visible in `evidence.components`.

| Band | about_me | oops_try_again | level_choice |
|---|---|---|---|
| 5–7 (and unknown) | .20 | .40 | .40 |
| 8–10 | .27 | .365 | .365 |
| 11–12 | .33 | .33 | .33 |

With about_me's .3 cap for ages 5–7, all three facets at their week-1 confidences give a composite of about .46. So `confidence_need` stays below the gate for most young children until the facets are validated, which matches the report's caution.

## `speak_this_line` — capture, transcription preview and manual review

Sentence repetition, day 4. Audio is stored only with audio consent (rule #6). Without consent, the child gets a neutral skip.

| event_type | payload | feeds |
|---|---|---|
| `audio_captured` | `{"media_object_id": uuid, "duration_ms": int}` | Recording evidence for human review |
| `skip` | `{}` (no response or no consent) | comfort signal |

The server writes the v2 capture event when it attaches the validated WAV. The event references the media UUID. Legacy v1.0 events use their original schema. A therapist with a live grant and audio consent may rate the clip while the transcript is still pending. Ratings record how much of the prompted line was heard. Keep them outside `skill_scores` until the team validates a rubric. Whisper text is available in the developer preview and never feeds scoring.

## `name_the_picture` — capture only

Confrontation naming, 15–20 items with target phonemes, day 4.

| event_type | payload | feeds |
|---|---|---|
| `response` | `{"item_id": str, "reaction_ms": int}` (onset latency) | `expressive_language` (evidence, scored later) |
| `audio_captured` | `{"storage_key": str, "item_id": str}` | `articulation` (scored later) |

The old latency-based `expressive_language` score has been removed. Any latency-only evidence will be capped at confidence ≤ 0.3 when scoring returns.

## `retell_the_story` — capture only

MAIN-style six-picture retell, one story, day 7.

| event_type | payload | feeds |
|---|---|---|
| `audio_captured` | `{"storage_key": str, "duration_ms": int}` | `expressive_language` (scored later) |

## `sensory_setup` — context, never scored

Comfort preferences, set on day 1 and re-offered with one tap at each session start.

| event_type | payload | feeds |
|---|---|---|
| `setting_changed` | `{"setting": str, "value": str}`, with optional string `context` | comfort profile |

For `activity_version: "1.0.0"`, a calm-mode change uses `event_type: "setting_changed"` and one of these payloads:

```json
{"setting": "calm_mode", "value": "on"}
```

```json
{"setting": "calm_mode", "value": "off"}
```

`value` is a lowercase string. The app's event envelope forwards the payload as JSON and `/events/batch` stores it as sent. The envelope permits a free-form payload, so a missing calm-mode setting records no calm-mode state. An explicit `"off"` records that calm mode was disabled.

Settings drive delivery straight away. The backend uses comfort reductions as context for a human-reviewed `app_pattern` support signal. This detector counts only `"on"` for calm mode. It does not count `"off"` or events without a calm-mode change.

The detector is `app/support/patterns.py`, rule `frequent_comfort_reduction_v1`. Its thresholds are [DP] placeholders, because there is no novelty baseline yet:
- It counts at least 6 comfort reductions (calm mode on; sound, volume, animation or music turned low, off, down or quiet) across at least 3 sessions.
- The first session, the day-1 setup, is excluded.
- It only ever opens a `pending_review` signal.
- Nothing new opens while one is pending or confirmed. After a dismissal, a new one opens only once the count has grown by another 6.

## Deferred (registered, not in week 1)

- **`wait_for_the_bell`:** delay aversion. There is no child reliability data, and early taps are ambiguous.
- **`chat_with_a_character`:** turn-taking. Latency is not a competence proxy, and content needs the speech pipeline. It will feed `social_communication` later.

## Support signals: the non-score inputs to the plan engine

`speech_need` and `sensory_need` can't fire from week-1 scores, so they read **support signals** instead (`support_signals` table). None of these are onboarding questions (rule #10).

| Kind | Origin | Status on arrival | Fires its rule when |
|---|---|---|---|
| `speech_concern` | guardian, teacher | `pending_review` | a human reviewer confirms it (rule #8) |
| `sensory_need` | guardian, therapist | `confirmed` (the input is itself the human action) | on arrival |
| `sensory_need` | app_pattern | `pending_review` | a human reviewer confirms it |

Endpoints:
- `POST /children/{id}/support-signals` takes `{kind, origin, submitted_by?, note?, details?}`.
- `GET /children/{id}/support-signals` lists them.
- `PATCH /support-signals/{id}` takes `{status: confirmed|dismissed, reviewer_id}`. Allowed transitions: pending_review → confirmed or dismissed; confirmed → dismissed. Dismissed is terminal.

The API refuses `app_pattern`; only a server-side detector may create those. The confirmed signal IDs are stored in the plan's `rationale.support_signals` (rule #7).

Auth is still stubbed, so nothing yet checks the caller's role.

## Server-only activity keys (2026-10-29)

`tutor_confidence` is registered so the tutor can record agent events (`source = "agent"`, with `model` and `prompt_version`). The app never sends it: `POST /events/batch` stores everything it receives as `source = "game"`. Payload: `{"conversation_id": "...", "praise_type": "ability" | "effort" | "none"}`. Scoring ignores agent events until agent judgments are validated against therapist/teacher ratings.
