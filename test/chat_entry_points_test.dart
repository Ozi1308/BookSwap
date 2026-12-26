// The two ways into the chats: the book details page and the home screen.
import 'package:bookswap/providers/book_provider.dart';
import 'package:bookswap/providers/chat_provider.dart';
import 'package:bookswap/screens/book_detail_screen.dart';
import 'package:bookswap/screens/home_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'fakes/fake_book_provider.dart';
import 'fakes/fake_chat_repository.dart';

void main() {
  late FakeChatRepository repository;

  setUp(() => repository = FakeChatRepository());

  Future<void> openApp(
    WidgetTester tester, {
    required String location,
    String? uid,
    List<BookListing> books = const [],
  }) async {
    final router = GoRouter(
      initialLocation: location,
      routes: [
        GoRoute(
          path: '/home',
          builder: (context, state) => const HomeScreen(),
        ),
        GoRoute(
          path: '/book/:id',
          builder: (context, state) =>
              BookDetailScreen(bookId: state.pathParameters['id']!),
        ),
        GoRoute(
          path: '/chats',
          builder: (context, state) => const Text('chat list'),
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
      MultiProvider(
        providers: [
          ChangeNotifierProvider<BookProvider>(
            create: (_) => FakeBookProvider(books),
          ),
          ChangeNotifierProvider<ChatProvider>(
            create: (_) => ChatProvider(
              repository: repository,
              uidChanges: const Stream<String?>.empty(),
              initialUid: uid,
            ),
          ),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
  }

  group('"Message seller" on the book details page', () {
    final button = find.text('Message seller');

    Future<void> openBook(
      WidgetTester tester, {
      required String? uid,
      required String ownerId,
    }) async {
      await openApp(
        tester,
        location: '/book/book_1',
        uid: uid,
        books: [testBook(ownerId: ownerId)],
      );
      // The page itself is there, so a missing button means it is hidden.
      expect(find.text('Digital Design'), findsOneWidget);
    }

    testWidgets("opens the chat on another user's listing", (tester) async {
      await openBook(tester, uid: 'buyer', ownerId: 'seller');
      expect(button, findsOneWidget);
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(find.text('opened book_1_buyer'), findsOneWidget);
      expect(repository.writeCount, 0);
    });

    testWidgets('is hidden on your own listing', (tester) async {
      await openBook(tester, uid: 'seller', ownerId: 'seller');
      expect(button, findsNothing);
    });

    testWidgets('is hidden when signed out', (tester) async {
      await openBook(tester, uid: null, ownerId: 'seller');
      expect(button, findsNothing);
    });

    // BookListing.fromDoc turns a missing ownerId into an empty one.
    testWidgets('is hidden when the listing has no owner id', (tester) async {
      await openBook(tester, uid: 'buyer', ownerId: '');
      expect(button, findsNothing);
    });

    testWidgets('is hidden when the listing is not found', (tester) async {
      await openApp(tester, location: '/book/gone', uid: 'buyer');
      expect(find.text('Listing not found.'), findsOneWidget);
      expect(button, findsNothing);
    });
  });

  testWidgets('"My chats" on the home screen opens the chat list',
      (tester) async {
    await openApp(tester, location: '/home', uid: 'buyer');
    await tester.tap(find.byTooltip('My chats'));
    await tester.pumpAndSettle();
    expect(find.text('chat list'), findsOneWidget);
  });
}
