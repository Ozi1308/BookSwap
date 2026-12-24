# ADR-006: Track B evaluation set, signed release APK and the ownerId rule

**Date:** 2026-12-18
**Author:** Kübra Ercan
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
Claude suggested building the signed release APK on GitHub Actions by storing our keystore and Firebase config files in GitHub Secrets. We rejected this and chose to build it locally instead, because managing secrets in CI adds extra risk and we wanted the signing key to stay on one laptop. We also switched `lookupBook` to Open Library instead of keeping keyless Google Books queries, since Google Books gave 0 daily requests without an API key.

## Verification
The Track B evaluation passed 24/24 (100%) in `eval/results_p2.json` after switching `lookupBook` to Open Library. CI is green on `main`, and the updated Firestore rules (which stop an owner from changing `ownerId` on update) are published in the Firebase Console (`bookswap-cfbb3`). The signed release APK verification and link will be added as a comment by 2026-12-27.

## What I learned
I learned that updating `firestore.rules` in the repository is not enough on its own; we also have to publish the rules in the Firebase Console so the protection is actually active. I also saw that keeping the signing key local is simpler and safer than putting it in CI secrets, and that external API limits (like Google Books without a key) can break our evaluation tests even when the AI logic works fine.
