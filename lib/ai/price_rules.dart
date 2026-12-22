// Pure Dart price logic for Track B. No Flutter or Firebase imports, so it can
// be unit tested in CI. The LLM never invents a price: it only explains the
// range that this code computes from similar listings.

/// The condition options used in the listing form.
const List<String> kConditions = <String>['Like New', 'Good', 'Fair'];

/// How much a book in each condition is worth compared with a "Like New" copy.
const Map<String, double> kConditionFactor = <String, double>{
  'Like New': 1.0,
  'Good': 0.85,
  'Fair': 0.65,
};

/// Fewer similar listings than this means "not enough evidence" (P0 proposal).
const int kMinSimilarListings = 3;

/// One listing as seen by the price tool. Only these four fields are ever
/// given to the LLM: never e-mails or user ids.
class ListingRecord {
  final String title;
  final String edition;
  final String condition;
  final double price;

  const ListingRecord({
    required this.title,
    required this.edition,
    required this.condition,
    required this.price,
  });

  factory ListingRecord.fromJson(Map<String, dynamic> json) {
    final rawPrice = json['price'];
    return ListingRecord(
      title: (json['title'] ?? '').toString(),
      edition: (json['edition'] ?? '').toString(),
      condition: (json['condition'] ?? 'Good').toString(),
      price: rawPrice is num ? rawPrice.toDouble() : 0.0,
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'title': title,
        'edition': edition,
        'condition': condition,
        'price': price,
      };
}

/// A price range computed from similar listings.
class PriceEstimate {
  final int minPrice;
  final int maxPrice;
  final double median;
  final int listingCount;

  const PriceEstimate({
    required this.minPrice,
    required this.maxPrice,
    required this.median,
    required this.listingCount,
  });
}

/// Lower case, and every run of non letters/digits becomes one space.
String normalizeTitle(String text) {
  return text
      .toLowerCase()
      .replaceAll(RegExp(r'[^\p{L}\p{N}]+', unicode: true), ' ')
      .trim();
}

/// The first number in an edition string: "4th Edition" gives 4.
/// Returns null when there is no number.
int? editionNumber(String edition) {
  final match = RegExp(r'\d+').firstMatch(edition);
  return match == null ? null : int.parse(match.group(0)!);
}

/// A listing is similar when every word of the asked title appears in the
/// listing title, and (only if an edition was asked) the edition numbers match.
bool isSimilar(ListingRecord listing, String title, String edition) {
  final queryWords = normalizeTitle(title).split(' ').where((w) => w.isNotEmpty);
  if (queryWords.isEmpty) {
    return false;
  }
  final listingWords = normalizeTitle(listing.title).split(' ').toSet();
  if (!queryWords.every(listingWords.contains)) {
    return false;
  }
  final wantedEdition = editionNumber(edition);
  if (wantedEdition == null) {
    return true;
  }
  return editionNumber(listing.edition) == wantedEdition;
}

List<ListingRecord> findSimilar(
  List<ListingRecord> all,
  String title,
  String edition,
) {
  return all
      .where((l) => l.price > 0 && isSimilar(l, title, edition))
      .toList();
}

/// Rounds to the nearest 5 TL.
int roundTo5(double value) => (value / 5).round() * 5;

/// Median of the prices after converting each one to the target condition,
/// then a range of -15% / +15% around it. Null if there are fewer than
/// [kMinSimilarListings] similar listings.
PriceEstimate? estimatePrice(List<ListingRecord> similar, String condition) {
  if (similar.length < kMinSimilarListings) {
    return null;
  }
  final targetFactor = kConditionFactor[condition] ?? kConditionFactor['Good']!;
  final adjusted = similar.map((l) {
    final factor = kConditionFactor[l.condition] ?? kConditionFactor['Good']!;
    return l.price * (targetFactor / factor);
  }).toList()
    ..sort();
  final n = adjusted.length;
  final median = n.isOdd
      ? adjusted[n ~/ 2]
      : (adjusted[n ~/ 2 - 1] + adjusted[n ~/ 2]) / 2;
  return PriceEstimate(
    minPrice: roundTo5(median * 0.85),
    maxPrice: roundTo5(median * 1.15),
    median: median,
    listingCount: n,
  );
}
