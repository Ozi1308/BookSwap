import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

const String kMarkAsSoldError =
    'Could not mark this book as sold. Please try again.';

class BookListing {
  final String id;
  final String title;
  final String author;
  final String edition;
  final String condition;
  final double price;
  final String ownerId;
  final bool sold;

  BookListing({
    required this.id,
    required this.title,
    required this.author,
    required this.edition,
    required this.condition,
    required this.price,
    required this.ownerId,
    this.sold = false,
  });

  factory BookListing.fromDoc(DocumentSnapshot doc) {
    final raw = doc.data();
    final data = raw is Map
        ? Map<String, dynamic>.from(raw)
        : <String, dynamic>{};
    final rawPrice = data['price'];
    return BookListing(
      id: doc.id,
      title: (data['title'] ?? '').toString(),
      author: (data['author'] ?? '').toString(),
      edition: (data['edition'] ?? '').toString(),
      condition: (data['condition'] ?? 'Good').toString(),
      price: rawPrice is num ? rawPrice.toDouble() : 0.0,
      ownerId: (data['ownerId'] ?? '').toString(),
      sold: data['sold'] == true,
    );
  }

  BookListing asSold() => BookListing(
        id: id,
        title: title,
        author: author,
        edition: edition,
        condition: condition,
        price: price,
        ownerId: ownerId,
        sold: true,
      );
}

class BookProvider extends ChangeNotifier {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  User? get currentUser => _auth.currentUser;

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  String? _errorMessage;
  String? get errorMessage => _errorMessage;

  List<BookListing> _books = <BookListing>[];
  List<BookListing> get books => _books;

  BookProvider() {
    _auth.authStateChanges().listen((user) {
      if (user != null) {
        fetchBooks();
      } else {
        _books = <BookListing>[];
        notifyListeners();
      }
    });
  }

  Future<bool> signIn(String email, String password) async {
    return _runAuthAction(
      () => _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      ),
    );
  }

  Future<bool> register(String email, String password) async {
    return _runAuthAction(
      () => _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      ),
    );
  }

  Future<void> signOut() async {
    await _auth.signOut();
  }

  Future<bool> _runAuthAction(Future<UserCredential> Function() action) async {
    _setLoading(true);
    _errorMessage = null;
    try {
      await action();
      await fetchBooks();
      return true;
    } on FirebaseAuthException catch (e) {
      _errorMessage = e.message ?? 'Authentication failed.';
      return false;
    } catch (e) {
      _errorMessage = 'Unexpected error: $e';
      return false;
    } finally {
      _setLoading(false);
    }
  }

  Future<void> fetchBooks() async {
    _setLoading(true);
    _errorMessage = null;
    try {
      final snapshot = await _firestore
          .collection('books')
          .orderBy('createdAt', descending: true)
          .get();
      _books = snapshot.docs.map(BookListing.fromDoc).toList();
    } catch (e) {
      _errorMessage = 'Failed to load books: $e';
    } finally {
      _setLoading(false);
    }
  }

  Future<bool> addBook({
    required String title,
    required String author,
    required String edition,
    required String condition,
    required double price,
  }) async {
    final user = _auth.currentUser;
    if (user == null) {
      _errorMessage = 'You must be signed in to post a book.';
      notifyListeners();
      return false;
    }

    _setLoading(true);
    _errorMessage = null;
    try {
      await _firestore.collection('books').add(<String, dynamic>{
        'title': title.trim(),
        'author': author.trim(),
        'edition': edition.trim(),
        'condition': condition.trim(),
        'price': price,
        'ownerId': user.uid,
        'ownerEmail': user.email ?? '',
        'createdAt': FieldValue.serverTimestamp(),
      });
      await fetchBooks();
      return true;
    } catch (e) {
      _errorMessage = 'Failed to add book: $e';
      return false;
    } finally {
      _setLoading(false);
    }
  }

  /// Returns false if the server refused the write. While offline it completes
  /// only after the phone reconnects.
  Future<bool> markAsSold(String bookId) async {
    try {
      await _firestore.collection('books').doc(bookId).update(<String, dynamic>{
        'sold': true,
        'soldAt': FieldValue.serverTimestamp(),
      });
    } catch (_) {
      return false;
    }
    _books = [
      for (final book in _books) book.id == bookId ? book.asSold() : book,
    ];
    notifyListeners();
    return true;
  }

  BookListing? findBookById(String id) {
    try {
      return _books.firstWhere((book) => book.id == id);
    } catch (_) {
      return null;
    }
  }

  void _setLoading(bool value) {
    _isLoading = value;
    notifyListeners();
  }
}