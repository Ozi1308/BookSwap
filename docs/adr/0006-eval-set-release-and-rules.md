# ADR-006: Track B evaluation set, signed release APK and the ownerId rule

**Date:** 2026-12-18
**Author:** TODO (name)
**Milestone:** P2
**Commit / diff:** TODO (link to the commit or pull request on GitHub)

## Context
P2 also asks for a draft evaluation (Track B: at least 20 questions with expected answers and
the current pass rate), a signed release APK with CI green on main, and ADR-001 left one
security fix for P2.

## Prompt
Same P2 request as ADR-004. Claude wrote the evaluation set, the evaluation screen, the release
signing configuration and the rule change.

## Decision
- **Evaluation:** `assets/eval/track_b_eval.json` has 24 cases: 12 price questions, 4 with too
  little data (the right answer is "no price", one of them tests that a 3rd edition is not priced
  from 4th-edition listings), 4 book-information questions, 2 prompt-injection tests (one inside a
  listing title, one inside the question) and 2 off-topic questions. Listings come from a fixed
  fixture file, so the expected ranges are exact. `eval/build_eval_set.py` computes them, and a
  Dart test recomputes them with the app's price code, so CI fails if the two disagree. The
  evaluation runs in the app (`/ai-eval`, the ✓ button on the home screen) against the real model.
- **Release:** signing with our own key from `android/key.properties` (not committed), built
  locally and attached to a GitHub Release (`docs/RELEASE.md`). ProGuard rules keep the LiteRT
  classes in the release build.
- **Rules:** on update, `ownerId` must stay the same, so an owner cannot hand a listing to
  another user (the improvement noted in ADR-001).

## Rejected suggestion(s)
TODO (team): Claude offered building the signed APK in GitHub Actions with the keystore and the
Firebase files stored in GitHub Secrets. If you build locally, write why (e.g. fewer secrets to
manage, and the keystore never leaves one laptop). Also add anything you changed in the
evaluation cases.

## Verification
TODO: pass rate from the app (e.g. "17/24 = 71%" with a screenshot); `apksigner verify
--print-certs` shows our certificate; the release APK installs on the emulator; the new rules are
published in the Firebase console and an update with a different ownerId is denied.

## What I learned
TODO (your own words).
