import 'dart:async';

import 'package:flutter/foundation.dart';

import '../chat/chat_logic.dart';
import '../chat/chat_repository.dart';

const String kChatsLoadError = 'Could not load your chats. Please try again.';
const String kChatOpenError =
    'Could not open this chat. Please go back and try again.';
const String kMessagesLoadError =
    'Could not load the messages. Please go back and try again.';
const String kListingGoneError = 'This listing may no longer be available.';
const String kSendError = 'Your message was not sent. Please try again.';

/// The signed-in user and their chat list.
class ChatProvider extends ChangeNotifier {
  final ChatRepository _repository;
  StreamSubscription<String?>? _uidSub;
  StreamSubscription<List<Chat>>? _chatsSub;

  String? _uid;
  String? get uid => _uid;

  /// Newest first.
  List<Chat> _chats = const <Chat>[];
  List<Chat> get chats => _chats;

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  String? _errorMessage;
  String? get errorMessage => _errorMessage;

  ChatProvider({
    required this._repository,
    required Stream<String?> uidChanges,
    String? initialUid,
  }) : _uid = initialUid {
    _subscribe();
    _uidSub = uidChanges.listen((uid) {
      if (uid == _uid) return;
      _uid = uid;
      _subscribe();
      notifyListeners();
    });
  }

  /// Loads the list again after an error.
  void retry() {
    _subscribe();
    notifyListeners();
  }

  /// Drops the previous user's data and listens to the current user's chats.
  void _subscribe() {
    unawaited(_chatsSub?.cancel());
    _chatsSub = null;
    _chats = const <Chat>[];
    _errorMessage = null;
    final uid = _uid;
    _isLoading = uid != null;
    if (uid == null) return;
    _chatsSub = _repository.watchChats(uid).listen(
      (chats) {
        _chats = sortChats(chats);
        _isLoading = false;
        _errorMessage = null;
        notifyListeners();
      },
      onError: (Object _) {
        _isLoading = false;
        _errorMessage = kChatsLoadError;
        notifyListeners();
      },
    );
  }

  @override
  void dispose() {
    unawaited(_uidSub?.cancel());
    unawaited(_chatsSub?.cancel());
    super.dispose();
  }
}

/// One open chat of one user. The chat screen creates it and disposes it.
class ChatThreadController extends ChangeNotifier {
  final ChatRepository _repository;
  final String chatId;
  final String uid;

  StreamSubscription<ChatSnapshot>? _chatSub;
  StreamSubscription<List<ChatMessage>>? _messagesSub;
  bool _disposed = false;

  Chat? _chat;
  bool _isOnServer = false;
  bool _chatLoaded = false;

  /// Only needed, and only loaded, while the chat does not exist.
  ChatListing? _listing;
  bool _fetchingListing = false;

  /// True after the first message was sent, until that write fails.
  bool _chatStarted = false;

  /// True after the server refused the first message, until the next try.
  bool _startDenied = false;

  List<ChatMessage>? _messages;

  /// Messages that wait for the server while [_messages] is not available.
  final List<ChatMessage> _sending = <ChatMessage>[];

  /// The entry in [_sending] that was sent before this screen was opened.
  ChatMessage? _queuedEarlier;
  int _localId = 0;

  String? _errorMessage;
  String? get errorMessage => _errorMessage;

  ChatThreadController({
    required this._repository,
    required this.chatId,
    required this.uid,
  }) {
    _chatSub = _repository.watchChat(chatId).listen(
          _onChat,
          onError: (Object _) => _fail(kChatOpenError),
        );
  }

  String get bookTitle => _chat?.bookTitle ?? _listing?.title ?? '';

  /// For example "Seller 9xYz"; empty while the chat is loading.
  String get otherLabel {
    final sellerId = _chat?.sellerId ?? _listing?.ownerId;
    if (sellerId == null) return '';
    return otherPersonLabel(
      uid: uid,
      sellerId: sellerId,
      buyerId: _chat?.buyerId ?? uid,
    );
  }

  bool get isLoading =>
      _errorMessage == null &&
      messages.isEmpty &&
      (!_chatLoaded || _fetchingListing || (_isOnServer && _messages == null));

  bool get canSend =>
      _chat != null || canMessageSeller(uid, _listing?.ownerId);

  /// Oldest first.
  List<ChatMessage> get messages =>
      _messages ?? List<ChatMessage>.unmodifiable(_sending);

