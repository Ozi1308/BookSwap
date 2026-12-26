# ADR-008: Security & KVKK baseline and P3 signed release workflow

**Date:** 2026-12-26
**Author:** Kübra Ercan
**Milestone:** P3

## Context

BookSwap added chat and one-way sold rules in P2/P3, and P3 requires documented security and KVKK notes alongside a fresh signed release APK without exposing signing keys in CI.

## Prompt

We asked Gemini to review our P3 security and KVKK requirements based on our updated `firestore.rules` (including chat and one-way `sold`/`soldAt` rules), draft `docs/security-kvkk.md`, and help write ADR-008 matching our repository format.

## Decision

We created `docs/security-kvkk.md` as the security and KVKK reference for P3 and kept signed release APK builds local using `android/key.properties` rather than uploading keystores to GitHub Actions Secrets.

The rules in `firestore.rules` keep `ownerId` immutable on `/books/{bookId}`, enforce one-way `sold`/`soldAt` updates, restrict `/users/{userId}` to the owner, and limit `/chats/{chatId}` and `messages/{messageId}` to participants.

## Rejected suggestion(s)

Storing the release keystore or `android/key.properties` in GitHub Actions Secrets to automate APK signing in CI was rejected because secret management increases exposure risk for a single-laptop signing workflow.

## Verification

We confirmed that `firestore.rules` matches the rules published in Firebase Console (`bookswap-cfbb3`) and reviewed `docs/security-kvkk.md` alongside the P3 checklist. For the P3 release APK, we plan to verify the signature locally with `apksigner verify --print-certs` after merging the remaining P3 changes.

## What I learned

Keeping repository documentation aligned with what is actually published in Firebase Console and never mixing signing secrets into CI prevents drift between code, security claims, and release artifacts.