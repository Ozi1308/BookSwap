// Runs the whole app on a device or emulator, with fakes instead of Firebase:
//   flutter test integration_test
import 'dart:async';

import 'package:bookswap/chat/chat_logic.dart';
import 'package:bookswap/chat/chat_repository.dart';
import 'package:bookswap/main.dart';
import 'package:bookswap/notifications/push_registration.dart';
import 'package:bookswap/notifications/push_service.dart';
import 'package:bookswap/providers/book_provider.dart';
import 'package:bookswap/providers/chat_provider.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:provider/provider.dart';

import '../test/fakes/fake_book_provider.dart';
import '../test/fakes/fake_chat_repository.dart';
import '../test/fakes/fake_push.dart';

const _seller = 'sellerAb12';
const _chat = Chat(
  id: 'book_1_buyerCd34',
  bookId: 'book_1',
  bookTitle: 'Digital Design',
  sellerId: _seller,
  buyerId: 'buyerCd34',
  lastMessage: 'Is it available?',
);
const _push = PushMessage(
  title: 'New message about Digital Design',
  chatId: 'book_1_buyerCd34',
);

class _FakeUser extends Fake implements User {
  @override
  String get uid => _seller;
}

/// Signs in without Firebase.
class _SignInBookProvider extends FakeBookProvider {
  final StreamController<String?> uids;

  _SignInBookProvider(this.uids) : super([testBook(ownerId: _seller)]);

  @override
  Future<bool> signIn(String email, String password) async {
    currentUser = _FakeUser();
    uids.add(_seller);
    return true;
  }

  @override
  Future<void> signOut() async {
    currentUser = null;
    uids.add(null);
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  late FakeChatRepository chats;
  late FakePushService push;
  late FakePushTokenStore tokens;

  Future<void> startAndSignIn(WidgetTester tester) async {
    chats = FakeChatRepository();
    push = FakePushService();
    tokens = FakePushTokenStore();
    final uids = StreamController<String?>.broadcast();
    addTearDown(uids.close);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<BookProvider>(
            create: (_) => _SignInBookProvider(uids),
          ),
          Provider<ChatRepository>.value(value: chats),
          ChangeNotifierProvider<ChatProvider>(
            lazy: false,
            create: (_) =>
                ChatProvider(repository: chats, uidChanges: uids.stream),
          ),
          Provider<PushRegistration>(
            create: (_) => PushRegistration(
              service: push,
              store: tokens,
              uidChanges: uids.stream,
            ),
            dispose: (_, registration) => registration.dispose(),
          ),
        ],
        child: const BookSwapView(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).first, 'seller@example.com');
    await tester.enterText(find.byType(TextField).last, 'not-a-real-password');
    await tester.tap(find.text('Sign In'));
    await tester.pumpAndSettle();
    expect(find.text('BookSwap Listings'), findsOneWidget);
    expect(tokens.tokens[_seller], {'token_1'});
  }

  Future<void> loadChat(WidgetTester tester) async {
    // The chat shows a progress indicator, so pumpAndSettle would not end.
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    chats.emitChat(_chat, isOnServer: true);
    await tester.pump();
    await tester.pump();
    chats.messageWatches.last.events.add([
      ChatMessage(
        id: 'm1',
        senderId: _chat.buyerId,
        text: _chat.lastMessage,
        createdAt: DateTime(2027),
      ),
    ]);
    await tester.pumpAndSettle();
  }

  testWidgets('seller gets a push, opens the chat and answers', (tester) async {
    await startAndSignIn(tester);

    push.foreground.add(_push);
    await tester.pumpAndSettle();
    expect(find.text(_push.title), findsOneWidget);

    await tester.tap(find.text('Open'));
    await loadChat(tester);
    expect(find.text('Is it available?'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Yes, it is.');
    await tester.pump();
    await tester.tap(find.byTooltip('Send'));
    await tester.pumpAndSettle();
    expect(chats.sends.single.chatId, _chat.id);
    expect(chats.sends.single.text, 'Yes, it is.');

    // No message bar for the chat that is already open.
    push.foreground.add(_push);
    await tester.pumpAndSettle();
    expect(find.text(_push.title), findsNothing);
  });

  testWidgets('a tapped notification opens the chat; sign-out removes the token',
      (tester) async {
    await startAndSignIn(tester);

    push.opened.add(_push);
    await loadChat(tester);
    expect(find.text('Is it available?'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Sign out'));
    await tester.pumpAndSettle();
    expect(find.text('BookSwap Sign In'), findsOneWidget);
    expect(tokens.tokens[_seller], isEmpty);
    expect(push.deleted, isTrue);
  });
}
