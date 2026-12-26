// Pure Dart listing logic: no Flutter and no Firebase imports, so it can be
// unit tested.

/// True if [query] is part of the title or the author. An empty query matches
/// every listing.
bool matchesSearch({
  required String query,
  required String title,
  required String author,
}) {
  final needle = _foldCase(query.trim());
  return needle.isEmpty ||
      _foldCase(title).contains(needle) ||
      _foldCase(author).contains(needle);
}

/// Lower case, with the Turkish letters İ and ı treated as a plain i.
/// toLowerCase() alone turns İ into two characters and keeps ı, so "ISTANBUL"
/// would not find "İstanbul".
String _foldCase(String text) =>
    text.replaceAll('İ', 'i').replaceAll('ı', 'i').toLowerCase();
