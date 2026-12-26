# Security and KVKK Notes (BookSwap — P3)

**Project:** BookSwap (`bookswap-cfbb3`, Flutter + Firebase)  
**Author:** Kübra Ercan  
**Date:** 2026-12-26

## 1. Access Control & Firestore Security Rules
- **Textbook listings (`/books/{bookId}`):** Signed-in users can read listings and create their own (`ownerId == request.auth.uid`). Updates and deletes are restricted to the owner. Owners cannot transfer ownership by changing `ownerId`. Marking a listing as sold (`sold: true`, `soldAt: request.time`) is one-way and cannot be undone or repeated; new listings cannot set `sold` or `soldAt` on creation.
- **User profiles (`/users/{userId}`):** Restricted to the authenticated owner (`request.auth.uid == userId`).
- **Chats & messages (`/chats/{chatId}`, `/messages/{messageId}`):** Accessible only to the buyer and seller listed in `participants`. Messages cannot be updated or deleted, and batch writes enforce that `lastMessage` and `updatedAt` stay consistent with each created message via `getAfter()`.

## 2. App Check, API Keys & Release Signing
- **Firebase App Check:** Protects Firebase AI Logic (Gemini) requests. The debug provider is used temporarily during development until Play Store rollout.
- **External APIs:** `lookupBook` uses Open Library instead of keyless Google Books queries, avoiding embedded privileged API keys in the client app.
- **Release Signing:** The release keystore and `android/key.properties` stay local and are excluded from Git. No signing keys or Firebase secret files are stored in GitHub Actions Secrets.

## 3. KVKK & Data Minimization
- **Data Minimization:** Only data required for authentication, textbook listings, and buyer-seller messaging is stored.
- **Retention & Deletion:** Account/listing deletion flows should be defined before public release. FCM device tokens (to be added by Osman) should be cleared on sign-out or token refresh and stored under owner-protected paths.
- **Third-Party Processors:** Firebase/Google Cloud (Auth, Firestore, AI Logic) and Open Library usage are documented clearly for transparency.