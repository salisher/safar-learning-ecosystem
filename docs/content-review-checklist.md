# Activity Content Review Checklist (F2 / B2)

This checklist tracks content-team sign-off before an administrator approves and publishes a new content version.

## 1. Which Word? (`which_word`, payload `v1.0.0`, current content `2026.12.1`)

Current provisional set: 5 English minimal pairs (`cat/bat`, `coat/goat`, `bear/pear`, `chair/hair`, `light/kite`) played across 4 rounds (20 trials) using locally synthesized `.wav` prompts under `app/assets/which_word/`.

- [ ] **Word familiarity:** Confirm every target and foil is familiar to Pakistani children across age bands `5_7`, `8_10`, and `11_12` (or define age-band / locale-specific pair sets in a new `content_version`).
- [ ] **Audio contrasts:** Verify native-speaker recordings for each pair (replacing synthesized `.wav` files), checking loudness normalization, acoustic clarity of the minimal contrast, and intelligible playback on low-end Android tablets and Chrome.
- [ ] **Visual stimuli:** Review picture cards for cultural appropriateness, visual distinguishability, and zero ambiguity between foil and target.
- [ ] **Prompt language & replay:** Confirm whether `prompt_locale` stays English or expands to Urdu minimal pairs, and confirm `replay_allowed: true` behavior matches clinician expectations.

Engineering walkthrough (2026-12-09). The manifest references all ten bundled WAV files, and each has a readable header and nonzero audio frames. A bundled prompt completed playback in Chrome and the choices appeared. The five pairs remain English across all three UI locales. The picture choices are labeled Material icons, including a night icon for bat, a tree for bear, a leaf for pear, and wind for kite. Review those for ambiguity when a child can't rely on the text label. Native-speaker recording, loudness, acoustic contrast, familiarity, picture comprehension and prompt/replay sign-off are still open.

## 2. Watch the Pond (`watch_the_pond`, payload `v2.0.0`, current content `2026.12.1`)

Current provisional parameters: 120 trials (2 buckets × 60 trials; 15 targets / 45 nontargets per bucket), `stimulus_ms: 1200`, `inter_trial_gap_ms: 400`, 10% visual distractor (`set_a_seed: 379` on days `< 6`, `set_b_seed: 821` on days `>= 6`).

- [ ] **Stimulus timing:** Validate `stimulus_ms` (1200 ms) and `inter_trial_gap_ms` (400 ms) across ages 5–12 so target detection is challenging without frustrating 5–7-year-olds.
- [ ] **Visual presentation:** Approve the Fish (target) / Leaf (nontarget) styled cards and verify contrast/readability in English, Urdu RTL, and Roman Urdu LTR.
- [ ] **Distractor presentation:** Validate the visual distractor placement, size, and 10% schedule (`distractor_interval: 10`) so `distractor_cost` cleanly separates clean vs. distractor trials without inducing sensory overload.

Engineering walkthrough (2026-12-09). The current manifest sets 120 trials, 1200 ms stimulus duration, 400 ms gap, and a visual distractor every tenth trial. Flutter renders fish and leaf cards with a bird distractor and localized labels. The Chrome smoke showed a trial stimulus and returned to Today. Reviewers still need to approve readability and contrast across the three layouts, timing by age band, and the distractor's placement and intensity. Both activities remain provisional.

## 3. Copy the Pattern (`copy_the_pattern`, payload `v1.0.0`, current content `2026.12.1`)

Current provisional parameters: 10 deterministic Corsi block-tapping trials (lengths `[2, 2, 3, 3, 4, 4, 5, 5, 6, 6]`) on a 3×3 styled-block grid (`grid_size: 9`), `highlight_ms: 650`, `inter_step_gap_ms: 250`, Set A (`set_a_seed: 419`) on days `< 7` and Set B (`set_b_seed: 733`) on days `>= 7`.

- [ ] **Span & trial pacing:** Validate sequence lengths `2..6`, `highlight_ms` (650 ms), and `inter_step_gap_ms` (250 ms) across ages 5–12 (especially 5–7-year-olds).
- [ ] **Visual presentation & reduced motion:** Review block colors, highlight contrast in Calm mode and default mode, and static highlight transitions when Reduced motion is enabled.
- [ ] **Localization:** Confirm English, Urdu RTL, and Roman Urdu LTR instructions ("Watch the pattern", "Now tap the same blocks in order") are clear and child-friendly.

## Publishing an Approved Version Safely

1. Keep existing bundled and published manifests available to pinned assignments and runs. Ship and verify any new client assets before referencing them.
2. Use **Content review** to create a version. Check all three locales and the assets against the actual client bundle. Readiness flags check metadata. Human review is still required for language quality, timing and cultural suitability.
3. After sign-off, approve with a note and confirm publication. Check the latest and pinned catalog responses, new practice and offline resumption. See [Admin workflow](admin-workflow.md).
