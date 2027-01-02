# ADR-009: Push notifications for new chat messages (FCM)

**Date:** 2027-01-02
**Author:** Osman Büyükpoyraz
**Milestone:** P3
**Commit / diff:** [pull request #6](https://github.com/Ozi1308/BookSwap/pull/6): [acbfcb1](https://github.com/Ozi1308/BookSwap/commit/acbfcb1450d92d71bd4f0f6a57cc2e6167466293) (packages), [3bc47aa](https://github.com/Ozi1308/BookSwap/commit/3bc47aadb34287855572df30164f692afc3ab458) (push service and token store), [4b3d74f](https://github.com/Ozi1308/BookSwap/commit/4b3d74fad6c2c56b39addb216fca8fa31bf32538) (token registration), [f590138](https://github.com/Ozi1308/BookSwap/commit/f59013873d47b7ba13b74fa4367c29ed876ecaad) (message bar and open the chat on tap), [29d40ea](https://github.com/Ozi1308/BookSwap/commit/29d40ea9cc366f0295f81aa62c9db7f79c50c26f) (connected to the app), [b76e47e](https://github.com/Ozi1308/BookSwap/commit/b76e47e2894c2821506446ce3a51c754c7fede41) (remove the token before sign-out), [9b9106b](https://github.com/Ozi1308/BookSwap/commit/9b9106b1ea39ccf3383118defdde2b7fa416ccf2) (unit tests), [81ab857](https://github.com/Ozi1308/BookSwap/commit/81ab857d18bf003677b65e3c53d98d2ffbd71706) (integration test), [9ec9d1b](https://github.com/Ozi1308/BookSwap/commit/9ec9d1b650397555727c396901ec49489534ec57) (CI job)

## Context
After the chat feature (ADR-007), a seller saw a new message only after opening the app. P3 asks
for push notifications with Firebase Cloud Messaging (FCM) and at least one integration test in CI.

## Prompt
In Claude Code I asked for the app side of push notifications for new chat messages: ask for
permission, save the device token of the signed-in user, show a message while the app is open, open
the right chat when a notification is tapped, and remove the token at sign-out. I also asked for
unit tests and our first integration test, running in CI. (This is a summary, not the exact text.)

## Decision
- **Token:** after sign-in the app asks for notification permission and saves the device token in
  `users/{uid}.fcmTokens`. Our Firestore rules already let only the owner read and write this
  document, so the rules did not change.
- **Sign-out:** the token is removed before signing out, because the rules refuse the write
  afterwards. The next user of the same phone does not get the old user's notifications.
- **Receiving:** while the app is open, a message bar with "Open" is shown, except when that chat is
  already open. Tapping a notification opens the chat given in the data field `chatId`.
- **Testing:** FCM is behind the `PushService` interface, so the tests use fakes and need no
  Firebase.
- **No server:** nothing sends notifications automatically when a message is written. A test
  notification is sent by hand from the Firebase console. This is a known limit.

## Rejected suggestion(s)
- **Sending the notification automatically for every new message.** In the chat session
  (`docs/transcripts/2026-12-26-chat-subagents.txt`) the AI suggested a sender that is triggered
  when a `messages/{messageId}` document is created. We did not build it for P3, because it needs
  server code that our project does not have, and sending from the Firebase console is enough for
  this milestone.

## Verification
- CI on pull request #6: `flutter analyze`, the unit tests and the integration test passed.
- Unit tests (8 new): token saved after sign-in, refused permission, changed token, sign-out, failed
  write, and a second user on the same phone.
- Integration test on an Android emulator (2 tests, with fakes): the seller gets a push, opens the
  chat and answers; a tapped notification opens the chat and sign-out removes the token.
- A test notification sent from the Firebase console arrived on a phone.

## What I learned
I learned that receiving a notification and sending it are two separate parts: the app can be ready
to receive, but something still has to send the message. I also learned that the order matters at
sign-out. The token must be removed first, because after sign-out the security rules do not allow
the write.
