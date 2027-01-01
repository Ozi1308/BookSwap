# ADR-005: Build the Track A pipeline and on-device inference in P2, updated with v2 and v3 results

**Date:** 2026-12-18 (updated 2027-01-01)
**Author:** Elif Sena Yiğit
**Milestone:** P2 (updated with Track A v2 and v3 in P3)
**Commit / diff:** [5b6fb68](https://github.com/Ozi1308/BookSwap/commit/5b6fb6864d390875163b70ddf52ecd6926ec997b) (evaluation set), [7b0e35d](https://github.com/Ozi1308/BookSwap/commit/7b0e35dc54c0582723a8da7b130d6cae4ca7ea4f) (training script), [72c7576](https://github.com/Ozi1308/BookSwap/commit/72c7576551a30dadc7f046991f88ffdebeb34ffe) (on-device classifier), [f11aede](https://github.com/Ozi1308/BookSwap/commit/f11aede280e6b4b83f6b51cd379eead4bb6b3767) (v2 model and results); v3 model and results committed with this update

## Context
We are a team of four, so both AI tracks must be deep. Track A is our own book condition classifier
(`Like New` / `Good` / `Fair`) from book photos. In P2 at least one deep track had to run in the app,
while the other could remain a plan in the report until the real photo dataset was collected.

## Prompt
We asked Claude to build P2. Claude asked which deep track should run in the app in P2 and
recommended Track B, leaving Track A as a plan in the report.

## Decision
We chose to implement both tracks in the app, so the Track A pipeline and on-device wrapper were
built in P2 and iteratively populated with real datasets (`v2`, then `v3`):
- `ml/track_a/train_condition_classifier.py`: frozen MobileNetV2 (ImageNet) with a trained softmax
  head; most-frequent-class baseline; grouped 5-fold cross-validation **by book**; **5 random seeds**
  (`0`–`4`); macro-F1 and accuracy reported as mean ± 95% CI (t-interval over 25 fold scores) plus a
  1000× bootstrap CI over books for macro-F1; TFLite export with a Keras-vs-TFLite parity check.
- `lib/ai/condition_classifier.dart`: runs `assets/models/condition_classifier.tflite` on-device via
  `flutter_litert` (`4.5.0`) and pre-fills the Condition field while letting the seller override it.
  When the model asset is absent, the app keeps working and informs the user that the model is not
  bundled in the build yet.
- `ml/track_a/MODEL_CARD.md` draft (created in P2 and updated alongside model revisions).

## Rejected suggestion(s)
Claude's question proposed running only Track B in the app for P2 and describing Track A as a plan.
We rejected this because the brief requires both tracks to be deep for a team of four, and building
the pipeline early kept the remaining time focused on collecting and labeling photos.

## Verification

### 1. P2 Pipeline and Fallback Checks (Before Real Data)
- **Synthetic end-to-end run (`--synthetic --no-pretrained`):** grouped folds never shared a book
  (verified via `assert`), result artifacts were written, and the exported TFLite file matched the
  Keras model on 20/20 images. As expected on random images, the model matched the baseline.
- **No-model app check (2026-12-23, Zeynep Yalçın):** the listing form built, opened, and worked
  normally on the Android emulator without a bundled model file.

### 2. Track A v2 Training and Evaluation Results (2027-01-01, 45 books)
We initially trained v2 with **45 unique books (179 photos)**: `Like New` 16 (63 photos), `Good` 17
(68 photos), `Fair` 12 (48 photos), under grouped 5-fold cross-validation by book across 5 seeds
(`0`–`4`). The exported files were committed in
[f11aede](https://github.com/Ozi1308/BookSwap/commit/f11aede280e6b4b83f6b51cd379eead4bb6b3767)
(`assets/models/condition_classifier.tflite`, `2,562,176` bytes,
SHA-256 `f847a5540c4dc9895b5e5ca629b6dae60952a6b8d49562a69a4e51c53a4ff18e`).

| Model | Macro-F1 (mean, 95% t-CI) | Macro-F1 (95% book bootstrap CI) | Accuracy (mean, 95% t-CI) |
|---|---|---|---|
| baseline | 0.181 [0.172, 0.190] | [0.131, 0.232] | 0.374 [0.349, 0.400] |
| model (v2) | 0.468 [0.422, 0.515] | [0.389, 0.561] | 0.472 [0.427, 0.517] |

- **Seed 0 confusion matrix** (`Like New`, `Good`, `Fair`; rows = true, columns = predicted):
  `[[23, 30, 10], [23, 33, 12], [9, 10, 29]]` (`85/179` correct, `47.5%`).
- **Class recall and error pattern (seed 0):** `Like New` recall `23/63` (`36.5%`), `Good` recall
  `33/68` (`48.5%`), and `Fair` recall `29/48` (`60.4%`). Confusions between `Like New` and `Good`
  accounted for `53/94` (`56.4%`) of all errors.

### 3. Track A v3 Training and Evaluation Results (2027-01-01, 60 books)
Adding 15 teammate-contributed books (`osman_01`–`osman_15`, 4 photos each, EXIF removed, no
SHA-256 duplicates against v2) brought the dataset to **60 unique books (239 photos)**, meeting the
P2 target of ~55–60 books (~200–240 photos): `Like New` 19 (75 photos, `31.4%`), `Good` 26
(104 photos, `43.5%`), `Fair` 15 (60 photos, `25.1%`). Evaluated with the same grouped 5-fold CV by
book across 5 seeds (`0`–`4`). Exported artifact: `assets/models/condition_classifier.tflite`
(`2,562,176` bytes, SHA-256 `bc4e87d9c8c382e21a4c31b0cbc65df4b7eeb9b558631e07f92b17eac70be93b`),
`assets/models/labels.txt` (`Like New`, `Good`, `Fair`).

| Model | Macro-F1 (mean, 95% t-CI) | Macro-F1 (95% book bootstrap CI) | Accuracy (mean, 95% t-CI) |
|---|---|---|---|
| baseline | 0.201 [0.194, 0.209] | [0.160, 0.241] | 0.435 [0.411, 0.459] |
| model (v3) | 0.484 [0.453, 0.515] | [0.418, 0.588] | 0.501 [0.471, 0.530] |

- **Seed 0 confusion matrix** (`Like New`, `Good`, `Fair`; rows = true, columns = predicted):
  `[[33, 23, 19], [29, 62, 13], [9, 21, 30]]` (`125/239` correct, `52.3%`).
- **Class recall and error pattern (seed 0):** `Like New` recall `33/75` (`44.0%`, up from
  `36.5%`), `Good` recall `62/104` (`59.6%`, up from `48.5%`), and `Fair` recall `30/60` (`50.0%`,
  down from `60.4%`). Of 114 total errors, `Like New` ↔ `Good` accounted for `52/114` (`45.6%`),
  `Good` ↔ `Fair` for `34/114` (`29.8%`), and `Like New` ↔ `Fair` for `28/114` (`24.6%`).
- **Interpretation vs. v2:** Macro-F1 improved modestly (`0.468` → `0.484`) and its 95% t-CI
  narrowed (`0.093` → `0.062`), though the v2 and v3 intervals still overlap. Because 9 of the 15
  added books were labeled `Good`, the majority-class share grew (`38.0%` → `43.5%` of photos),
  explaining most of the accuracy increase (`+0.029` model vs. `+0.061` baseline). The margin over
  the baseline held steady on Macro-F1 (`+0.287` → `+0.283`) and narrowed on accuracy
  (`+0.098` → `+0.066`).

### 4. On-Device Smoke Test (2027-01-01, v2 artifact)
Tested on the **Pixel 7 Android emulator (Android 14 / API 34)** with `flutter_litert` `4.5.0` using
the v2 artifact (`f847a554…`) and a temporary `lib/track_a_smoke_test.dart` entrypoint (deleted
after verification; the `com.google.gms.google-services` plugin line in
`android/app/build.gradle.kts` was temporarily commented out only during this Firebase-free smoke
run and restored afterward because `android/app/google-services.json` is not present locally):
- TensorFlow Lite runtime initialized cleanly (`Initialized TensorFlow Lite runtime.`).
- `isReady: true`, `loadError: null`.
- `prediction: Good (83.4%)`.
- `probabilities: {Like New: 0.1619, Good: 0.8343, Fair: 0.0038}`.

The v3 artifact (`bc4e87d9…`) keeps the identical byte size (`2,562,176`) and `labels.txt` order
and has not yet been re-run through the emulator smoke test.

## What I learned
- **Leakage prevention:** splitting by book ensures the model is evaluated on unseen listings rather
  than memorizing the same book across train and test folds.
- **Variance, uncertainty, and class balance:** running 5 random seeds and reporting both 95%
  t-intervals and book bootstrap CIs shows that expanding from 45 to 60 books narrowed the Macro-F1
  t-CI (`0.093` → `0.062`), while also revealing how adding mostly `Good` books inflates raw
  accuracy alongside the majority-class baseline (`0.374` → `0.435`).
- **Parity and baselines:** checking Keras-vs-TFLite parity catches silent conversion issues before
  mobile integration, and the most-frequent-class baseline confirms the v3 model learns meaningfully
  (`0.484` vs. `0.201` Macro-F1).
- **Label subjectivity and error shifts:** `Like New` ↔ `Good` remains the single largest confusion
  pair in seed 0 (`45.6%`), while `Fair` recall dipped (`60.4%` → `50.0%`) and extreme
  `Like New` ↔ `Fair` errors reached `24.6%`, underscoring the need for consistent labeling rules,
  more balanced `Fair` examples, and human-in-the-loop correction in the UI.
