/// Pure-Dart, 100% offline implementation of India Post's DIGIPIN
/// (Digital Postal Index Number) — a 10-character hierarchical 4x4 grid code
/// mapping any location in India (~4 m x 4 m precision) with zero internet.
///
/// Spec: https://github.com/INDIAPOST-gov/digipin
/// Bounds: Lat 2.5..38.5 N, Lon 63.5..99.5 E.
class Digipin {
  static const double minLat = 2.5;
  static const double maxLat = 38.5;
  static const double minLon = 63.5;
  static const double maxLon = 99.5;

  static const List<List<String>> _grid = <List<String>>[
    <String>['F', 'C', '9', '8'],
    <String>['J', '3', '2', '7'],
    <String>['K', '4', '5', '6'],
    <String>['L', 'M', 'P', 'T'],
  ];

  /// Encodes (lat, lon) to a formatted 10-char DIGIPIN (`XXX-XXX-XXXX`).
  /// Returns null if the coordinates fall outside India's DIGIPIN bounds.
  static String? encode(double lat, double lon, {bool hyphenated = true}) {
    if (lat < minLat || lat > maxLat || lon < minLon || lon > maxLon) {
      return null;
    }

    var loLat = minLat;
    var hiLat = maxLat;
    var loLon = minLon;
    var hiLon = maxLon;
    final buf = StringBuffer();

    for (var level = 1; level <= 10; level++) {
      final latDiv = (hiLat - loLat) / 4.0;
      final lonDiv = (hiLon - loLon) / 4.0;

      // Row 0 is North (top), Row 3 is South (bottom).
      var row = 3 - ((lat - loLat) / latDiv).floor();
      var col = ((lon - loLon) / lonDiv).floor();

      if (row < 0) row = 0;
      if (row > 3) row = 3;
      if (col < 0) col = 0;
      if (col > 3) col = 3;

      buf.write(_grid[row][col]);
      if (hyphenated && (level == 3 || level == 6)) {
        buf.write('-');
      }

      // Narrow bounds to the selected cell.
      final newHiLat = hiLat - row * latDiv;
      final newLoLat = newHiLat - latDiv;
      final newLoLon = loLon + col * lonDiv;
      final newHiLon = newLoLon + lonDiv;
      loLat = newLoLat;
      hiLat = newHiLat;
      loLon = newLoLon;
      hiLon = newHiLon;
    }

    return buf.toString();
  }

  /// Decodes a DIGIPIN (with or without hyphens) back to its cell center
  /// `{lat, lng}`. Returns null if invalid.
  static ({double lat, double lng})? decode(String input) {
    final clean = input.replaceAll('-', '').replaceAll(' ', '').toUpperCase();
    if (clean.length != 10) return null;

    var loLat = minLat;
    var hiLat = maxLat;
    var loLon = minLon;
    var hiLon = maxLon;

    for (var i = 0; i < 10; i++) {
      final ch = clean[i];
      int? row;
      int? col;
      for (var r = 0; r < 4; r++) {
        final c = _grid[r].indexOf(ch);
        if (c >= 0) {
          row = r;
          col = c;
          break;
        }
      }
      if (row == null || col == null) return null;

      final latDiv = (hiLat - loLat) / 4.0;
      final lonDiv = (hiLon - loLon) / 4.0;
      final newHiLat = hiLat - row * latDiv;
      final newLoLat = newHiLat - latDiv;
      final newLoLon = loLon + col * lonDiv;
      final newHiLon = newLoLon + lonDiv;
      loLat = newLoLat;
      hiLat = newHiLat;
      loLon = newLoLon;
      hiLon = newHiLon;
    }

    return (lat: (loLat + hiLat) / 2.0, lng: (loLon + hiLon) / 2.0);
  }
}
