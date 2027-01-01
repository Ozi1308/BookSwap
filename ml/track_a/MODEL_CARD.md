# Model card: BookSwap condition classifier (Track A v2)

| | |
|---|---|
| Task | Predict the condition of a used textbook from a photo: `Like New`, `Good` or `Fair` |
| Model | MobileNetV2 (ImageNet weights, frozen) + trained dropout/softmax head; TFLite, on-device (`assets/models/condition_classifier.tflite`, `2,562,176` bytes, SHA-256 `f847a5540c4dc9895b5e5ca629b6dae60952a6b8d49562a69a4e51c53a4ff18e`, commit [f11aede](https://github.com/Ozi1308/BookSwap/commit/f11aede280e6b4b83f6b51cd379eead4bb6b3767)) |
| Input | One RGB photo, resized to 224x224; the model rescales pixels itself |
| Output | Probabilities for `Like New` / `Good` / `Fair`; the seller can always change the value |
| Training data | Photos of the team's and friends' textbooks (with consent). Size: **179 photos of 45 unique books** (`Like New`: 63, `Good`: 68, `Fair`: 48 photos from seed-0 OOF totals) |
| Labels | `Like New`: no visible marks. `Good`: light wear, no writing. `Fair`: writing/highlighting or damaged cover. Inter-labeller agreement was not quantified numerically in v2 |
| Evaluation | Grouped 5-fold CV by book, 5 random seeds (`0`-`4`), macro-F1 and accuracy, mean ± 95% CI (t-interval over 25 fold scores) and 1000x bootstrap over books |
| Baseline | Most-frequent-class baseline: Macro-F1 `0.181 [0.172, 0.190]` (book bootstrap `[0.131, 0.232]`), Accuracy `0.374 [0.349, 0.400]` |
| Results (v2) | Macro-F1 **`0.468 [0.422, 0.515]`** (book bootstrap `[0.389, 0.561]`), Accuracy **`0.472 [0.427, 0.517]`**. Seed-0 confusion matrix (`Like New`, `Good`, `Fair`; rows = true, cols = pred): `[[23, 30, 10], [23, 33, 12], [9, 10, 29]]` (`85/179` correct, `47.5%`). Class recall: `Like New` `23/63` (`36.5%`), `Good` `33/68` (`48.5%`), `Fair` `29/48` (`60.4%`) |
| On-device check | Smoke-tested on Pixel 7 Android emulator (Android 14 / API 34) via `flutter_litert` `4.5.0`: `isReady: true`, `loadError: null`, `prediction: Good (83.4%)`, probabilities `{Like New: 0.1619, Good: 0.8343, Fair: 0.0038}` (see ADR-005; Firebase plugin temporarily bypassed for the Firebase-free test run and restored) |
| Intended use | A suggestion in the listing form, to save the seller time |
| Not for | Deciding prices alone, or judging books from other sources (shop photos) |
| Known limits | Small dataset (45 books); photos taken by the team (similar lighting and backgrounds); writing inside the book may not be visible on the chosen pages; `53/94` (`56.4%`) of seed-0 errors fall between `Like New` and `Good` (subjective wear boundary); inter-labeller agreement not quantified numerically |
| Privacy | No people in photos; names covered; EXIF removed; photos not in git and never sent to AI services |

## Results table (`ml/track_a/results/results.md`)

| Model | Macro-F1 (mean, 95% CI) | Accuracy (mean, 95% CI) |
|---|---|---|
| baseline | 0.181 [0.172, 0.190] | 0.374 [0.349, 0.400] |
| model | 0.468 [0.422, 0.515] | 0.472 [0.427, 0.517] |

179 photos of 45 books; grouped 5-fold CV by book; 5 seeds; CI = t-interval over 25 fold scores.
