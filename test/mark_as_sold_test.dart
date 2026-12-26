// "Mark as sold" and the "Sold" label on the book details page.
import 'dart:async';

import 'package:bookswap/providers/book_provider.dart';
import 'package:bookswap/providers/chat_provider.dart';
import 'package:bookswap/screens/book_detail_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'fakes/fake_book_provider.dart';
import 'fakes/fake_chat_repository.dart';

void main() {
  final markButton = find.widgetWithText(FilledButton, 'Mark as sold');
  final messageButton = find.text('Message seller');
  final soldLabel = find.text('Sold');

  Future<FakeBookProvider> openBook(
    WidgetTester tester, {
    required String? uid,
    bool sold = false,
  }) async {
    final provider = FakeBookProvider([testBook(ownerId: 'seller', sold: sold)]);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<BookProvider>(create: (_) => provider),
          ChangeNotifierProvider<ChatProvider>(
            create: (_) => ChatProvider(
              repository: FakeChatRepository(),
              uidChanges: const Stream<String?>.empty(),
              initialUid: uid,
            ),
          ),
        ],
        child: const MaterialApp(home: BookDetailScreen(bookId: 'book_1')),
      ),
    );
    expect(find.text('Digital Design'), findsOneWidget);
    return provider;
  }

  Future<void> tapAndConfirm(WidgetTester tester) async {
    await tester.tap(markButton);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();
  }

  testWidgets('only the owner sees the button', (tester) async {
    await openBook(tester, uid: 'seller');
    expect(markButton, findsOneWidget);
    expect(soldLabel, findsNothing);
  });

  testWidgets('a buyer does not see the button', (tester) async {
    await openBook(tester, uid: 'buyer');
    expect(markButton, findsNothing);
    expect(messageButton, findsOneWidget);
  });

  testWidgets('a signed-out user does not see the button', (tester) async {
    await openBook(tester, uid: null);
    expect(markButton, findsNothing);
  });

  testWidgets('a sold listing has a label and no "Message seller"',
      (tester) async {
    await openBook(tester, uid: 'buyer', sold: true);
    expect(soldLabel, findsOneWidget);
    expect(messageButton, findsNothing);
  });

  testWidgets('a sold listing cannot be marked again', (tester) async {
    await openBook(tester, uid: 'seller', sold: true);
    expect(soldLabel, findsOneWidget);
    expect(markButton, findsNothing);
  });

  testWidgets('confirming marks the listing as sold', (tester) async {
    final provider = await openBook(tester, uid: 'seller');
    await tapAndConfirm(tester);
    expect(provider.markedAsSold, ['book_1']);
    expect(soldLabel, findsOneWidget);
    expect(markButton, findsNothing);
  });

  testWidgets('cancelling changes nothing', (tester) async {
    final provider = await openBook(tester, uid: 'seller');
    await tester.tap(markButton);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(provider.markedAsSold, isEmpty);
    expect(markButton, findsOneWidget);
  });

  testWidgets('is disabled while saving; a failure shows an error',
      (tester) async {
    final provider = await openBook(tester, uid: 'seller');
    final result = provider.markAsSoldResult = Completer<bool>();
    await tapAndConfirm(tester);
    final savingButton = find.widgetWithText(FilledButton, 'Saving...');
    expect(tester.widget<FilledButton>(savingButton).onPressed, isNull);

    result.complete(false);
    await tester.pumpAndSettle();
    expect(find.text(kMarkAsSoldError), findsOneWidget);
    expect(soldLabel, findsNothing);
    expect(tester.widget<FilledButton>(markButton).onPressed, isNotNull);
  });
}
