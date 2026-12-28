import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'push_registration.dart';
import 'push_service.dart';

/// Shows a message bar for notifications that arrive while the app is open, and
/// opens the chat when the user taps a notification.
class PushListener extends StatefulWidget {
  final GoRouter router;
  final Widget child;

  const PushListener({super.key, required this.router, required this.child});

  @override
  State<PushListener> createState() => _PushListenerState();
}

class _PushListenerState extends State<PushListener> {
  late final PushRegistration _push;
  final List<StreamSubscription<PushMessage>> _subs = [];

  @override
  void initState() {
    super.initState();
    _push = context.read<PushRegistration>();
    _subs
      ..add(_push.service.foregroundMessages.listen(_showBar))
      ..add(_push.service.openedMessages.listen(_open));
    unawaited(_openInitial());
  }

  @override
  void dispose() {
    for (final sub in _subs) {
      unawaited(sub.cancel());
    }
    super.dispose();
  }

  Future<void> _openInitial() async {
    try {
      final message = await _push.service.initialMessage();
      if (message != null) _open(message);
    } catch (e) {
      debugPrint('Could not read the first notification: ${e.runtimeType}');
    }
  }

  bool _isOpen(String chatId) =>
      widget.router.state.pathParameters['chatId'] == chatId;

  void _open(PushMessage message) {
    final chatId = message.chatId;
    if (!mounted || chatId == null || _push.uid == null) return;
    if (_isOpen(chatId)) return;
    unawaited(widget.router.push('/chats/${Uri.encodeComponent(chatId)}'));
  }

  void _showBar(PushMessage message) {
    final chatId = message.chatId;
    if (!mounted || _push.uid == null) return;
    // The message is already visible in the open chat.
    if (chatId != null && _isOpen(chatId)) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message.title),
          persist: false,
          action: chatId == null
              ? null
              : SnackBarAction(label: 'Open', onPressed: () => _open(message)),
        ),
      );
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
