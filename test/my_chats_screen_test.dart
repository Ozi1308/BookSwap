import 'package:bookswap/chat/chat_logic.dart';
import 'package:bookswap/providers/chat_provider.dart';
import 'package:bookswap/screens/my_chats_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'fakes/fake_chat_repository.dart';

const _me = 'meAb12';

final _buying = Chat(
  id: 'book_1_$_me',
  bookId: 'book_1',
  bookTitle: 'Digital Design',
  sellerId: 'seller9xYz',
  buyerId: _me,
  lastMessage: 'Is it available?',
  updatedAt: DateTime(2020, 2, 3, 9, 5),
);

final _selling = Chat(
  id: 'book_2_buyerCd34',
  bookId: 'book_2',
  bookTitle: 'Clean Code',
  sellerId: _me,
  buyerId: 'buyerCd34',
  lastMessage: 'Thanks',
  updatedAt: DateTime(2020, 2, 4, 10, 0),
);

void main() {
  late FakeChatRepository repository;

  setUp(() => repository = FakeChatRepository());

  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump();
  }

  Future<void> openScreen(WidgetTester tester, {String? uid = _me}) async {
    final router = GoRouter(
      initialLocation: '/chats',
      routes: [
        GoRoute(
          path: '/chats',
          builder: (context, state) => const MyChatsScreen(),
        ),
        GoRoute(
          path: '/chats/:chatId',
          builder: (context, state) =>
              Text('opened ${state.pathParameters['chatId']}'),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ChangeNotifierProvider<ChatProvider>(
        create: (_) => ChatProvider(
          repository: repository,
          uidChanges: const Stream<String?>.empty(),
          initialUid: uid,
        ),
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await settle(tester);
  }

  testWidgets('signed out: asks to sign in', (tester) async {
    await openScreen(tester, uid: null);
    expect(find.text('Please sign in to see your chats.'), findsOneWidget);
    expect(repository.chatListWatches, isEmpty);
  });

  testWidgets('loading, then an empty list', (tester) async {
    await openScreen(tester);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    repository.chatListWatches.single.events.add([]);
    await settle(tester);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.textContaining('No chats yet.'), findsOneWidget);
  });

  testWidgets('lists the chats, newest first', (tester) async {
    await openScreen(tester);
    repository.chatListWatches.single.events.add([_buying, _selling]);
    await settle(tester);
    expect(find.byType(ListTile), findsNWidgets(2));
    expect(find.text('Seller 9xYz · Is it available?'), findsOneWidget);
    expect(find.text('Buyer Cd34 · Thanks'), findsOneWidget);
    expect(find.text('03.02.2020 09:05'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Clean Code')).dy,
      lessThan(tester.getTopLeft(find.text('Digital Design')).dy),
    );
  });

  testWidgets('a tap opens the chat', (tester) async {
    await openScreen(tester);
    repository.chatListWatches.single.events.add([_buying]);
    await settle(tester);
    await tester.tap(find.text('Digital Design'));
    await tester.pumpAndSettle();
    expect(find.text('opened book_1_$_me'), findsOneWidget);
  });

  testWidgets('an error offers "Try again", which reloads the list',
      (tester) async {
    await openScreen(tester);
    repository.chatListWatches.single.events.addError(Exception('offline'));
    await settle(tester);
    expect(find.text(kChatsLoadError), findsOneWidget);
    expect(find.textContaining('No chats yet.'), findsNothing);

    await tester.tap(find.text('Try again'));
    await settle(tester);
    expect(find.text(kChatsLoadError), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(repository.chatListWatches, hasLength(2));

    repository.chatListWatches.last.events.add([_buying]);
    await settle(tester);
    expect(find.text('Digital Design'), findsOneWidget);
  });
}
