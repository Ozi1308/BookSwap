# Model card: BookSwap condition classifier (Track A v3)

| | |
|---|---|
| Task | Predict the condition of a used textbook from a photo: `Like New`, `Good` or `Fair` |
| Model | MobileNetV2 (ImageNet weights, frozen) + trained dropout/softmax head; TFLite, on-device (`assets/models/condition_classifier.tflite`, `2,562,176` bytes, SHA-256 `bc4e87d9c8c382e21a4c31b0cbc65df4b7eeb9b558631e07f92b17eac70be93b`, replacing v2 commit [f11aede](https://github.com/Ozi1308/BookSwap/commit/f11aede280e6b4b83f6b51cd379eead4bb6b3767)) |
| Input | One RGB photo, resized to 224x224; the model rescales pixels itself |
| Output | Probabilities for `Like New` / `Good` / `Fair`; the seller can always change the value |
| Training data | Photos of the team's and friends' textbooks (with consent). Size: **239 photos of 60 unique books** (`Like New`: 19 books / 75 photos, `31.4%`; `Good`: 26 books / 104 photos, `43.5%`; `Fair`: 15 books / 60 photos, `25.1%`, from seed-0 OOF totals) |
| Labels | `Like New`: no visible marks. `Good`: light wear, no writing. `Fair`: writing/highlighting or damaged cover. Inter-labeller agreement was not quantified numerically in v2 or v3 (`osman_01`–`osman_15` used teammate-proposed labels, with 3 borderline cases noted) |
| Evaluation | Grouped 5-fold CV by book, 5 random seeds (`0`-`4`), macro-F1 and accuracy, mean ± 95% CI (t-interval over 25 fold scores) and 1000x bootstrap over books |
| Baseline | Most-frequent-class baseline: Macro-F1 `0.201 [0.194, 0.209]` (book bootstrap `[0.160, 0.241]`), Accuracy `0.435 [0.411, 0.459]` |
| Results (v3) | Macro-F1 **`0.484 [0.453, 0.515]`** (book bootstrap `[0.418, 0.588]`), Accuracy **`0.501 [0.471, 0.530]`**. Seed-0 confusion matrix (`Like New`, `Good`, `Fair`; rows = true, cols = pred): `[[33, 23, 19], [29, 62, 13], [9, 21, 30]]` (`125/239` correct, `52.3%`). Class recall: `Like New` `33/75` (`44.0%`), `Good` `62/104` (`59.6%`), `Fair` `30/60` (`50.0%`) |
| On-device check | The previous v2 artifact (`f847a554…`) was smoke-tested on Pixel 7 Android emulator (Android 14 / API 34) via `flutter_litert` `4.5.0`: `isReady: true`, `loadError: null`, `prediction: Good (83.4%)`, probabilities `{Like New: 0.1619, Good: 0.8343, Fair: 0.0038}` (see ADR-005; Firebase plugin temporarily bypassed for the Firebase-free test run and restored). The v3 artifact (`bc4e87d9…`) keeps the identical byte size (`2,562,176`) and `labels.txt` order and has not yet been re-run through the emulator smoke test |
| Intended use | A suggestion in the listing form, to save the seller time |
| Not for | Deciding prices alone, or judging books from other sources (shop photos) |
| Known limits | Small, mildly imbalanced dataset (60 books; `Good` is `43.5%` of photos); photos taken by the team (similar lighting and backgrounds); writing inside the book may not be visible on the chosen pages; in seed 0 (`114` errors), `Like New` ↔ `Good` is `52/114` (`45.6%`), `Good` ↔ `Fair` is `34/114` (`29.8%`), and extreme `Like New` ↔ `Fair` errors are `28/114` (`24.6%`); `Fair` recall dropped from `60.4%` (v2) to `50.0%` (v3); inter-labeller agreement not quantified numerically |
| Privacy | No people in photos; names covered/excluded per team guideline; EXIF removed before training; raw photos are not committed to git. Note: during v3 dataset curation, 10 photos of 3 books (`osman_11`, `osman_12`, `osman_13`) were shared in an AI chat for condition review; the remaining photos were not sent to AI chat services |

## Results table (`ml/track_a/results/results.md`)

| Model | Macro-F1 (mean, 95% CI) | Accuracy (mean, 95% CI) |
|---|---|---|
| baseline | 0.201 [0.194, 0.209] | 0.435 [0.411, 0.459] |
| model | 0.484 [0.453, 0.515] | 0.501 [0.471, 0.530] |

239 photos of 60 books; grouped 5-fold CV by book; 5 seeds; CI = t-interval over 25 fold scores.

## Version history

| Version | Books / Photos | Class split (photos) | Baseline Macro-F1 / Acc | Model Macro-F1 (95% t-CI) | Model Accuracy (95% t-CI) |
|---|---|---|---|---|---|
| v2 (`f847a554…`) | 45 / 179 | LN 63, G 68, F 48 | 0.181 / 0.374 | 0.468 [0.422, 0.515] | 0.472 [0.427, 0.517] |
| v3 (`bc4e87d9…`) | 60 / 239 | LN 75, G 104, F 60 | 0.201 / 0.435 | 0.484 [0.453, 0.515] | 0.501 [0.471, 0.530] |

Compared with v2, Macro-F1 rose slightly and its 95% t-CI narrowed (`0.093` → `0.062`), though the intervals still overlap. Because 9 of the 15 added books were labeled `Good`, the majority-class baseline accuracy rose from `0.374` to `0.435`, accounting for most of the raw accuracy gain.
