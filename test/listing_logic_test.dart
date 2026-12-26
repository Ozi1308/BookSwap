import 'package:bookswap/books/listing_logic.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('matchesSearch', () {
    bool matches(
      String query, {
      String title = 'Digital Design',
      String author = 'Morris Mano',
    }) =>
        matchesSearch(query: query, title: title, author: author);

    test('finds a part of the title or the author', () {
      expect(matches('Design'), isTrue);
      expect(matches('Mano'), isTrue);
      expect(matches('gital'), isTrue);
    });

    test('ignores upper and lower case', () {
      expect(matches('dIgItAl'), isTrue);
      expect(matches('MANO'), isTrue);
    });

    test('ignores spaces around the query', () {
      expect(matches('  design '), isTrue);
    });

    test('an empty query matches everything', () {
      expect(matches(''), isTrue);
      expect(matches('   '), isTrue);
      expect(matches('', title: '', author: ''), isTrue);
    });

    test('does not match other text', () {
      expect(matches('calculus'), isFalse);
      // The title and the author are searched separately.
      expect(matches('design morris'), isFalse);
      expect(matches('mano', author: ''), isFalse);
    });

    test('treats the Turkish letters İ, I, ı and i as the same letter', () {
      for (final query in ['istanbul', 'İSTANBUL', 'ISTANBUL', 'ıstanbul']) {
        expect(matches(query, title: 'İstanbul Tarihi'), isTrue, reason: query);
      }
      expect(matches('yalin', author: 'YALIN'), isTrue);
      expect(matches('YALIN', author: 'Yalın'), isTrue);
    });
  });
}
