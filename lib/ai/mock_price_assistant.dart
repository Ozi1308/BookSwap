// Mock LLM fallback for Track B: when Gemini cannot be reached (offline, quota,
// error), the app still gives an answer. It calls the same listings tool and
// writes a fixed-template explanation, so it never invents a price either.
import 'book_tools.dart';
import 'price_agent.dart';

class MockPriceAssistant {
  final ListingSource listings;

  MockPriceAssistant(this.listings);

  Future<AgentResult> suggest({
    required String title,
    required String edition,
    required String condition,
  }) async {
    final args = <String, Object?>{
      'title': title,
      'edition': edition,
      'condition': condition,
    };
    final result = await searchSimilarListingsTool(
      listings,
      title: title,
      edition: edition,
      condition: condition,
    );
    final range = result['priceRange'] as Map<String, Object?>?;
    final count = result['listingCount'];
    final explanation = range == null
        ? 'Offline mode: only $count similar listing(s) found, which is not '
            'enough for a price range.'
        : 'Offline mode: range based on $count similar BookSwap listings, '
            'adjusted to $condition condition.';
    return AgentResult(
      rawText: explanation,
      answer: <String, dynamic>{
        'title': title,
        'author': null,
        'edition': edition,
        'condition': condition,
        'minPrice': range?['minPrice'],
        'maxPrice': range?['maxPrice'],
        'explanation': explanation,
      },
      toolCalls: <ToolCallRecord>[
        ToolCallRecord('searchSimilarListings', args, result),
      ],
      isMock: true,
    );
  }
}
