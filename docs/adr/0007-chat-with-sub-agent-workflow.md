# ADR-007: Buyer-seller chat, built with a sub-agent workflow

**Date:** 2026-12-26
**Author:** Zeynep Yalçın
**Milestone:** P3
**Commit / diff:** [pull request #4](https://github.com/Ozi1308/BookSwap/pull/4): [7a30ca8](https://github.com/Ozi1308/BookSwap/commit/7a30ca8f8549e87478ccfe0cc0b6720860412813) (models and validation), [e2f9436](https://github.com/Ozi1308/BookSwap/commit/e2f94365107f278fa63b98782738a4f40f752af6) (security rules), [b14db04](https://github.com/Ozi1308/BookSwap/commit/b14db04612b6eeaca0fe499f25a5e010c46a196c) (repository and provider), [6a37c32](https://github.com/Ozi1308/BookSwap/commit/6a37c32e003d0101b64cb315bae3afdaa52893b8) (screens and routes), [bf5e478](https://github.com/Ozi1308/BookSwap/commit/bf5e478938b3d1e288f2cb2e988aa4f74e7d2654) (Message seller button), [ebc6dd5](https://github.com/Ozi1308/BookSwap/commit/ebc6dd5274bbe7829c184bd6dcf0c4b215555aa5) (docs), [f65567a](https://github.com/Ozi1308/BookSwap/commit/f65567a0be66f321c357d9b8a8e3daa81256495c) (session transcript); sub-agents in [bceb9d5](https://github.com/Ozi1308/BookSwap/commit/bceb9d5e4eedbb0d51cd89abdfac8d88403116f6)

## Context
In P0 we planned that the buyer messages the seller to arrange a campus meeting; the chat was
still missing after P2. P3 asks that all planned features work, and that one feature is built with
a sub-agent workflow (planner, implementer, reviewer, tester) whose session is exported to
`docs/transcripts/`. A teammate will add push notifications for new messages, so the data model
had to be fixed first.

## Prompt
In Claude Code, with `AGENTS.md` and the four sub-agents in `.claude/agents/`, I asked:
"We want to add the planned chat feature to BookSwap: a buyer can message the seller of a listing,
and both can see their conversations. Follow the sub-agent workflow in AGENTS.md." I gave the data
model (`chats/{bookId_buyerId}` with `participants`, and a `messages` subcollection), the three
screens and the rules, and asked it to show the plan and wait for my approval, then run the
implementer, the reviewer and the tester, and not to commit. The full session is in
[`docs/transcripts/2026-12-26-chat-subagents.txt`](../transcripts/2026-12-26-chat-subagents.txt).

## Decision
- **Data model:** `chats/{bookId}_{buyerId}` (bookId, bookTitle, sellerId, buyerId, participants,
  lastMessage, updatedAt) and `chats/{chatId}/messages` (senderId, text, createdAt). One chat per
  buyer and listing; the fields are what a push notification needs.
- **Code:** pure Dart models and validation in `lib/chat/chat_logic.dart`, Firestore access in
  `lib/chat/chat_repository.dart`, state in `lib/providers/chat_provider.dart`, and the screens
  `my_chats_screen.dart` and `chat_screen.dart`. Widgets and providers are tested with fakes, so
  the tests need no Firebase.
- **Security rules:** only the two participants can read or write a chat and its messages; a
  message must have `senderId` equal to the signed-in user and 1 to 1000 characters; the seller and
  title must match the real listing; messages cannot be edited or deleted.
- **Privacy (KVKK):** chats show "Seller" or "Buyer" and the last 4 characters of the user id,
  never e-mail addresses; chat messages are never sent to Gemini. We accepted three decisions the
  planner proposed: no in-app chat deletion for now (deletion on request, by the team), chats may
  stay in the phone's Firestore cache after sign-out, and a participant could change
  `lastMessage` without sending a message (known gap).

## Rejected suggestion(s)
- **Turning off Windows Smart App Control.** `flutter test` could not run on my laptop because
  Windows blocks `flutter_tester.exe`, and turning the protection off was suggested. We rejected
  it, because Windows does not allow turning it back on without a reset. Instead the tests run in
  GitHub Actions on the pull request; the tester agent did not try to get around the block.
- **Testing the rules in the Firestore emulator before publishing.** The planner recommended it,
  but the repository has no emulator setup and adding one was out of scope for P3. We published the
  rules and tested them with real accounts instead (see Verification).

## Verification
- CI on pull request #4: `flutter analyze` found no issues; **96 tests passed** (16 before this
  feature); the evaluation-set check passed.
- The rules were published in the Firebase console on 26 December (Kübra Ercan).
- On the Android emulator with two accounts: the "Message seller" button is hidden on your own
  listing; the buyer sent a message, the seller saw it under "My chats" and replied, and the buyer
  saw the reply. Names show as "Seller M9M2" / "Buyer EnA2".

## What I learned
I learned that using different sub-agents makes the development process more organized because each agent has a different responsibility. I also learned that security rules are very important because they control who can access and modify the data. Planning and reviewing the work before implementation helps prevent mistakes and privacy problems.
