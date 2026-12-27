import 'dart:async';

import 'package:bookswap/providers/book_provider.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

/// The real BookProvider reads FirebaseAuth.instance when it is created, so
/// screen tests use this one.
class FakeBookProvider extends ChangeNotifier implements BookProvider {
  @override
  List<BookListing> books;

  /// The ids passed to [markAsSold].
  final List<String> markedAsSold = <String>[];

  /// Set this to delay or refuse [markAsSold]. By default it succeeds.
  Completer<bool>? markAsSoldResult;

  FakeBookProvider([this.books = const <BookListing>[]]);

  @override
  User? currentUser;

  @override
  bool get isLoading => false;

  @override
  String? get errorMessage => null;

  @override
  BookListing? findBookById(String id) {
    for (final book in books) {
      if (book.id == id) return book;
    }
    return null;
  }

  @override
  Future<void> fetchBooks() async {}

  @override
  Future<void> signOut() async {}

  @override
  Future<bool> signIn(String email, String password) async => false;

  @override
  Future<bool> register(String email, String password) async => false;

  @override
  Future<bool> addBook({
    required String title,
    required String author,
    required String edition,
    required String condition,
    required double price,
  }) async =>
      false;

  @override
  Future<bool> markAsSold(String bookId) async {
    markedAsSold.add(bookId);
    final saved = await (markAsSoldResult?.future ?? Future.value(true));
    if (!saved) return false;
    books = [
      for (final book in books) book.id == bookId ? book.asSold() : book,
    ];
    notifyListeners();
    return true;
  }
}

BookListing testBook({
  String id = 'book_1',
  required String ownerId,
  String title = 'Digital Design',
  String author = 'Mano',
  bool sold = false,
}) =>
    BookListing(
      id: id,
      title: title,
      author: author,
      edition: '6th',
      condition: 'Good',
      price: 500,
      ownerId: ownerId,
      sold: sold,
    );
