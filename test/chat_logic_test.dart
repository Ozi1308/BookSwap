import 'package:bookswap/chat/chat_logic.dart';
import 'package:flutter_test/flutter_test.dart';

Chat _chat(String id, [DateTime? updatedAt]) => Chat(
      id: id,
      bookId: 'b',
      bookTitle: 'Book',
      sellerId: 's',
      buyerId: 'u',
      lastMessage: 'hi',
      updatedAt: updatedAt,
    );

void main() {
  group('chat ids', () {
    test('chatIdFor joins the book id and the buyer id', () {
      expect(chatIdFor('book1', 'buyer1'), 'book1_buyer1');
    });

    test('bookIdFromChatId reverses chatIdFor, also with "_" in the book id',
        () {
      for (final bookId in ['book1', 'my_book_1', '_book', 'book_', '_']) {
        expect(
          bookIdFromChatId(chatIdFor(bookId, 'buyer1'), 'buyer1'),
          bookId,
        );
      }
    });

    test('bookIdFromChatId is null if the user is not the buyer', () {
      expect(bookIdFromChatId('book1_buyer1', 'seller1'), isNull);
      expect(bookIdFromChatId('book1_buyer1', 'uyer1'), isNull);
    });

    test('bookIdFromChatId is null for an empty uid, book id or chat id', () {
      expect(bookIdFromChatId('book1_', ''), isNull);
      expect(bookIdFromChatId('_buyer1', 'buyer1'), isNull);
      expect(bookIdFromChatId('', 'buyer1'), isNull);
      expect(bookIdFromChatId('buyer1', 'buyer1'), isNull);
    });
  });

  group('validateMessage', () {
    test('refuses an empty or whitespace-only message', () {
      for (final raw in ['', ' ', ' \n\t ']) {
        expect(validateMessage(raw), 'Please type a message first.');
      }
    });

    test('accepts 1 and 1000 characters', () {
      expect(validateMessage('a'), isNull);
      expect(validateMessage('a' * 1000), isNull);
    });

    test('refuses 1001 characters', () {
      expect(
        validateMessage('a' * 1001),
        'Messages can have at most 1000 characters.',
      );
    });

    test('counts the characters after trimming', () {
      expect(validateMessage('  ${'a' * 1000}\n'), isNull);
      expect(validateMessage(' ${'a' * 1001} '), isNotNull);
    });
  });

  group('sortChats', () {
    List<String> sortedIds(List<Chat> chats) =>
        sortChats(chats).map((c) => c.id).toList();

    test('newest first, chats without a time before all others', () {
      expect(
        sortedIds([
          _chat('old', DateTime(2026, 1, 1)),
          _chat('pending'),
          _chat('new', DateTime(2026, 2, 1)),
        ]),
        ['pending', 'new', 'old'],
      );
    });

    test('equal times and null times are ordered by id', () {
      final time = DateTime(2026);
      expect(
        sortedIds([_chat('b', time), _chat('d'), _chat('a', time), _chat('c')]),
        ['c', 'd', 'a', 'b'],
      );
    });

    test('does not change its input', () {
      final input = [
        _chat('old', DateTime(2025)),
        _chat('new', DateTime(2026)),
      ];
      sortChats(input);
      expect(input.first.id, 'old');
      expect(sortChats(const []), isEmpty);
    });
  });

  group('otherPersonLabel', () {
    test('shows the role and the last 4 characters of the other uid', () {
      String label(String uid) => otherPersonLabel(
            uid: uid,
            sellerId: 'seller9xYz',
            buyerId: 'buyerAb12',
          );
      expect(label('buyerAb12'), 'Seller 9xYz');
      expect(label('seller9xYz'), 'Buyer Ab12');
    });

    test('copes with short and empty ids', () {
      expect(
        otherPersonLabel(uid: 'u', sellerId: 'abc', buyerId: 'u'),
        'Seller abc',
      );
      expect(
        otherPersonLabel(uid: 'u', sellerId: '', buyerId: 'u'),
        'Seller',
      );
    });
  });

  group('formatChatTime', () {
    final now = DateTime(2026, 3, 5, 14, 30);

    test('null means still sending', () {
      expect(formatChatTime(null, now: now), 'Sending...');
    });

    test('today shows only the time', () {
      expect(formatChatTime(DateTime(2026, 3, 5, 9, 5), now: now), '09:05');
      expect(formatChatTime(DateTime(2026, 3, 5), now: now), '00:00');
    });

    test('another day shows the date too', () {
      expect(
        formatChatTime(DateTime(2026, 3, 4, 23, 59), now: now),
        '04.03.2026 23:59',
      );
      expect(
        formatChatTime(DateTime(2025, 3, 5, 14, 30), now: now),
        '05.03.2025 14:30',
      );
    });
  });

  test('canMessageSeller only for a signed-in user on another listing', () {
    expect(canMessageSeller('me', 'other'), isTrue);
    expect(canMessageSeller('me', 'me'), isFalse);
    expect(canMessageSeller(null, 'other'), isFalse);
    expect(canMessageSeller('', 'other'), isFalse);
    expect(canMessageSeller('me', null), isFalse);
    expect(canMessageSeller('me', ''), isFalse);
    expect(canMessageSeller(null, null), isFalse);
  });

  test('a message without a server time is pending', () {
    const pending = ChatMessage(id: '1', senderId: 'u', text: 'hi');
    final confirmed = ChatMessage(
      id: '1',
      senderId: 'u',
      text: 'hi',
      createdAt: DateTime(2026),
    );
    expect(pending.isPending, isTrue);
    expect(confirmed.isPending, isFalse);
  });

  test('participants are the seller and then the buyer', () {
    expect(_chat('c').participants, ['s', 'u']);
  });
}
