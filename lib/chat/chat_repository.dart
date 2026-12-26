// Reads and writes chats in Firestore. Data model:
//   chats/{bookId_buyerId}: bookId, bookTitle, sellerId, buyerId,
//     participants [sellerId, buyerId], lastMessage, updatedAt
//   chats/{chatId}/messages/{messageId}: senderId, text, createdAt
import 'package:cloud_firestore/cloud_firestore.dart';

import 'chat_logic.dart';

/// The server refused a write, for example because the listing was deleted.
class ChatDeniedException implements Exception {
  const ChatDeniedException();
}

/// The state of one chat document.
class ChatSnapshot {
  /// Null if the chat does not exist (yet).
  final Chat? chat;

  /// True once the server has the chat. The security rules refuse to read its
  /// messages before that.
  final bool isOnServer;

  const ChatSnapshot({required this.chat, required this.isOnServer});
}

abstract class ChatRepository {
  /// All chats of [uid], in no particular order.
  Stream<List<Chat>> watchChats(String uid);

  Stream<ChatSnapshot> watchChat(String chatId);

  /// The latest messages, oldest first.
  Stream<List<ChatMessage>> watchMessages(String chatId);

  /// Null if the listing does not exist.
  Future<ChatListing?> fetchListing(String bookId);

  /// Creates the chat together with its first message. Like [sendMessage], it
  /// completes only when the server answers, so never while offline, and throws
  /// [ChatDeniedException] if the server refuses the write.
  Future<void> startChat({
    required ChatListing listing,
    required String buyerId,
    required String text,
  });

  /// Adds a message to a chat that already exists.
  Future<void> sendMessage({
    required String chatId,
    required String senderId,
    required String text,
  });
}

class FirestoreChatRepository implements ChatRepository {
  static const int _messageLimit = 100;

  final FirebaseFirestore firestore;

  FirestoreChatRepository({FirebaseFirestore? firestore})
      : firestore = firestore ?? FirebaseFirestore.instance;

  DocumentReference<Map<String, dynamic>> _chatRef(String chatId) =>
      firestore.collection('chats').doc(chatId);

  @override
  Stream<List<Chat>> watchChats(String uid) {
    // Sorted in Dart, so no composite index is needed.
    return firestore
        .collection('chats')
        .where('participants', arrayContains: uid)
        .snapshots()
        .map((s) => s.docs.map((d) => _chatFrom(d.id, d.data())).toList());
  }

  @override
  Stream<ChatSnapshot> watchChat(String chatId) {
    // Metadata changes tell us when the server has confirmed a new chat.
    return _chatRef(chatId)
        .snapshots(includeMetadataChanges: true)
        .asyncMap((doc) async {
      final data = doc.data();
      if (data == null) {
        return const ChatSnapshot(chat: null, isOnServer: false);
      }
      return ChatSnapshot(
        chat: _chatFrom(doc.id, data),
        isOnServer: !doc.metadata.hasPendingWrites ||
            await _hasConfirmedVersion(doc.reference),
      );
    });
  }

  /// With a pending write, tells a new chat from a new message in an old chat:
  /// only the old chat has a previous server time.
  Future<bool> _hasConfirmedVersion(
    DocumentReference<Map<String, dynamic>> ref,
  ) async {
    try {
      final cached = await ref.get(
        const GetOptions(
          source: Source.cache,
          serverTimestampBehavior: ServerTimestampBehavior.previous,
        ),
      );
      return cached.data()?['updatedAt'] != null;
    } on FirebaseException {
      return false;
    }
  }

  @override
  Stream<List<ChatMessage>> watchMessages(String chatId) {
    return _chatRef(chatId)
        .collection('messages')
        .orderBy('createdAt', descending: true)
        .limit(_messageLimit)
        .snapshots()
        .map(
          (s) => s.docs.reversed.map((d) {
            final data = d.data();
            return ChatMessage(
              id: d.id,
              senderId: _string(data['senderId']),
              text: _string(data['text']),
              createdAt: _time(data['createdAt']),
            );
          }).toList(),
        );
  }

  @override
  Future<ChatListing?> fetchListing(String bookId) async {
    final doc = await firestore.collection('books').doc(bookId).get();
    final data = doc.data();
    if (data == null) return null;
    return ChatListing(
      bookId: doc.id,
      title: _string(data['title']),
      ownerId: _string(data['ownerId']),
    );
  }

  @override
  Future<void> startChat({
    required ChatListing listing,
    required String buyerId,
    required String text,
  }) {
    final chatRef = _chatRef(chatIdFor(listing.bookId, buyerId));
    final batch = firestore.batch()
      ..set(chatRef, <String, dynamic>{
        'bookId': listing.bookId,
        'bookTitle': listing.title,
        'sellerId': listing.ownerId,
        'buyerId': buyerId,
        'participants': <String>[listing.ownerId, buyerId],
        'lastMessage': text,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    return _commitWithMessage(batch, chatRef, buyerId, text);
  }

  @override
  Future<void> sendMessage({
    required String chatId,
    required String senderId,
    required String text,
  }) {
    final chatRef = _chatRef(chatId);
    final batch = firestore.batch()
      ..update(chatRef, <String, dynamic>{
        'lastMessage': text,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    return _commitWithMessage(batch, chatRef, senderId, text);
  }

  Future<void> _commitWithMessage(
    WriteBatch batch,
    DocumentReference<Map<String, dynamic>> chatRef,
    String senderId,
    String text,
  ) async {
    batch.set(chatRef.collection('messages').doc(), <String, dynamic>{
      'senderId': senderId,
      'text': text,
      'createdAt': FieldValue.serverTimestamp(),
    });
    try {
      await batch.commit();
    } on FirebaseException catch (e) {
      // not-found: a message queued after a first message that was refused.
      if (e.code == 'permission-denied' || e.code == 'not-found') {
        throw const ChatDeniedException();
      }
      rethrow;
    }
  }

  static Chat _chatFrom(String id, Map<String, dynamic> data) => Chat(
        id: id,
        bookId: _string(data['bookId']),
        bookTitle: _string(data['bookTitle']),
        sellerId: _string(data['sellerId']),
        buyerId: _string(data['buyerId']),
        lastMessage: _string(data['lastMessage']),
        updatedAt: _time(data['updatedAt']),
      );

  static String _string(Object? value) => value is String ? value : '';

  static DateTime? _time(Object? value) =>
      value is Timestamp ? value.toDate() : null;
}
