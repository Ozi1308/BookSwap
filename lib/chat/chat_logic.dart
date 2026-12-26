// Pure Dart chat logic: no Flutter and no Firebase imports, so it can be unit
// tested. Firestore access is in chat_repository.dart.

/// Longest allowed message. firestore.rules checks the same limit.
const int kMaxMessageLength = 1000;

/// One conversation between the buyer and the seller of a listing.
class Chat {
  final String id;
  final String bookId;
  final String bookTitle;
  final String sellerId;
  final String buyerId;
  final String lastMessage;

  /// Null while the server has not confirmed the last write.
  final DateTime? updatedAt;

  const Chat({
    required this.id,
    required this.bookId,
    required this.bookTitle,
    required this.sellerId,
    required this.buyerId,
    required this.lastMessage,
    this.updatedAt,
  });

  List<String> get participants => <String>[sellerId, buyerId];
}

class ChatMessage {
  final String id;
  final String senderId;
  final String text;

  /// Null while the server has not confirmed the message.
  final DateTime? createdAt;

  const ChatMessage({
    required this.id,
    required this.senderId,
    required this.text,
    this.createdAt,
  });

  bool get isPending => createdAt == null;
}

/// The part of a listing that is needed to start a chat about it.
class ChatListing {
  final String bookId;
  final String title;
  final String ownerId;

  const ChatListing({
    required this.bookId,
    required this.title,
    required this.ownerId,
  });
}

String chatIdFor(String bookId, String buyerId) => '${bookId}_$buyerId';

/// The book id inside [chatId], or null if [uid] is not the buyer of that chat.
String? bookIdFromChatId(String chatId, String uid) {
  final suffix = '_$uid';
  if (uid.isEmpty ||
      !chatId.endsWith(suffix) ||
      chatId.length == suffix.length) {
    return null;
  }
  return chatId.substring(0, chatId.length - suffix.length);
}

/// Only a signed-in user can message the owner of someone else's listing.
bool canMessageSeller(String? uid, String? ownerId) =>
    uid != null &&
    uid.isNotEmpty &&
    ownerId != null &&
    ownerId.isNotEmpty &&
    uid != ownerId;

/// Returns an error to show to the user, or null if [raw] can be sent (after
/// trimming).
String? validateMessage(String raw) {
  final text = raw.trim();
  if (text.isEmpty) return 'Please type a message first.';
  if (text.length > kMaxMessageLength) {
    return 'Messages can have at most $kMaxMessageLength characters.';
  }
  return null;
}

/// Newest first. A chat without a server time yet is the newest.
List<Chat> sortChats(Iterable<Chat> chats) {
  return chats.toList()
    ..sort((a, b) {
      final timeA = a.updatedAt;
      final timeB = b.updatedAt;
      if (timeA == null && timeB == null) return a.id.compareTo(b.id);
      if (timeA == null) return -1;
      if (timeB == null) return 1;
      final byTime = timeB.compareTo(timeA);
      return byTime != 0 ? byTime : a.id.compareTo(b.id);
    });
}

/// Label for the other person in a chat, for example "Seller 9xYz". Names and
/// e-mail addresses are never used in chats.
String otherPersonLabel({
  required String uid,
  required String sellerId,
  required String buyerId,
}) {
  final isBuyer = uid == buyerId;
  final otherId = isBuyer ? sellerId : buyerId;
  final shortId =
      otherId.length <= 4 ? otherId : otherId.substring(otherId.length - 4);
  return '${isBuyer ? 'Seller' : 'Buyer'} $shortId'.trim();
}

/// Time only for today, otherwise the date. A null time is still being sent.
String formatChatTime(DateTime? time, {DateTime? now}) {
  if (time == null) return 'Sending...';
  final today = now ?? DateTime.now();
  String two(int value) => value.toString().padLeft(2, '0');
  final clock = '${two(time.hour)}:${two(time.minute)}';
  final isToday = time.year == today.year &&
      time.month == today.month &&
      time.day == today.day;
  if (isToday) return clock;
  return '${two(time.day)}.${two(time.month)}.${time.year} $clock';
}
