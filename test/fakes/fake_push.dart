import 'dart:async';

import 'package:bookswap/notifications/push_service.dart';

class FakePushService implements PushService {
  bool allowed = true;
  String? token = 'token_1';
  PushMessage? startedBy;
  bool deleted = false;
  final StreamController<String> tokens = StreamController.broadcast();
  final StreamController<PushMessage> foreground = StreamController.broadcast();
  final StreamController<PushMessage> opened = StreamController.broadcast();

  @override
  Future<bool> requestPermission() async => allowed;

  @override
  Future<String?> getToken() async => token;

  @override
  Future<void> deleteToken() async => deleted = true;

  @override
  Stream<String> get tokenChanges => tokens.stream;

  @override
  Stream<PushMessage> get foregroundMessages => foreground.stream;

  @override
  Stream<PushMessage> get openedMessages => opened.stream;

  @override
  Future<PushMessage?> initialMessage() async => startedBy;
}

class FakePushTokenStore implements PushTokenStore {
  /// The saved tokens of each user.
  final Map<String, Set<String>> tokens = {};

  /// Makes every write fail, like a refused or offline write.
  bool fails = false;

  @override
  Future<void> save(String uid, String token) async {
    if (fails) throw StateError('refused');
    (tokens[uid] ??= {}).add(token);
  }

  @override
  Future<void> remove(String uid, String token) async {
    if (fails) throw StateError('refused');
    tokens[uid]?.remove(token);
  }
}
