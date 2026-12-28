import 'dart:async';

import 'package:flutter/foundation.dart';

import 'push_service.dart';

/// Keeps the device token of the signed-in user up to date. A failure here
/// only means "no notifications", so it never stops the app.
class PushRegistration {
  /// Sign-out must not wait forever while the phone is offline.
  static const Duration _signOutTimeout = Duration(seconds: 3);

  final PushService service;
  final PushTokenStore _store;
  late final StreamSubscription<String?> _uidSub;
  late final StreamSubscription<String> _tokenSub;

  String? _uid;
  String? get uid => _uid;

  String? _token;

  PushRegistration({
    required this.service,
    required this._store,
    required Stream<String?> uidChanges,
    String? initialUid,
  }) : _uid = initialUid {
    _tokenSub = service.tokenChanges.listen(_saveToken);
    _uidSub = uidChanges.listen((uid) {
      if (uid == _uid) return;
      _uid = uid;
      _token = null;
      if (uid != null) unawaited(_register(uid));
    });
    if (initialUid != null) unawaited(_register(initialUid));
  }

  Future<void> _register(String uid) async {
    try {
      if (!await service.requestPermission()) return;
      final token = await service.getToken();
      // The user may have signed out while we were waiting.
      if (token != null && uid == _uid) await _saveToken(token);
    } catch (e) {
      debugPrint('Push notifications are not available: ${e.runtimeType}');
    }
  }

  Future<void> _saveToken(String token) async {
    final uid = _uid;
    if (uid == null) return;
    final old = _token;
    _token = token;
    try {
      await _store.save(uid, token);
      if (old != null && old != token) await _store.remove(uid, old);
    } catch (e) {
      debugPrint('Could not save the push token: ${e.runtimeType}');
    }
  }

  /// Call this before signing out: afterwards the rules refuse the write.
  /// Deleting the token stops notifications for this user on a shared phone,
  /// even if the write fails.
  Future<void> unregister() async {
    final uid = _uid;
    final token = _token;
    _uid = null;
    _token = null;
    await Future.wait(<Future<void>>[
      if (uid != null && token != null) _quietly(_store.remove(uid, token)),
      _quietly(service.deleteToken()),
    ]);
  }

  Future<void> _quietly(Future<void> action) async {
    try {
      await action.timeout(_signOutTimeout);
    } catch (e) {
      debugPrint('Push sign-out step failed: ${e.runtimeType}');
    }
  }

  void dispose() {
    unawaited(_uidSub.cancel());
    unawaited(_tokenSub.cancel());
  }
}
