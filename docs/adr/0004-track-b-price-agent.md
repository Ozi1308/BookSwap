# ADR-004: Track B price agent with Firebase AI Logic, code-computed prices and an offline mock

**Date:** 2026-12-18
**Author:** Osman Büyükpoyraz
**Milestone:** P2
**Commit / diff:** [aada0e3](https://github.com/Ozi1308/BookSwap/commit/aada0e3d272732def97107ae2b4c1df9b82b6308) (price rules), [e4d64d3](https://github.com/Ozi1308/BookSwap/commit/e4d64d32ae39e54af3371efc26a816f04f1847a4) (tools), [72ae422](https://github.com/Ozi1308/BookSwap/commit/72ae42206f42915632f5cde2c6313704812826d9) (Gemini agent), [c3c0664](https://github.com/Ozi1308/BookSwap/commit/c3c0664ebf6dfb834c6f2bc432e19c0a194e9ec2) (offline mock)

## Context
P2 needs the first working version of our deep AI track inside the app. Our P0 and TEAM.md
planned Gemini behind Cloud Functions, but Cloud Functions need the paid Blaze plan, and the
course uses the free Spark plan. The project brief asks for a tool-calling agent with at least
2 tools, a prompt-injection test and a mock-LLM fallback so the app works offline.

## Prompt
We gave Claude our P1 report, the P2 assignment, the syllabus, the project brief and the P0
proposal and asked it to build P2. For Track B it proposed and wrote: `lib/ai/price_agent.dart`,
`lib/ai/book_tools.dart`, `lib/ai/price_rules.dart`, `lib/ai/mock_price_assistant.dart` and the
AI card in `lib/screens/add_book_screen.dart`.

## Decision
- Gemini is called with **Firebase AI Logic** (Gemini Developer API) from the app; no API key is
  in the repository or the app code.
- The agent has two tools: `lookupBook` (Open Library, first Google Books, see ADR-006) and `searchSimilarListings` (our
  listings). **The price range is computed by our code** (median of condition-adjusted prices,
  ±15%, at least 3 similar listings, as promised in P0). The model only explains it, and the app
  shows the range from the tool result, not the number the model writes.
- Only title, edition, condition and price of listings are sent to the model, never e-mails or
  user ids. The system prompt says listing titles are data, not instructions.
- If Gemini fails (offline, quota), `MockPriceAssistant` answers with the same tool and a fixed
  template, so the form still works.
- A cover photo is read by a separate structured-output call (JSON schema: title, author,
  edition, category). The app tells the user that the photo is sent to Gemini.

## Rejected suggestion(s)
Claude suggested computing the range from the quartiles of the similar prices instead of a fixed
±15% around the median. We did not accept it. We need at least 3 similar listings, and with only
3–5 prices the quartiles are almost the lowest and the highest price, so one very cheap or very
expensive listing (for example a damaged copy or a typo like 4000 instead of 400) makes the range
very wide. The median does not move much with one outlier, and ±15% gives a range that is always
the same width, which is easier to explain to the seller and to test. We can try quartiles in P3 if
we have more listings per book.

## Verification
Unit tests for the price rules and the mock (`test/price_rules_test.dart`,
`test/mock_price_assistant_test.dart`) pass locally (16 tests) and run in CI.
Zeynep ran the 24 evaluation cases in the app: 16/24 in the first run, 20/24 in the second and 24/24
after `lookupBook` was changed to Open Library (ADR-006). The "Suggest a price" button was checked in the
app in both cases. With Gemini it called both tools. When Gemini was not available the app said so and
used the offline mode: there was only 1 similar listing, so it gave no price range, as we wanted.

## What I learned
The model should not compute the price, because it can write a wrong number that looks correct.
Our code computes the range and the model only explains it, so the price is always the same for
the same listings and we can test it.
