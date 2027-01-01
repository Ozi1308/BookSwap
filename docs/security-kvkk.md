# Security and KVKK Notes (BookSwap — P3)

**Project:** BookSwap (`bookswap-cfbb3`, Flutter + Firebase)  
**Author:** Kübra Ercan  
**Date:** 2026-12-31 (drafted 2026-12-26)

## 1. Who can access what (Firestore rules)
- **Listings (`/books`):** Signed-in users can read all listings. A user can create a listing only in their own name, and only the owner can update or delete it. The owner ID cannot be changed. "Sold" can be set only once and cannot be undone.
- **User profiles (`/users`):** Each user can access only their own document.
- **Chats and messages:** Only the buyer and the seller of a chat can access it. Messages cannot be edited or deleted.

## 2. Keys and app protection
- **App Check:** Only requests with a valid App Check token can use Gemini. We use the debug provider until the app is on Google Play. The release APK contains a debug token that could be extracted, so we will delete it after grading.
- **No secret keys in Git:** Firebase config files, `.env`, `key.properties` and the keystore are not committed. The APK is signed locally.
- **Book lookup:** Open Library needs no API key.

## 3. Personal data (KVKK)
- **What we store:** account data, listings, chat messages and notification tokens.
- **Seller email (`ownerEmail`):** It is stored on listings, so other signed-in users can read it. This is a known limitation; it should be removed before a public release.
- **Data sent to Gemini:** A cover photo chosen by the user is sent to Google Gemini to read the title, author and edition. The price agent receives only title, edition, condition and price.
- **Condition photos:** In the app, Track A photos are not sent to generative AI services and the condition model runs on the phone. Raw photos are not committed to Git (during offline v3 curation, 10 photos of 3 books were reviewed in an AI chat; see `ml/track_a/MODEL_CARD.md`).
- **Notifications:** The app asks for permission and stores the token in `users/{uid}.fcmTokens`. It is removed on sign-out. No server sends notifications yet.
- **Third parties:** Google Firebase (Auth, Firestore, AI Logic, FCM) and Open Library.
- **Before a public release:** privacy notice and consent (including data processed outside Turkey), and account and data deletion.