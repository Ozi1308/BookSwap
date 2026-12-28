// Push notifications (FCM) for new chat messages.
//
// The sender must send a notification (title, body) with the data field
// "chatId". Tokens are stored in users/{uid}.fcmTokens, which only the owner
// can read or write (see firestore.rules).
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

class PushMessage {
  final String title;

  /// Null if the notification is not about a chat.
  final String? chatId;

  const PushMessage({required this.title, this.chatId});

  factory PushMessage.from({String? title, Map<String, dynamic>? data}) {
    final chatId = data?['chatId'];
    return PushMessage(
      title: title == null || title.isEmpty ? 'New message' : title,
      chatId: chatId is String && chatId.isNotEmpty ? chatId : null,
    );
  }
}

/// The parts of FCM the app uses, so tests can replace them.
abstract class PushService {
  /// Asks the user once (Android 13 and newer). False if refused.
  Future<bool> requestPermission();

  Future<String?> getToken();

  Future<void> deleteToken();

  Stream<String> get tokenChanges;

  /// Messages that arrive while the app is open. Android shows no system
  /// notification for these.
  Stream<PushMessage> get foregroundMessages;

  /// Notifications tapped while the app was in the background.
  Stream<PushMessage> get openedMessages;

  /// The notification that started the app, if any.
  Future<PushMessage?> initialMessage();
}

class FirebasePushService implements PushService {
  final FirebaseMessaging _messaging = FirebaseMessaging.instance;

  static PushMessage _from(RemoteMessage message) => PushMessage.from(
        title: message.notification?.title,
        data: message.data,
      );

  @override
  Future<bool> requestPermission() async {
    final settings = await _messaging.requestPermission();
    return settings.authorizationStatus == AuthorizationStatus.authorized ||
        settings.authorizationStatus == AuthorizationStatus.provisional;
  }

  @override
  Future<String?> getToken() => _messaging.getToken();

  @override
  Future<void> deleteToken() => _messaging.deleteToken();

  @override
  Stream<String> get tokenChanges => _messaging.onTokenRefresh;

  @override
  Stream<PushMessage> get foregroundMessages =>
      FirebaseMessaging.onMessage.map(_from);

  @override
  Stream<PushMessage> get openedMessages =>
      FirebaseMessaging.onMessageOpenedApp.map(_from);

  @override
  Future<PushMessage?> initialMessage() async {
    final message = await _messaging.getInitialMessage();
    return message == null ? null : _from(message);
  }
}

/// Where the device tokens of a user are kept.
abstract class PushTokenStore {
  Future<void> save(String uid, String token);

  Future<void> remove(String uid, String token);
}

class FirestorePushTokenStore implements PushTokenStore {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  @override
  Future<void> save(String uid, String token) =>
      _write(uid, FieldValue.arrayUnion(<String>[token]));

  @override
  Future<void> remove(String uid, String token) =>
      _write(uid, FieldValue.arrayRemove(<String>[token]));

  Future<void> _write(String uid, FieldValue tokens) =>
      _firestore.collection('users').doc(uid).set(
        <String, dynamic>{'fcmTokens': tokens},
        SetOptions(merge: true),
      );
}
