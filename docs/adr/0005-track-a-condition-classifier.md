# ADR-005: Build the Track A pipeline and on-device inference already in P2

**Date:** 2026-12-18
**Author:** TODO (name)
**Milestone:** P2
**Commit / diff:** TODO (link to the commit or pull request on GitHub)

## Context
We are a team of four, so both AI tracks must be deep. Track A is our own condition classifier
(Like New / Good / Fair) from book photos. In P2 at least one deep track must run in the app;
for the other one the report describes its status and plan. Our photo dataset is not collected yet.

## Prompt
We asked Claude to build P2. Claude asked which deep track should run in the app in P2.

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
the same as the baseline, so these numbers are not results. TODO: real results after collecting photos.

## What I learned
TODO (your own words, e.g. why the split is by book and why several seeds are needed).
