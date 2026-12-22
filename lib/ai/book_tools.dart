// The two tools of the Track B price agent:
//   1. lookupBook: public book metadata from the Google Books API.
//   2. searchSimilarListings: similar BookSwap listings + a code-computed range.
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:http/http.dart' as http;

import 'price_rules.dart';

/// Where the similar-listings tool reads listings from.
abstract class ListingSource {
  Future<List<ListingRecord>> fetchAll();
}

/// Real listings from the `books` collection. Only title, edition, condition
/// and price are copied, so the LLM never sees e-mails or user ids.
class FirestoreListingSource implements ListingSource {
  final FirebaseFirestore firestore;

  FirestoreListingSource({FirebaseFirestore? firestore})
      : firestore = firestore ?? FirebaseFirestore.instance;

  @override
  Future<List<ListingRecord>> fetchAll() async {
    final snapshot = await firestore.collection('books').limit(300).get();
    return snapshot.docs
        .map((doc) => ListingRecord.fromJson(doc.data()))
        .toList();
  }
}

/// Fixed listings for the evaluation, so the expected answers do not change
/// when real users add listings.
class FixtureListingSource implements ListingSource {
  final List<ListingRecord> listings;

  FixtureListingSource(this.listings);

  factory FixtureListingSource.fromJsonString(String jsonText) {
    final decoded = jsonDecode(jsonText) as List<dynamic>;
    return FixtureListingSource(
      decoded
          .map((e) => ListingRecord.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
    );
  }

  @override
  Future<List<ListingRecord>> fetchAll() async => listings;
}

/// Runs the similar-listings tool and returns the JSON that goes back to the
/// model. The range is computed here, in code, never by the model.
Future<Map<String, Object?>> searchSimilarListingsTool(
  ListingSource source, {
  required String title,
  required String edition,
  required String condition,
}) async {
  final all = await source.fetchAll();
  final similar = findSimilar(all, title, edition);
  final estimate = estimatePrice(similar, condition);
  return <String, Object?>{
    'listingCount': similar.length,
    // At most 10 examples go to the model; titles are user data.
    'listings': similar.take(10).map((l) => l.toJson()).toList(),
    'priceRange': estimate == null
        ? null
        : <String, Object?>{
            'minPrice': estimate.minPrice,
            'maxPrice': estimate.maxPrice,
            'currency': 'TL',
            'condition': condition,
          },
    'note': estimate == null
        ? 'Not enough similar listings (need at least $kMinSimilarListings). '
            'Do not give a price.'
        : 'Range computed by BookSwap from ${estimate.listingCount} similar listings.',
  };
}

/// Public book metadata from Google Books. No API key is needed for the small
/// number of requests we make.
class BookLookup {
  final http.Client client;

  BookLookup({http.Client? client}) : client = client ?? http.Client();

  Future<Map<String, Object?>> lookup(String query) async {
    final uri = Uri.https('www.googleapis.com', '/books/v1/volumes', {
      'q': query,
      'maxResults': '3',
      'printType': 'books',
    });
    try {
      final response =
          await client.get(uri).timeout(const Duration(seconds: 10));
      if (response.statusCode != 200) {
        return <String, Object?>{
          'error': 'Book lookup failed (HTTP ${response.statusCode}).',
        };
      }
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      final items = (body['items'] as List<dynamic>?) ?? <dynamic>[];
      return <String, Object?>{
        'results': items.map((item) {
          final info = Map<String, dynamic>.from(
            (item as Map)['volumeInfo'] as Map? ?? <String, dynamic>{},
          );
          return <String, Object?>{
            'title': info['title'],
            'subtitle': info['subtitle'],
            'authors': info['authors'],
            'publisher': info['publisher'],
            'publishedDate': info['publishedDate'],
          };
        }).toList(),
        'source': 'Google Books API',
      };
    } catch (e) {
      return <String, Object?>{'error': 'Book lookup failed: $e'};
    }
  }
}
