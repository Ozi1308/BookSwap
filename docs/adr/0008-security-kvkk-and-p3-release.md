# ADR-008: Security & KVKK baseline and P3 signed release workflow

**Date:** 2026-12-26
**Author:** Kübra Ercan
**Milestone:** P3
**Commit / diff:** [e58fa57](https://github.com/Ozi1308/BookSwap/commit/e58fa5786c5d274f284dd095f0aa4f7252fc2014)

## Context

BookSwap added chat and one-way sold rules in P2/P3, and P3 requires documented security and KVKK notes alongside a fresh signed release APK without exposing signing keys in CI.

## Prompt

We asked Gemini to review our P3 security and KVKK requirements based on our updated `firestore.rules` (including chat and one-way `sold`/`soldAt` rules), draft `docs/security-kvkk.md`, and help write ADR-008 matching our repository format.

## Decision

We created `docs/security-kvkk.md` as the security and KVKK reference for P3 and kept signed release APK builds local using `android/key.properties` rather than uploading keystores to GitHub Actions Secrets.

The rules in `firestore.rules` keep `ownerId` immutable on `/books/{bookId}`, enforce one-way `sold`/`soldAt` updates, restrict `/users/{userId}` to the owner, and limit `/chats/{chatId}` and `messages/{messageId}` to participants.

## Rejected suggestion(s)

Storing the release keystore or `android/key.properties` in GitHub Actions Secrets to automate APK signing in CI was rejected because secret management increases exposure risk for a single-laptop signing workflow.

Claude also suggested removing `ownerEmail` from listings because other signed-in users can read it. We did not do this in P3, because the app already uses this field and changing it just before the code freeze could break listings. We documented it as a known limitation.

## Verification

We confirmed that `firestore.rules` matches the rules published in Firebase Console (`bookswap-cfbb3`) and reviewed `docs/security-kvkk.md` alongside the P3 checklist. We built the P3 release APK and verified with `apksigner verify --print-certs` that it is signed with `CN=BookSwap Team 07`.

## What I learned

Keeping repository documentation aligned with what is actually published in Firebase Console and never mixing signing secrets into CI prevents drift between code, security claims, and release artifacts.