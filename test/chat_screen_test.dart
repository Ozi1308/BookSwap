import 'dart:async';

import 'package:bookswap/chat/chat_logic.dart';
import 'package:bookswap/chat/chat_repository.dart';
import 'package:bookswap/providers/chat_provider.dart';
import 'package:bookswap/screens/chat_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'fakes/fake_chat_repository.dart';

const _seller = 'seller9xYz';
const _buyer = 'buyerAb12';
const _chatId = 'book_1_$_buyer';
const _emptyText = 'No messages yet. Say hello!';
const _tooLongError = 'Messages can have at most 1000 characters.';

const _listing =
    ChatListing(bookId: 'book_1', title: 'Digital Design', ownerId: _seller);

final _chat = Chat(
  id: _chatId,
  bookId: 'book_1',
  bookTitle: 'Digital Design',
  sellerId: _seller,
  buyerId: _buyer,
  lastMessage: 'hello',
  updatedAt: DateTime(2020),
);

void main() {
  late FakeChatRepository repository;

  setUp(() => repository = FakeChatRepository());

  /// Delivers stream events and builds. pumpAndSettle would never end while a
  /// progress indicator is on the screen.
  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump();
  }

  Future<void> openScreen(
    WidgetTester tester, {
    String? uid = _buyer,
    Stream<String?> uidChanges = const Stream<String?>.empty(),
  }) async {
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<ChatRepository>.value(value: repository),
          ChangeNotifierProvider<ChatProvider>(
            create: (_) => ChatProvider(
              repository: repository,
              uidChanges: uidChanges,
              initialUid: uid,
            ),
          ),
        ],
        child: const MaterialApp(home: ChatScreen(chatId: _chatId)),
      ),
    );
  }

  Future<void> openNewChat(
    WidgetTester tester, {
    ChatListing? listing = _listing,
  }) async {
    await openScreen(tester);
    repository.emitChat(null, isOnServer: false);
    await settle(tester);
    repository.fetches.single.answer.complete(listing);
    await settle(tester);
  }

  Future<void> openExistingChat(
    WidgetTester tester, {
    List<ChatMessage> messages = const [],
  }) async {
    await openScreen(tester);
    repository.emitChat(_chat, isOnServer: true);
    await settle(tester);
    repository.messageWatches.single.events.add(messages);
    await settle(tester);
  }

  final sendButton = find.widgetWithIcon(IconButton, Icons.send);

  bool canTapSend(WidgetTester tester) =>
      tester.widget<IconButton>(sendButton).onPressed != null;

  String typedText(WidgetTester tester) =>
      tester.widget<TextField>(find.byType(TextField)).controller!.text;

  Future<void> send(WidgetTester tester, String text) async {
    await tester.enterText(find.byType(TextField), text);
    await tester.tap(sendButton);
    await settle(tester);
  }

  testWidgets('signed out: asks to sign in and loads no chat', (tester) async {
    await openScreen(tester, uid: null);
    expect(find.text('Please sign in to see this chat.'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    expect(repository.chatWatches, isEmpty);
  });

  testWidgets('sign-out while the chat is open closes the chat',
      (tester) async {
    final uids = StreamController<String?>();
    await openScreen(tester, uidChanges: uids.stream);
    expect(repository.chatWatches.single.isActive, isTrue);
    uids.add(null);
    await settle(tester);
    expect(find.text('Please sign in to see this chat.'), findsOneWidget);
    expect(repository.chatWatches.single.isActive, isFalse);
  });

  testWidgets('loading, then a new chat with the empty-state text',
      (tester) async {
    await openScreen(tester);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text(_emptyText), findsNothing);
    expect(canTapSend(tester), isFalse);

    repository.emitChat(null, isOnServer: false);
    await settle(tester);
    repository.fetches.single.answer.complete(_listing);
    await settle(tester);
    expect(find.text(_emptyText), findsOneWidget);
    expect(find.text('Digital Design'), findsOneWidget);
    expect(find.text('Seller 9xYz'), findsOneWidget);
    expect(canTapSend(tester), isTrue);
    expect(repository.writeCount, 0);
  });

  testWidgets('shows messages with their time, oldest at the top',
      (tester) async {
    await openExistingChat(
      tester,
      messages: [
        ChatMessage(
          id: '1',
          senderId: _buyer,
          text: 'Is it available?',
          createdAt: DateTime(2020, 2, 3, 9, 5),
        ),
        ChatMessage(
          id: '2',
          senderId: _seller,
          text: 'Yes',
          createdAt: DateTime(2020, 2, 3, 9, 6),
        ),
        const ChatMessage(id: '3', senderId: _buyer, text: 'Great'),
      ],
    );
    expect(find.text('03.02.2020 09:05'), findsOneWidget);
    expect(find.text('03.02.2020 09:06'), findsOneWidget);
    expect(find.text('Sending...'), findsOneWidget);

    final question = tester.getCenter(find.text('Is it available?'));
    final answer = tester.getCenter(find.text('Yes'));
    expect(question.dy, lessThan(answer.dy));
    // Own messages are on the right.
    expect(question.dx, greaterThan(answer.dx));
  });

  testWidgets('sending clears the text at once and shows "Sending..."',
      (tester) async {
    await openNewChat(tester);
    await send(tester, 'hello');
    expect(repository.starts.single.answer.isCompleted, isFalse);
    expect(typedText(tester), isEmpty);
    expect(find.text('hello'), findsOneWidget);
    expect(find.text('Sending...'), findsOneWidget);
    expect(find.text(_emptyText), findsNothing);

    repository.starts.single.answer.complete();
    repository.emitChat(_chat, isOnServer: true);
    await settle(tester);
    repository.messageWatches.single.events.add([
      ChatMessage(
        id: '1',
        senderId: _buyer,
        text: 'hello',
        createdAt: DateTime(2020),
      ),
    ]);
    await settle(tester);
    expect(find.text('hello'), findsOneWidget);
    expect(find.text('Sending...'), findsNothing);
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('a double tap on Send sends one message', (tester) async {
    await openNewChat(tester);
    await tester.enterText(find.byType(TextField), 'hello');
    await tester.tap(sendButton);
    await tester.tap(sendButton);
    await settle(tester);
    expect(repository.writeCount, 1);
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('empty or whitespace text: Send does nothing', (tester) async {
    await openNewChat(tester);
    for (final text in ['', '  \n ']) {
      await send(tester, text);
      expect(typedText(tester), text);
      expect(find.byType(SnackBar), findsNothing);
    }
    expect(repository.writeCount, 0);
    expect(find.text(_emptyText), findsOneWidget);
  });

  /// The error is shown once, above the text box, and not in a snack bar.
  void expectInlineError(WidgetTester tester, String error) {
    expect(find.text(error), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);
    expect(
      tester.getBottomLeft(find.text(error)).dy,
      lessThanOrEqualTo(tester.getTopLeft(find.byType(TextField)).dy),
    );
    expect(sendButton.hitTestable(), findsOneWidget);
  }

  testWidgets('a too long text is kept, not sent, and explained inline',
      (tester) async {
    await openNewChat(tester);
    await send(tester, 'a' * 1001);
    expectInlineError(tester, _tooLongError);
    expect(typedText(tester), 'a' * 1001);
    expect(repository.writeCount, 0);
  });

  testWidgets('editing the text clears the validation error', (tester) async {
    await openNewChat(tester);
    await send(tester, 'a' * 1001);
    expect(find.text(_tooLongError), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'a' * 1000);
    await settle(tester);
    expect(find.text(_tooLongError), findsNothing);
  });

  testWidgets('a failed message goes back into the empty text box',
      (tester) async {
    await openExistingChat(tester);
    await send(tester, 'hello');
    expect(typedText(tester), isEmpty);
    repository.sends.single.answer.completeError(Exception('unavailable'));
    await settle(tester);
    expect(typedText(tester), 'hello');
    expectInlineError(tester, kSendError);
    expect(find.text('Dismiss'), findsNothing);
  });

  testWidgets('the error of a restored message is cleared by an edit',
      (tester) async {
    await openExistingChat(tester);
    await send(tester, 'hello');
    repository.sends.single.answer.completeError(Exception('unavailable'));
    await settle(tester);
    expect(find.text(kSendError), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'hello!');
    await settle(tester);
    expect(find.text(kSendError), findsNothing);
    expect(typedText(tester), 'hello!');
  });

  testWidgets('the error of a restored message is cleared by a new send',
      (tester) async {
    await openExistingChat(tester);
    await send(tester, 'hello');
    repository.sends.single.answer.completeError(Exception('unavailable'));
    await settle(tester);
    expect(find.text(kSendError), findsOneWidget);
    await tester.tap(sendButton);
    await settle(tester);
    expect(find.text(kSendError), findsNothing);
    expect(typedText(tester), isEmpty);
    expect(repository.sends.last.text, 'hello');
    expect(repository.writeCount, 2);
  });

  testWidgets('errors do not overflow when the keyboard leaves little space',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(640, 360);
    tester.view.viewInsets = const FakeViewPadding(bottom: 200);
    addTearDown(tester.view.reset);

    // An overflow fails the test by itself.
    await openNewChat(tester);
    await send(tester, 'first');
    await tester.enterText(find.byType(TextField), 'a\n' * 600);
    repository.starts.single.answer.completeError(const ChatDeniedException());
    await settle(tester);
    repository.fetches.last.answer.complete(_listing);
    await settle(tester);
    await tester.tap(sendButton);
    await settle(tester);
    expect(find.text('first'), findsOneWidget);
    expect(find.text(_tooLongError), findsOneWidget);
    expect(sendButton.hitTestable(), findsOneWidget);
  });

  testWidgets('a failed message does not overwrite newer typing',
      (tester) async {
    final copied = <Object?>[];
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        copied.add((call.arguments as Map)['text']);
      }
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );

    await openExistingChat(tester);
    await send(tester, 'first');
    await send(tester, 'second');
    await tester.enterText(find.byType(TextField), 'newer');
    repository.sends[0].answer.completeError(Exception('unavailable'));
    await settle(tester);
    repository.sends[1].answer.completeError(Exception('unavailable'));
    await settle(tester);

    // One notice at a time, oldest first.
    expect(typedText(tester), 'newer');
    expect(find.text(kSendError), findsOneWidget);
    expect(find.text('first'), findsOneWidget);
    expect(find.text('second'), findsNothing);

    await tester.tap(find.text('Copy'));
    await settle(tester);
    expect(copied, ['first']);

    await tester.tap(find.text('Dismiss'));
    await settle(tester);
    expect(find.text('first'), findsNothing);
    expect(find.text('second'), findsOneWidget);

    await tester.tap(find.text('Dismiss'));
    await settle(tester);
    expect(find.text('second'), findsNothing);
    expect(find.text(kSendError), findsNothing);
    expect(typedText(tester), 'newer');
  });

  testWidgets('a missing listing shows the error, not the empty-state text',
      (tester) async {
    await openNewChat(tester, listing: null);
    expect(find.text(kListingGoneError), findsOneWidget);
    expect(find.text(_emptyText), findsNothing);
    expect(canTapSend(tester), isFalse);
  });

  testWidgets('a refused first message keeps the error after the reload',
      (tester) async {
    await openNewChat(tester);
    await send(tester, 'hello');
    repository.starts.single.answer.completeError(const ChatDeniedException());
    await settle(tester);
    expect(typedText(tester), 'hello');
    expect(canTapSend(tester), isFalse);

    repository.fetches.last.answer.complete(_listing);
    await settle(tester);
    // Only at the top of the page, not again above the text box.
    expect(find.text(kListingGoneError), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);
    expect(find.text(_emptyText), findsNothing);
    expect(canTapSend(tester), isTrue);
  });

  testWidgets('a failed notice does not repeat the error of the page',
      (tester) async {
    await openNewChat(tester);
    await send(tester, 'hello');
    await tester.enterText(find.byType(TextField), 'newer');
    repository.starts.single.answer.completeError(const ChatDeniedException());
    await settle(tester);
    expect(find.text(kListingGoneError), findsOneWidget);
    expect(find.text('Message not sent:'), findsOneWidget);
    expect(find.text('hello'), findsOneWidget);
    expect(typedText(tester), 'newer');
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('a message that fails after leaving the screen is ignored',
      (tester) async {
    await openNewChat(tester);
    await send(tester, 'hello');
    await tester.pumpWidget(const SizedBox());
    repository.starts.single.answer.completeError(const ChatDeniedException());
    await settle(tester);
    expect(tester.takeException(), isNull);
    expect(repository.chatWatches.single.isActive, isFalse);
  });
}
