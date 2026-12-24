# ADR-006: Track B evaluation set, signed release APK and the ownerId rule

**Date:** 2026-12-18
**Author:** Kübra Ercan
**Milestone:** P2
**Commit / diff:** [cad7b9e](https://github.com/Ozi1308/BookSwap/commit/cad7b9ec333423fad0d011f08735b5b9f80fdbd1) (ownerId rule), [881155c](https://github.com/Ozi1308/BookSwap/commit/881155c3a0d587e737ea015c381b6d91000f91b1) (release signing), [36660aa](https://github.com/Ozi1308/BookSwap/commit/36660aa59aa0298d9b0855d3799bc832bbb6c692) (CI)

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
Claude suggested building the signed release APK on GitHub Actions by storing our keystore and Firebase config files in GitHub Secrets. We rejected this and chose to build it locally instead, because managing secrets in CI adds extra risk and we wanted the signing key to stay on one laptop. We also replaced Claude's first lookupBook implementation, which used keyless Google Books queries, after our evaluation showed that Google Books gives 0 daily requests without an API key.

## Verification
**Evaluation (run in the app on the Android emulator, 23 December, Zeynep Yalçın):**

| Run | Pass rate | Finding |
| --- | --- | --- |
| 1 | 16 / 24 | 5 cases hit the Gemini free-tier rate limit (no answer), 3 real failures |
| 2 | 20 / 24 | All 4 book-information cases failed: Google Books gives keyless requests a daily quota of 0 |
| 3 | 24 / 24 | After switching `lookupBook` to Open Library |

All answers are in `eval/results_p2.json` ([0e655f9](https://github.com/Ozi1308/BookSwap/commit/0e655f98d274293aed8b687764c2528f1edc256c)).
Reading them shows two weak points the checks do not catch yet (p08: right price, wrong author;
b03: right author, odd explanation); they are in the P3 plan.

To make the evaluation run, two fixes were needed (Zeynep Yalçın):
- [49fba43](https://github.com/Ozi1308/BookSwap/commit/49fba434ad3249c5567c6d3a23c4acb922fae725): Firebase App Check. Since November 2026
  Firebase requires App Check for AI Logic; every Gemini request failed with "App Check token is
  invalid". We use the App Check debug provider until the app is on Google Play.
- [274244e](https://github.com/Ozi1308/BookSwap/commit/274244e82f3bc8c8e591855ba3d25a443a91f7d6): `lookupBook` uses Open Library instead
  of Google Books, which needs an API key that we do not want in the app.

CI is green on every P2 push. The new Firestore rules are published in the Firebase console (bookswap-cfbb3; screenshot attached in the report).

**Signed release APK (25 December, Zeynep Yalçın):** [BookSwap-p2.apk](https://github.com/Ozi1308/BookSwap/releases/tag/p2),
built locally with our key. `apksigner verify --print-certs` shows
`CN=BookSwap Team 07, OU=COMP 205, O=Abdullah Gul University, L=Kayseri, ST=Kayseri, C=TR`
(not the debug key). Installed on the Android emulator (API 37): sign-in, the listings feed and
the AI price helper work, and Gemini called both tools. The first build ran in offline mode
because the App Check debug token was passed incompletely; with the full registered token it worked.

## What I learned
I learned that updating `firestore.rules` in the repository is not enough on its own; we also have to publish the rules in the Firebase Console so the protection is actually active. I also saw that keeping the signing key local is simpler and safer than putting it in CI secrets, and that external API limits (like Google Books without a key) can break our evaluation tests even when the AI logic works fine.
