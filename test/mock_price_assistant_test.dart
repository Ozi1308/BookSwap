import 'package:bookswap/ai/book_tools.dart';
import 'package:bookswap/ai/mock_price_assistant.dart';
import 'package:bookswap/ai/price_rules.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final source = FixtureListingSource(const [
    ListingRecord(title: 'Digital Design', edition: '6th', condition: 'Good', price: 500),
    ListingRecord(title: 'Digital Design', edition: '6th', condition: 'Fair', price: 380),
    ListingRecord(title: 'Digital Design', edition: '6th', condition: 'Like New', price: 600),
    ListingRecord(title: 'Clean Code', edition: '', condition: 'Good', price: 400),
  ]);

  test('offline mock gives the code-computed range', () async {
    final result = await MockPriceAssistant(source).suggest(
      title: 'Digital Design',
      edition: '6th Edition',
      condition: 'Good',
    );
    expect(result.isMock, isTrue);
    expect(result.error, isNull);
    expect(result.minPrice, result.toolPriceRange!['minPrice']);
    expect(result.maxPrice, result.toolPriceRange!['maxPrice']);
  });

  test('offline mock gives no price with too few listings', () async {
    final result = await MockPriceAssistant(source).suggest(
      title: 'Clean Code',
      edition: '',
      condition: 'Good',
    );
    expect(result.minPrice, isNull);
    expect(result.toolPriceRange, isNull);
  });
}
