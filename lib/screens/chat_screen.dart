import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../chat/chat_logic.dart';
import '../chat/chat_repository.dart';
import '../providers/chat_provider.dart';

/// Needs only the chat id, so it also works when opened from a link.
class ChatScreen extends StatelessWidget {
  final String chatId;

  const ChatScreen({super.key, required this.chatId});

  @override
  Widget build(BuildContext context) {
    final uid = context.select<ChatProvider, String?>((p) => p.uid);
    if (uid == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Chat')),
        body: const Center(child: Text('Please sign in to see this chat.')),
      );
    }
    // The key gives another user or chat a new controller.
    return _ChatView(key: ValueKey('$uid/$chatId'), chatId: chatId, uid: uid);
  }
}

class _ChatView extends StatefulWidget {
  final String chatId;
  final String uid;

  const _ChatView({super.key, required this.chatId, required this.uid});

  @override
  State<_ChatView> createState() => _ChatViewState();
}

class _ChatViewState extends State<_ChatView> {
  late final ChatThreadController _thread;
  final TextEditingController _text = TextEditingController();

  /// Failed messages that could not go back into the text box, oldest first.
  final List<({String text, String error})> _failed = [];

  /// Why the text in the box was not sent. Cleared by an edit or a new send.
  String? _sendError;

  @override
  void initState() {
    super.initState();
    _thread = ChatThreadController(
      repository: context.read<ChatRepository>(),
      chatId: widget.chatId,
      uid: widget.uid,
    );
  }

  @override
  void dispose() {
    _thread.dispose();
    _text.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final raw = _text.text;
    // For example the second tap of a double tap.
    if (raw.trim().isEmpty) return;
    final invalid = validateMessage(raw);
    setState(() => _sendError = invalid);
    if (invalid != null) return;
    // Clear at once: while offline, send() does not complete.
    _text.clear();
    final error = await _thread.send(raw);
    // Known limit: if the user has left this screen, the error is not shown.
    if (error == null || !mounted) return;
    setState(() {
      if (_text.text.isEmpty) {
        // This does not call onChanged, so the error stays.
        _text.text = raw;
        _sendError = error;
      } else {
        // Keep what the user typed since, but do not lose the failed message.
        _failed.add((text: raw.trim(), error: error));
      }
    });
  }

  void _onEdited(String _) {
    if (_sendError != null) setState(() => _sendError = null);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _thread,
      builder: (context, _) {
        final title = _thread.bookTitle;
        final other = _thread.otherLabel;
        return Scaffold(
          appBar: AppBar(
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title.isEmpty ? 'Chat' : title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (other.isNotEmpty)
                  Text(other, style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          ),
          body: SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) => Column(
                children: [
                  Expanded(child: _buildContent()),
                  _shrinkable(constraints.maxHeight, _buildBottom()),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  /// Scrolls instead of overflowing when the keyboard leaves little space.
  Widget _shrinkable(double maxHeight, Widget child) {
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: SingleChildScrollView(
        primary: false,
        // Keeps the end, where the text box is, in view.
        reverse: true,
        child: child,
      ),
    );
  }

  Widget _buildContent() {
    final error = _thread.errorMessage;
    return LayoutBuilder(
      builder: (context, constraints) => Column(
        children: [
          if (error != null)
            _shrinkable(
              constraints.maxHeight,
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(error, textAlign: TextAlign.center),
              ),
            ),
          Expanded(child: _buildMessages()),
        ],
      ),
    );
  }

  Widget _buildBottom() {
    final sendError = _sendError;
    return Column(
      children: [
        // One at a time; dismissing it shows the next one.
        if (_failed.isNotEmpty) _buildFailedNotice(_failed.first),
        // The same error may already be shown at the top of the page.
        if (sendError != null && sendError != _thread.errorMessage)
          _buildSendError(sendError),
        _buildInput(),
      ],
    );
  }

  Widget _buildSendError(String error) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      liveRegion: true,
      child: Container(
        width: double.infinity,
        color: colors.errorContainer,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Text(error, style: TextStyle(color: colors.onErrorContainer)),
      ),
    );
  }

  Widget _buildMessages() {
    if (_thread.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    final messages = _thread.messages;
    if (messages.isEmpty) {
      return _thread.canSend && _thread.errorMessage == null
          ? const Center(child: Text('No messages yet. Say hello!'))
          : const SizedBox.shrink();
    }
    // Reversed, so the list starts at the newest message.
    return ListView.builder(
      reverse: true,
      padding: const EdgeInsets.all(12),
      itemCount: messages.length,
      itemBuilder: (context, index) {
        final message = messages[messages.length - 1 - index];
        return _MessageBubble(
          message: message,
          isMine: message.senderId == widget.uid,
        );
      },
    );
  }

  Widget _buildFailedNotice(({String text, String error}) failed) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      color: colors.errorContainer,
      padding: const EdgeInsets.fromLTRB(16, 8, 8, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            // Do not repeat the error at the top of the page.
            failed.error == _thread.errorMessage
                ? 'Message not sent:'
                : failed.error,
            style: TextStyle(color: colors.onErrorContainer),
          ),
          Text(
            failed.text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: colors.onErrorContainer),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                onPressed: () => unawaited(
                  Clipboard.setData(ClipboardData(text: failed.text)),
                ),
                child: const Text('Copy'),
              ),
              TextButton(
                onPressed: () => setState(() => _failed.remove(failed)),
                child: const Text('Dismiss'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildInput() {
    return Padding(
      padding: const EdgeInsets.all(8),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _text,
              onChanged: _onEdited,
              minLines: 1,
              maxLines: 4,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                hintText: 'Write a message',
                border: OutlineInputBorder(),
              ),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.send),
            tooltip: 'Send',
            onPressed: _thread.canSend ? _send : null,
          ),
        ],
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  final ChatMessage message;
  final bool isMine;

  const _MessageBubble({required this.message, required this.isMine});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Align(
      alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.75,
        ),
        decoration: BoxDecoration(
          color: isMine
              ? colors.primaryContainer
              : colors.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(message.text),
            const SizedBox(height: 2),
            Text(
              formatChatTime(message.createdAt),
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}
