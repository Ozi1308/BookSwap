import 'package:bookswap/ai/price_rules.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  ListingRecord listing(String title, String edition, String condition,
          double price) =>
      ListingRecord(
        title: title,
        edition: edition,
        condition: condition,
        price: price,
      );

  group('normalizeTitle and editionNumber', () {
    test('punctuation and case are ignored', () {
      expect(normalizeTitle('Calculus: Early  Transcendentals!'),
          'calculus early transcendentals');
    });
    test('edition number is read from different spellings', () {
      expect(editionNumber('4th Edition'), 4);
      expect(editionNumber('8. baskı'), 8);
      expect(editionNumber(''), isNull);
    });
  });

  group('isSimilar', () {
    final book = listing('Introduction to Algorithms (CLRS)', '4th', 'Good', 1);
    test('all query words must be in the listing title', () {
      expect(isSimilar(book, 'Introduction to Algorithms', ''), isTrue);
      expect(isSimilar(book, 'Algorithms Cormen', ''), isFalse);
    });
    test('edition must match only when it is given', () {
      expect(isSimilar(book, 'Introduction to Algorithms', '4th Edition'),
          isTrue);
      expect(isSimilar(book, 'Introduction to Algorithms', '3rd Edition'),
          isFalse);
    });
  });

  group('estimatePrice', () {
    test('fewer than 3 similar listings gives no price', () {
      final similar = [
        listing('A', '', 'Good', 100),
        listing('A', '', 'Good', 120),
      ];
      expect(estimatePrice(similar, 'Good'), isNull);
    });

    test('median of condition-adjusted prices, +-15%, rounded to 5', () {
      final similar = [
        listing('A', '', 'Good', 100),
        listing('A', '', 'Good', 200),
        listing('A', '', 'Good', 300),
      ];
      final estimate = estimatePrice(similar, 'Good')!;
      expect(estimate.median, 200);
      expect(estimate.minPrice, 170);
      expect(estimate.maxPrice, 230);
      expect(estimate.listingCount, 3);
    });

    test('a Fair copy is cheaper than a Like New copy', () {
      final similar = [
        listing('A', '', 'Good', 500),
        listing('A', '', 'Like New', 600),
        listing('A', '', 'Fair', 380),
      ];
      final fair = estimatePrice(similar, 'Fair')!;
      final likeNew = estimatePrice(similar, 'Like New')!;
      expect(fair.maxPrice, lessThan(likeNew.minPrice));
    });
  });
}
