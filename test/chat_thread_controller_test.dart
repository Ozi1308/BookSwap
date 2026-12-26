import 'package:bookswap/chat/chat_logic.dart';
import 'package:bookswap/chat/chat_repository.dart';
import 'package:bookswap/providers/chat_provider.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes/fake_chat_repository.dart';

const _bookId = 'book_1';
const _seller = 'seller9xYz';
const _buyer = 'buyerAb12';
const _chatId = '${_bookId}_$_buyer';

const _listing =
    ChatListing(bookId: _bookId, title: 'Digital Design', ownerId: _seller);

Chat _chat({String lastMessage = 'hello', DateTime? updatedAt}) => Chat(
      id: _chatId,
      bookId: _bookId,
      bookTitle: 'Digital Design',
      sellerId: _seller,
      buyerId: _buyer,
      lastMessage: lastMessage,
      updatedAt: updatedAt,
    );

ChatMessage _message(String text) => ChatMessage(
      id: 'server-$text',
      senderId: _buyer,
      text: text,
      createdAt: DateTime(2026),
    );

void main() {
  late FakeChatRepository repository;

  setUp(() => repository = FakeChatRepository());

  ChatThreadController open({String chatId = _chatId, String uid = _buyer}) =>
      ChatThreadController(repository: repository, chatId: chatId, uid: uid);

  /// Opens a chat that does not exist yet, with its listing loaded.
  Future<ChatThreadController> openNew({
    ChatListing? listing = _listing,
  }) async {
    final thread = open();
    repository.emitChat(null, isOnServer: false);
    await pumpEventQueue();
    repository.fetches.single.answer.complete(listing);
    await pumpEventQueue();
    return thread;
  }

  /// Opens a chat that the server has, with [messages] loaded.
  Future<ChatThreadController> openExisting({
    List<ChatMessage> messages = const [],
    String uid = _buyer,
  }) async {
    final thread = open(uid: uid);
    repository.emitChat(_chat(updatedAt: DateTime(2026)), isOnServer: true);
    await pumpEventQueue();
    repository.messageWatches.single.events.add(messages);
    await pumpEventQueue();
    return thread;
  }

  List<String> texts(ChatThreadController thread) =>
      thread.messages.map((m) => m.text).toList();

  group('opening', () {
    test('a new chat loads the listing and writes nothing', () async {
      final thread = open();
      expect(thread.isLoading, isTrue);
      expect(thread.canSend, isFalse);

      repository.emitChat(null, isOnServer: false);
      await pumpEventQueue();
      expect(repository.fetches.single.bookId, _bookId);
      expect(thread.isLoading, isTrue);

      repository.fetches.single.answer.complete(_listing);
      await pumpEventQueue();
      expect(thread.isLoading, isFalse);
      expect(thread.canSend, isTrue);
      expect(thread.errorMessage, isNull);
      expect(thread.bookTitle, 'Digital Design');
      expect(thread.otherLabel, 'Seller 9xYz');
      expect(repository.writeCount, 0);
      expect(repository.messageWatches, isEmpty);
    });

    test('an existing chat needs no listing and writes nothing', () async {
      final thread = await openExisting(messages: [_message('hello')]);
      expect(texts(thread), ['hello']);
      expect(thread.canSend, isTrue);
      expect(repository.fetches, isEmpty);
      expect(repository.writeCount, 0);
    });

    test('the seller can open and answer an existing chat', () async {
      final thread = await openExisting(uid: _seller);
      expect(thread.otherLabel, 'Buyer Ab12');
      final result = thread.send('yes');
      expect(repository.sends.single.senderId, _seller);
      repository.sends.single.answer.complete();
      expect(await result, isNull);
    });

    test('a missing listing shows an error and cannot be messaged', () async {
      final thread = await openNew(listing: null);
      expect(thread.errorMessage, kListingGoneError);
      expect(thread.isLoading, isFalse);
      expect(thread.canSend, isFalse);
      expect(await thread.send('hi'), kSendError);
      expect(repository.writeCount, 0);
    });

    test('an own listing or one without an owner cannot be messaged',
        () async {
      for (final ownerId in [_buyer, '']) {
        repository = FakeChatRepository();
        final thread = await openNew(
          listing: ChatListing(bookId: _bookId, title: 'T', ownerId: ownerId),
        );
        expect(thread.canSend, isFalse);
        expect(thread.errorMessage, kListingGoneError);
      }
    });

    test('an error while loading the listing is shown', () async {
      final thread = open();
      repository.emitChat(null, isOnServer: false);
      await pumpEventQueue();
      repository.fetches.single.answer.completeError(Exception('offline'));
      await pumpEventQueue();
      expect(thread.errorMessage, kChatOpenError);
      expect(thread.canSend, isFalse);
    });

    test('an error while loading the chat is shown', () async {
      final thread = open();
      repository.chatWatches.single.events.addError(Exception('denied'));
      await pumpEventQueue();
      expect(thread.errorMessage, kChatOpenError);
      expect(thread.isLoading, isFalse);
      expect(thread.canSend, isFalse);
    });

    test('a missing chat of another buyer, or an empty uid, loads no listing',
        () async {
      for (final uid in ['someoneElse', '']) {
        repository = FakeChatRepository();
        final thread = open(uid: uid);
        repository.emitChat(null, isOnServer: false);
        await pumpEventQueue();
        expect(thread.errorMessage, kChatOpenError);
        expect(thread.canSend, isFalse);
        expect(await thread.send('hi'), kSendError);
        expect(repository.fetches, isEmpty);
        expect(repository.writeCount, 0);
      }
    });
  });

  group('sending', () {
    test('the first send starts the chat, the second one adds a message',
        () async {
      final thread = await openNew();
      final first = thread.send('  hello ');
      expect(repository.starts.single.listing, same(_listing));
      expect(repository.starts.single.senderId, _buyer);
      expect(repository.starts.single.text, 'hello');

      final second = thread.send('still there?');
      expect(repository.starts, hasLength(1));
      expect(repository.sends.single.chatId, _chatId);
      expect(repository.sends.single.senderId, _buyer);
      expect(repository.sends.single.text, 'still there?');

      // The local write comes back before the server confirms it.
      repository.emitChat(_chat(), isOnServer: false);
      await pumpEventQueue();
      expect(texts(thread), ['hello', 'still there?']);
      expect(thread.messages.every((m) => m.isPending), isTrue);

      repository.starts.single.answer.complete();
      repository.sends.single.answer.complete();
      expect(await first, isNull);
      expect(await second, isNull);
    });

    test('invalid text is refused without a write', () async {
      final thread = await openNew();
      expect(await thread.send('   '), isNotNull);
      expect(await thread.send('a' * 1001), isNotNull);
      expect(repository.writeCount, 0);
      expect(thread.messages, isEmpty);
    });

    test('a failed first send can be sent again as a first message', () async {
      final thread = await openNew();
      final result = thread.send('hello');
      repository.starts.single.answer.completeError(Exception('unavailable'));
      expect(await result, kSendError);
      expect(thread.messages, isEmpty);
      expect(thread.canSend, isTrue);
      expect(repository.fetches, hasLength(1));

      thread.send('hello');
      expect(repository.starts, hasLength(2));
      expect(repository.sends, isEmpty);
    });

    test('a failed send in an existing chat returns an error', () async {
      final thread = await openExisting(messages: [_message('hello')]);
      for (final error in [
        Exception('unavailable'),
        const ChatDeniedException(),
      ]) {
        final result = thread.send('again');
        repository.sends.last.answer.completeError(error);
        expect(await result, kSendError);
        expect(texts(thread), ['hello']);
        expect(thread.errorMessage, isNull);
      }
    });
  });

  group('loading messages', () {
    test('starts once, and only when the server has the chat', () async {
      final thread = await openNew();
      thread.send('hello');
      repository.emitChat(_chat(), isOnServer: false);
      repository.emitChat(_chat(), isOnServer: false);
      await pumpEventQueue();
      expect(repository.messageWatches, isEmpty);

      for (var i = 0; i < 3; i++) {
        repository.emitChat(_chat(updatedAt: DateTime(2026)), isOnServer: true);
        await pumpEventQueue();
      }
      expect(repository.messageWatches.single.id, _chatId);
      expect(texts(thread), ['hello']);

      repository.messageWatches.single.events.add([_message('hello')]);
      await pumpEventQueue();
      expect(texts(thread), ['hello']);
      expect(thread.messages.single.isPending, isFalse);
    });

    test('shows loading until the messages arrive', () async {
      final thread = open();
      repository.emitChat(_chat(), isOnServer: true);
      await pumpEventQueue();
      expect(thread.isLoading, isTrue);
      repository.messageWatches.single.events.add([]);
      await pumpEventQueue();
      expect(thread.isLoading, isFalse);
    });

    test('after an error, the next chat update tries again', () async {
      final thread = open();
      repository.emitChat(_chat(), isOnServer: true);
      await pumpEventQueue();
      repository.messageWatches.single.events.addError(Exception('denied'));
      await pumpEventQueue();
      expect(thread.errorMessage, kMessagesLoadError);

      repository.emitChat(_chat(), isOnServer: true);
      await pumpEventQueue();
      expect(repository.messageWatches, hasLength(2));
      repository.messageWatches.last.events.add([_message('hello')]);
      await pumpEventQueue();
      expect(thread.errorMessage, isNull);
      expect(texts(thread), ['hello']);
    });
  });

  group('denied first send', () {
    const changed =
        ChatListing(bookId: _bookId, title: 'New title', ownerId: 'newOwner77');

    test('reloads the listing, keeps the error, and a retry uses new values',
        () async {
      final thread = await openNew();
      final result = thread.send('hello');
      repository.starts.single.answer
          .completeError(const ChatDeniedException());
      expect(await result, kListingGoneError);
      expect(repository.fetches, hasLength(2));
      expect(thread.errorMessage, kListingGoneError);
      expect(thread.messages, isEmpty);

      // During the reload nothing can be sent.
      expect(thread.canSend, isFalse);
      expect(await thread.send('too early'), kSendError);
      expect(repository.writeCount, 1);

      repository.fetches.last.answer.complete(changed);
      await pumpEventQueue();
      expect(thread.errorMessage, kListingGoneError);
      expect(thread.canSend, isTrue);
      expect(thread.bookTitle, 'New title');
      expect(thread.otherLabel, 'Seller er77');

      thread.send('hello');
      expect(thread.errorMessage, isNull);
      expect(repository.starts, hasLength(2));
      expect(repository.starts.last.listing, same(changed));
      expect(repository.sends, isEmpty);
    });

    test('works with the local chat appearing and disappearing', () async {
      // Firestore shows the local chat first and removes it after the refusal,
      // before or after the write itself fails.
      for (final removedFirst in [true, false]) {
        repository = FakeChatRepository();
        final thread = await openNew();
        final result = thread.send('hello');
        repository.emitChat(_chat(), isOnServer: false);
        await pumpEventQueue();

        if (removedFirst) {
          repository.emitChat(null, isOnServer: false);
          await pumpEventQueue();
        }
        repository.starts.single.answer
            .completeError(const ChatDeniedException());
        expect(await result, kListingGoneError);
        expect(repository.fetches, hasLength(2));
        repository.fetches.last.answer.complete(changed);
        await pumpEventQueue();
        if (!removedFirst) {
          repository.emitChat(null, isOnServer: false);
          await pumpEventQueue();
        }

        expect(thread.errorMessage, kListingGoneError);
        expect(thread.messages, isEmpty);
        thread.send('hello');
        expect(repository.starts.last.listing, same(changed));
        expect(repository.starts, hasLength(2));
      }
    });

    test('keeps the error if the reload finds nothing or fails', () async {
      for (final reloadFails in [true, false]) {
        repository = FakeChatRepository();
        final thread = await openNew();
        final result = thread.send('hello');
        repository.starts.single.answer
            .completeError(const ChatDeniedException());
        await result;
        final reload = repository.fetches.last.answer;
        if (reloadFails) {
          reload.completeError(Exception('offline'));
        } else {
          reload.complete(null);
        }
        await pumpEventQueue();
        expect(thread.errorMessage, kListingGoneError);
        expect(thread.isLoading, isFalse);
        expect(thread.canSend, isFalse);
      }
    });

    test('a second queued message fails with the same error', () async {
      final thread = await openNew();
      final first = thread.send('one');
      final second = thread.send('two');
      repository.starts.single.answer
          .completeError(const ChatDeniedException());
      repository.sends.single.answer.completeError(const ChatDeniedException());
      expect(await first, kListingGoneError);
      expect(await second, kListingGoneError);
      expect(thread.messages, isEmpty);
      expect(thread.errorMessage, kListingGoneError);
    });
  });

  group('chat reopened before the server has it', () {
    // The first snapshot is the pending chat, as from the local cache.
    Future<ChatThreadController> reopen() async {
      final thread = open();
      repository.emitChat(_chat(lastMessage: 'queued'), isOnServer: false);
      await pumpEventQueue();
      return thread;
    }

    test('shows the queued message once and keeps it on another send',
        () async {
      final thread = await reopen();
      expect(texts(thread), ['queued']);
      expect(thread.messages.single.isPending, isTrue);
      expect(thread.messages.single.senderId, _buyer);
      expect(thread.isLoading, isFalse);

      thread.send('second');
      expect(repository.starts, isEmpty);
      expect(repository.sends.single.text, 'second');
      repository.emitChat(_chat(lastMessage: 'second'), isOnServer: false);
      await pumpEventQueue();
      expect(texts(thread), ['queued', 'second']);
      expect(repository.messageWatches, isEmpty);
    });

    test('removes the queued message if the chat does not exist', () async {
      final thread = await reopen();
      repository.emitChat(null, isOnServer: false);
      await pumpEventQueue();
      expect(thread.messages, isEmpty);
      expect(repository.fetches.single.bookId, _bookId);

      repository.fetches.single.answer.complete(_listing);
      await pumpEventQueue();
      thread.send('new try');
      expect(repository.starts.single.text, 'new try');
      expect(texts(thread), ['new try']);
    });

    test('replaces the queued message when the real messages load', () async {
      final thread = await reopen();
      repository.emitChat(
        _chat(lastMessage: 'queued', updatedAt: DateTime(2026)),
        isOnServer: true,
      );
      await pumpEventQueue();
      expect(texts(thread), ['queued']);

      repository.messageWatches.single.events.add([_message('queued')]);
      await pumpEventQueue();
      expect(texts(thread), ['queued']);
      expect(thread.messages.single.isPending, isFalse);
    });
  });

  group('after dispose', () {
    test('late write errors are returned and change nothing', () async {
      final thread = await openNew();
      final first = thread.send('one');
      final second = thread.send('two');
      thread.dispose();
      repository.starts.single.answer
          .completeError(const ChatDeniedException());
      repository.sends.single.answer.completeError(Exception('unavailable'));
      expect(await first, kListingGoneError);
      expect(await second, kSendError);
      await pumpEventQueue();
      expect(repository.fetches, hasLength(1));
    });

    test('late listing and stream errors are ignored', () async {
      final thread = open();
      repository.emitChat(null, isOnServer: false);
      await pumpEventQueue();
      thread.dispose();
      repository.fetches.single.answer.completeError(Exception('late'));
      repository.chatWatches.single.events.addError(Exception('late'));
      await pumpEventQueue();
      expect(repository.chatWatches.single.isActive, isFalse);
      expect(thread.errorMessage, isNull);
    });

    test('the message stream is cancelled and send writes nothing', () async {
      final thread = await openExisting();
      thread.dispose();
      expect(repository.messageWatches.single.isActive, isFalse);
      repository.messageWatches.single.events.addError(Exception('late'));
      expect(await thread.send('hi'), kSendError);
      await pumpEventQueue();
      expect(repository.writeCount, 0);
    });
  });
}
