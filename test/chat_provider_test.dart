import 'dart:async';

import 'package:bookswap/chat/chat_logic.dart';
import 'package:bookswap/providers/chat_provider.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes/fake_chat_repository.dart';

Chat _chat(String id, DateTime updatedAt) => Chat(
      id: id,
      bookId: 'b',
      bookTitle: 'Book',
      sellerId: 's',
      buyerId: 'u',
      lastMessage: 'hi',
      updatedAt: updatedAt,
    );

void main() {
  late FakeChatRepository repository;
  late StreamController<String?> uids;

  setUp(() {
    repository = FakeChatRepository();
    uids = StreamController<String?>();
  });

  ChatProvider create({String? uid}) => ChatProvider(
        repository: repository,
        uidChanges: uids.stream,
        initialUid: uid,
      );

  final older = _chat('older', DateTime(2026, 1, 1));
  final newer = _chat('newer', DateTime(2026, 1, 2));

  test('loads the chats of the user, newest first', () async {
    final provider = create(uid: 'u1');
    expect(provider.isLoading, isTrue);
    expect(provider.chats, isEmpty);
    expect(repository.chatListWatches.single.id, 'u1');

    var notified = 0;
    provider.addListener(() => notified++);
    repository.chatListWatches.single.events.add([older, newer]);
    await pumpEventQueue();

    expect(provider.isLoading, isFalse);
    expect(provider.errorMessage, isNull);
    expect(provider.chats, [newer, older]);
    expect(notified, 1);
  });

  test('signed out: loads nothing until a user signs in', () async {
    final provider = create();
    expect(provider.isLoading, isFalse);
    expect(repository.chatListWatches, isEmpty);

    uids.add('u1');
    await pumpEventQueue();
    expect(provider.uid, 'u1');
    expect(provider.isLoading, isTrue);
    expect(repository.chatListWatches.single.id, 'u1');
  });

  test('the same user again does not reload the list', () async {
    final provider = create(uid: 'u1');
    repository.chatListWatches.single.events.add([older]);
    uids.add('u1');
    await pumpEventQueue();
    expect(repository.chatListWatches, hasLength(1));
    expect(provider.chats, [older]);
  });

  test('a user change drops old data and ignores late events', () async {
    final provider = create(uid: 'u1');
    final first = repository.chatListWatches.single;
    first.events.add([older]);
    await pumpEventQueue();

    uids.add('u2');
    await pumpEventQueue();
    expect(provider.uid, 'u2');
    expect(provider.chats, isEmpty);
    expect(provider.isLoading, isTrue);
    expect(first.isActive, isFalse);

    first.events.add([older, newer]);
    first.events.addError(Exception('late'));
    await pumpEventQueue();
    expect(provider.chats, isEmpty);
    expect(provider.errorMessage, isNull);
    expect(provider.isLoading, isTrue);

    repository.chatListWatches.last.events.add([newer]);
    await pumpEventQueue();
    expect(repository.chatListWatches.last.id, 'u2');
    expect(provider.chats, [newer]);
  });

  test('sign-out clears the list and stops listening', () async {
    final provider = create(uid: 'u1');
    final watch = repository.chatListWatches.single;
    watch.events.add([older]);
    await pumpEventQueue();

    uids.add(null);
    await pumpEventQueue();
    watch.events.add([newer]);
    await pumpEventQueue();

    expect(provider.uid, isNull);
    expect(provider.chats, isEmpty);
    expect(provider.isLoading, isFalse);
    expect(watch.isActive, isFalse);
    expect(repository.chatListWatches, hasLength(1));
  });

  test('an error is shown, and retry loads the list again', () async {
    final provider = create(uid: 'u1');
    repository.chatListWatches.single.events.addError(Exception('offline'));
    await pumpEventQueue();
    expect(provider.errorMessage, kChatsLoadError);
    expect(provider.isLoading, isFalse);

    provider.retry();
    expect(provider.errorMessage, isNull);
    expect(provider.isLoading, isTrue);
    expect(repository.chatListWatches, hasLength(2));
    expect(repository.chatListWatches.first.isActive, isFalse);

    repository.chatListWatches.last.events.add([older]);
    await pumpEventQueue();
    expect(provider.isLoading, isFalse);
    expect(provider.chats, [older]);
  });

  test('dispose stops listening to the user and the chats', () async {
    final provider = create(uid: 'u1');
    var notified = 0;
    provider.addListener(() => notified++);
    // Already on their way when the provider is disposed.
    repository.chatListWatches.single.events.add([older]);
    uids.add('u2');
    provider.dispose();
    await pumpEventQueue();

    expect(notified, 0);
    expect(uids.hasListener, isFalse);
    expect(repository.chatListWatches.single.isActive, isFalse);
    expect(repository.chatListWatches, hasLength(1));
  });
}
