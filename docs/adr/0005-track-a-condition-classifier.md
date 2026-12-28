# ADR-005: Build the Track A pipeline and on-device inference already in P2

**Date:** 2026-12-18
**Author:** Elif Sena Yiğit
**Milestone:** P2
**Commit / diff:** [5b6fb68](https://github.com/Ozi1308/BookSwap/commit/5b6fb6864d390875163b70ddf52ecd6926ec997b) (evaluation set), [7b0e35d](https://github.com/Ozi1308/BookSwap/commit/7b0e35dc54c0582723a8da7b130d6cae4ca7ea4f) (training script), [72c7576](https://github.com/Ozi1308/BookSwap/commit/72c7576551a30dadc7f046991f88ffdebeb34ffe) (on-device classifier)

## Context
We are a team of four, so both AI tracks must be deep. Track A is our own condition classifier
(Like New / Good / Fair) from book photos. In P2 at least one deep track must run in the app;
for the other one the report describes its status and plan. Our photo dataset is not collected yet.

## Prompt
We asked Claude to build P2. Claude asked which deep track should run in the app in P2, and
recommended Track B, with Track A as a plan in the report.

## Decision
We want both tracks in the app, so Track A is built now, ready for the data:
- `ml/track_a/train_condition_classifier.py`: MobileNetV2 (ImageNet, frozen) with a trained
  softmax head; most-frequent-class baseline; grouped 5-fold cross-validation **by book**;
  **5 random seeds** (the brief asks for at least 5 for deep learning); macro-F1 and accuracy
  as mean ± 95% CI (t-interval) and a 1000× bootstrap over books; export to TFLite with a check
  that TFLite and Keras give the same predictions.
- `lib/ai/condition_classifier.dart`: runs the TFLite model on the phone with `flutter_litert` (LiteRT)
  and pre-fills the Condition field; the seller can change it. Without the model file the app
  keeps working and says that the model is not in this build yet.
- `ml/track_a/MODEL_CARD.md` draft.

## Rejected suggestion(s)
Claude's question proposed running only Track B in the app for P2 and describing Track A as a plan
in the report. We rejected this: the brief requires both tracks deep for a team of four, and
building the pipeline now leaves the remaining time for collecting and labelling photos, which is
the slow part.

## Verification
The script ran end to end on synthetic random images (`--synthetic --no-pretrained`): grouped
folds never share a book (an `assert` checks this), results files are written, and the TFLite
file agreed with the Keras model on 20/20 images. As expected for random images, the model scored
the same as the baseline, so these numbers are not results.

The app builds and runs with the classifier code but without a model file: the listing form
opens and works normally (checked on the Android emulator on 23 December, Zeynep Yalçın). Photo collection is planned across all four team members,
aiming for ~55-60 unique books (10–15 per class: Like New, Good, Fair) from personal shelves and campus, 
with 3–4 photos per book (~200-240 labeled images) under agreed labeling criteria by January 3, 2027, and the real results will be added after training.
 
## What I learned
Splitting by book prevents data leakage: if photos of the same book appeared in both train and test sets, the model would recognize
the book itself rather than its condition and fail on unseen listings. Grouped 5-fold cross-validation ensures every test book 
is completely new to the model. Running 5 random seeds is also necessary because neural network training has inherent randomness;
reporting the mean ± 95% CI (and bootstrap) across seeds shows whether the performance is stable rather than a lucky run.
Finally, checking TFLite parity against Keras (20/20) helps catch silent conversion issues before on-device inference, 
while the baseline gives a clear reference to confirm the model is actually learning.
