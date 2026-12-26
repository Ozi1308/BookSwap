import 'dart:async';

import 'package:bookswap/chat/chat_logic.dart';
import 'package:bookswap/chat/chat_repository.dart';

/// One call that returned a stream. The test emits the events.
class FakeWatch<T> {
  /// The uid or chat id that was watched.
  final String id;
  final StreamController<T> events = StreamController<T>();

  FakeWatch(this.id);

  bool get isActive => events.hasListener;
}

/// One write. The test completes it, like a server answer.
class FakeWrite {
  /// Null for startChat.
  final String? chatId;

  /// Null for sendMessage.
  final ChatListing? listing;
  final String senderId;
  final String text;
  final Completer<void> answer = Completer<void>();

  FakeWrite({
    this.chatId,
    this.listing,
    required this.senderId,
    required this.text,
  });
}

/// Records every call; nothing happens until the test emits or completes it.
class FakeChatRepository implements ChatRepository {
  final List<FakeWatch<List<Chat>>> chatListWatches = [];
  final List<FakeWatch<ChatSnapshot>> chatWatches = [];
  final List<FakeWatch<List<ChatMessage>>> messageWatches = [];
  final List<({String bookId, Completer<ChatListing?> answer})> fetches = [];
  final List<FakeWrite> starts = [];
  final List<FakeWrite> sends = [];

  int get writeCount => starts.length + sends.length;

  /// Emits a chat document on the latest watchChat stream.
  void emitChat(Chat? chat, {required bool isOnServer}) {
    chatWatches.last.events
        .add(ChatSnapshot(chat: chat, isOnServer: isOnServer));
  }

  @override
  Stream<List<Chat>> watchChats(String uid) {
    final watch = FakeWatch<List<Chat>>(uid);
    chatListWatches.add(watch);
    return watch.events.stream;
  }

  @override
  Stream<ChatSnapshot> watchChat(String chatId) {
    final watch = FakeWatch<ChatSnapshot>(chatId);
    chatWatches.add(watch);
    return watch.events.stream;
  }

  @override
  Stream<List<ChatMessage>> watchMessages(String chatId) {
    final watch = FakeWatch<List<ChatMessage>>(chatId);
    messageWatches.add(watch);
    return watch.events.stream;
  }

  @override
  Future<ChatListing?> fetchListing(String bookId) {
    final answer = Completer<ChatListing?>();
    fetches.add((bookId: bookId, answer: answer));
    return answer.future;
  }

  @override
  Future<void> startChat({
    required ChatListing listing,
    required String buyerId,
    required String text,
  }) {
    final write = FakeWrite(listing: listing, senderId: buyerId, text: text);
    starts.add(write);
    return write.answer.future;
  }

  @override
  Future<void> sendMessage({
    required String chatId,
    required String senderId,
    required String text,
  }) {
    final write = FakeWrite(chatId: chatId, senderId: senderId, text: text);
    sends.add(write);
    return write.answer.future;
  }
}