  void _onChat(ChatSnapshot snapshot) {
    if (_disposed) return;
    final isFirstSnapshot = !_chatLoaded;
    _chatLoaded = true;
    // The chat was deleted in the console: the next message starts a new one.
    if (snapshot.chat == null && _isOnServer) _chatStarted = false;
    _chat = snapshot.chat;
    _isOnServer = snapshot.isOnServer;
    final chat = _chat;
    if (chat == null) {
      // An earlier first message was refused.
      _sending.remove(_queuedEarlier);
      _queuedEarlier = null;
      unawaited(_loadListing());
    } else {
      _errorMessage = null;
      _startDenied = false;
      if (isFirstSnapshot && !_isOnServer) {
        // Reopened before the server confirmed the new chat. Its messages
        // cannot be read yet, but this user wrote the last one. If several
        // messages were queued before, only the last one can be shown.
        // Nothing can be sent before the first snapshot, so this is never a
        // message from this controller.
        final queued = ChatMessage(
          id: 'queued',
          senderId: uid,
          text: chat.lastMessage,
        );
        _queuedEarlier = queued;
        _sending.add(queued);
      }
      // The rules refuse this listener before the chat is on the server, and a
      // refused listener never recovers. So start it only now, and keep it.
      if (_isOnServer && _messagesSub == null) _watchMessages();
    }
    notifyListeners();
  }

  void _watchMessages() {
    _messagesSub = _repository.watchMessages(chatId).listen(
      (messages) {
        if (_disposed) return;
        _messages = messages;
        _sending.clear();
        _queuedEarlier = null;
        _errorMessage = null;
        notifyListeners();
      },
      onError: (Object _) {
        // The next chat update tries again.
        _messagesSub = null;
        _fail(kMessagesLoadError);
      },
      cancelOnError: true,
    );
  }

  Future<void> _loadListing() async {
    if (_fetchingListing) return;
    if (_listing != null) {
      _errorMessage = _listingError;
      return;
    }
    final bookId = bookIdFromChatId(chatId, uid);
    if (bookId == null) {
      _errorMessage = kChatOpenError;
      return;
    }
    _fetchingListing = true;
    var failed = false;
    try {
      _listing = await _repository.fetchListing(bookId);
    } catch (_) {
      failed = true;
    }
    if (_disposed) return;
    _fetchingListing = false;
    if (_chat == null) {
      _errorMessage = failed && !_startDenied ? kChatOpenError : _listingError;
    }
    notifyListeners();
  }

  String? get _listingError =>
      _startDenied || !canMessageSeller(uid, _listing?.ownerId)
          ? kListingGoneError
          : null;

  /// Sends [raw] after trimming it. Returns null on success, or an error to
  /// show. While offline the result comes only after the phone reconnects, so
  /// the screen must not wait for it.
  Future<String?> send(String raw) async {
    final invalid = validateMessage(raw);
    if (invalid != null) return invalid;
    if (_disposed || !canSend) return kSendError;

    final text = raw.trim();
    final listing = _listing;
    final isFirst = _chat == null && !_chatStarted && listing != null;
    // A refused write to a chat the server does not have yet means that the
    // listing is gone.
    final isNewChat = !_isOnServer;
    final local = ChatMessage(
      id: 'local-${_localId++}',
      senderId: uid,
      text: text,
    );
    if (isFirst) {
      _chatStarted = true;
      _startDenied = false;
      _errorMessage = null;
    }
    if (_messages == null) {
      _sending.add(local);
      notifyListeners();
    }

    try {
      if (isFirst) {
        await _repository.startChat(
          listing: listing,
          buyerId: uid,
          text: text,
        );
      } else {
        await _repository.sendMessage(
          chatId: chatId,
          senderId: uid,
          text: text,
        );
      }
      return null;
    } catch (e) {
      final isDenied = e is ChatDeniedException;
      if (isFirst) _chatStarted = false;
      if (!_disposed) {
        _sending.remove(local);
        if (isFirst && isDenied && !_isOnServer) {
          // The listing was deleted or changed. Load it again, so that a retry
          // uses current values; until then [canSend] is false.
          _startDenied = true;
          _errorMessage = kListingGoneError;
          _chat = null;
          _listing = null;
          unawaited(_loadListing());
        }
        notifyListeners();
      }
      return isDenied && isNewChat ? kListingGoneError : kSendError;
    }
  }

  void _fail(String message) {
    if (_disposed) return;
    _errorMessage = message;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(_chatSub?.cancel());
    unawaited(_messagesSub?.cancel());
    super.dispose();
  }
}
