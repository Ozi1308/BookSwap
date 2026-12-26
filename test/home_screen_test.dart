import 'package:bookswap/providers/book_provider.dart';
import 'package:bookswap/screens/home_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'fakes/fake_book_provider.dart';

void main() {
  Future<void> openHome(WidgetTester tester, List<BookListing> books) async {
    await tester.pumpWidget(
      ChangeNotifierProvider<BookProvider>(
        create: (_) => FakeBookProvider(books),
        child: const MaterialApp(home: HomeScreen()),
      ),
    );
  }

  final books = [
    testBook(id: 'book_1', ownerId: 'seller'),
    testBook(
      id: 'book_2',
      ownerId: 'seller',
      title: 'Calculus',
      author: 'Stewart',
    ),
  ];

  testWidgets('filters by title and author while typing', (tester) async {
    await openHome(tester, books);
    expect(find.text('Digital Design'), findsOneWidget);
    expect(find.text('Calculus'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'calc');
    await tester.pump();
    expect(find.text('Digital Design'), findsNothing);
    expect(find.text('Calculus'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'MANO');
    await tester.pump();
    expect(find.text('Digital Design'), findsOneWidget);
    expect(find.text('Calculus'), findsNothing);
  });

  testWidgets('says when nothing matches, and can be cleared', (tester) async {
    await openHome(tester, books);
    expect(find.byTooltip('Clear search'), findsNothing);

    await tester.enterText(find.byType(TextField), 'physics');
    await tester.pump();
    expect(find.text('No listings match your search.'), findsOneWidget);

    await tester.tap(find.byTooltip('Clear search'));
    await tester.pump();
    expect(find.text('Digital Design'), findsOneWidget);
    expect(find.text('Calculus'), findsOneWidget);
  });

  testWidgets('shows "Sold" only on sold listings', (tester) async {
    await openHome(tester, [
      ...books,
      testBook(id: 'book_3', ownerId: 'seller', title: 'Physics', sold: true),
    ]);
    expect(find.text('Sold'), findsOneWidget);
    expect(
      find.descendant(
        of: find.widgetWithText(ListTile, 'Physics'),
        matching: find.text('Sold'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('has no search box without listings', (tester) async {
    await openHome(tester, const []);
    expect(
      find.text('No textbook listings yet. Tap + to add one.'),
      findsOneWidget,
    );
    expect(find.byType(TextField), findsNothing);
  });
}
