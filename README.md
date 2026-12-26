# BookSwap

COMP 205 term project – BookSwap: second-hand textbooks with an AI price guide.

## Features (P1)
- Authentication flow with Firebase Auth (`login_screen.dart`)
- Textbook listings feed (`home_screen.dart`) backed by Cloud Firestore (`/books`)
- Create textbook listing form (`add_book_screen.dart`)
- Book details view (`book_detail_screen.dart`)
- Navigation with `go_router` and state management with `Provider`

## Features (P2: AI progress)
- **Track B (deep, runs in the app):** on "List a Textbook", a cover photo is read by Gemini
  (structured JSON) and fills title/author/edition; "Suggest a price (AI)" runs a tool-calling
  agent with `lookupBook` (Open Library) and `searchSimilarListings` (BookSwap listings). The price
  range is computed by our code (`lib/ai/price_rules.dart`); without Gemini, an offline mock gives
  the same range (`lib/ai/mock_price_assistant.dart`).
- **Track A (deep, pipeline ready):** on-device condition classifier (`lib/ai/condition_classifier.dart`)
  and training/evaluation script (`ml/track_a/`). Waiting for the photo dataset.
- **Evaluation:** 24 Track B cases in `assets/eval/track_b_eval.json`; run them in the app with the
  ✓ button on the home screen (`/ai-eval`).
- **Release:** signed APK, see `docs/RELEASE.md`.

## Features (chat)
- "Message seller" on the book details page, a "My chats" list (home screen) and a chat screen
  (`lib/chat/`, `chat_provider.dart`, `my_chats_screen.dart`, `chat_screen.dart`). Only the buyer
  and the seller can read a chat, and chat messages are never sent to Gemini.
- **Publish the rules first:** chat works only after `firestore.rules` is published in the Firebase
  console.
- **Privacy (KVKK):** the app cannot delete chats. The team handles deletion requests by hand in the
  Firebase console: delete the `chats/{chatId}` document **and** its `messages` subcollection.
  Firestore's offline cache may keep chats on the device after sign-out.

## Features (search and sold listings)
- **Search:** the box on the home screen filters the listings by title or author while typing
  (`lib/books/listing_logic.dart`).
- **Mark as sold:** the owner can mark a listing as sold on the book details page. It sets `sold` and
  `soldAt`, shows a "Sold" label and hides "Message seller". It cannot be undone in the app.
- **Publish the rules first:** `firestore.rules` now checks `sold` and `soldAt`, so publish it in the
  Firebase console.

## AI tracks
Our team has 4 members, so both tracks are deep (see `docs/data_plan.md`):
- **Deep track A (own model):** condition classifier (Like New / Good / Fair) from photos of the book, running on the phone.
- **Deep track B (generative AI):** book recognition from a cover photo (structured JSON), plus a price suggestion agent with two tools: book lookup and search of similar listings.

## AI Decision Records (ADRs)
- [ADR-001: Keep the deployed Firestore security rules in the repository](docs/adr/0001-firestore-security-rules.md)
- [ADR-002: Choose two deep AI tracks and write the data plan](docs/adr/0002-ai-tracks-and-data-plan.md)
- [ADR-003: Remove the old architecture ADRs](docs/adr/0003-remove-old-adrs.md)
- [ADR-004: Track B price agent with Firebase AI Logic](docs/adr/0004-track-b-price-agent.md)
- [ADR-005: Track A pipeline and on-device inference](docs/adr/0005-track-a-condition-classifier.md)
- [ADR-006: Evaluation set, signed release APK and the ownerId rule](docs/adr/0006-eval-set-release-and-rules.md)
- [ADR-007: Buyer-seller chat, built with a sub-agent workflow](docs/adr/0007-chat-with-sub-agent-workflow.md)

## Team Members
- Osman Büyükpoyraz
- Kübra Ercan
- Zeynep Yalçın
- Elif Sena Yiğit

## Running Locally
1. Install dependencies: `flutter pub get`
2. Configure Firebase (`lib/firebase_options.dart`)
3. In the Firebase console, open **AI Logic** and enable the **Gemini Developer API** (free).
4. Run the app: `flutter run`
5. Tests: `flutter analyze` and `flutter test`