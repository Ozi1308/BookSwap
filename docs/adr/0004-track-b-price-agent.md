# ADR-004: Track B price agent with Firebase AI Logic, code-computed prices and an offline mock

**Date:** 2026-12-18
**Author:** TODO (name)
**Milestone:** P2
**Commit / diff:** TODO (link to the commit or pull request on GitHub)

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
- The agent has two tools: `lookupBook` (Google Books) and `searchSimilarListings` (our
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
TODO (team, after reviewing the diff): write at least one part of Claude's code you changed or
did not accept, and why. Points worth checking: the ±15% width of the range (quartiles of the
similar prices would follow the data more closely), sending up to 10 user-written listing titles
to the model, and the model name `gemini-3.5-flash-lite` (check the models enabled in the Firebase
console).

## Verification
Unit tests for the price rules and the mock (`test/price_rules_test.dart`,
`test/mock_price_assistant_test.dart`) run in CI. We ran the evaluation set in the app (ADR-006)
and checked by hand that the "Suggest a price" button works with Wi-Fi on and off. TODO: confirm.

## What I learned
TODO (one or two sentences in your own words, e.g. why the code and not the LLM computes the price).
