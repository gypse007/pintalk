/// Meet point and "arrived" logic. No plugins here, so it can be tested alone.

/// The meet point shared by everyone in a room. A removed point is kept
/// (with no position) so that an old copy cannot bring it back.
class MeetPoint {
  const MeetPoint({this.lat, this.lng, required this.rev, this.by = ''});

  final double? lat;
  final double? lng;

  /// Higher wins. Based on the clock, but always above anything seen before.
  final int rev;
  final String by;

  bool get isSet => lat != null && lng != null;

  static int nextRev(MeetPoint? seen, int nowMs) =>
      seen == null || nowMs > seen.rev ? nowMs : seen.rev + 1;

  bool isNewerThan(MeetPoint? other) => other == null || rev > other.rev;

  Map<String, dynamic> toJson() =>
      <String, dynamic>{'lat': lat, 'lng': lng, 'rev': rev, 'by': by};

  static MeetPoint? fromJson(Object? json) {
    if (json is! Map) return null;
    final rev = json['rev'];
    final lat = json['lat'];
    final lng = json['lng'];
    if (rev is! num) return null;
    if ((lat != null && lat is! num) || (lng != null && lng is! num)) return null;
    return MeetPoint(
      lat: (lat as num?)?.toDouble(),
      lng: (lng as num?)?.toDouble(),
      rev: rev.toInt(),
      by: json['by']?.toString() ?? '',
    );
  }
}

/// Says "arrived" once when a distance drops inside [near] metres, and can
/// say it again only after it has gone beyond [far] metres. The first reading
/// is silent, so opening the app next to someone does not alert.
class ArrivalTracker {
  ArrivalTracker({this.near = 100, this.far = 160});

  final double near;
  final double far;
  final Map<String, bool> _inside = <String, bool>{};

  bool update(String key, double meters) {
    final was = _inside[key];
    if (meters <= near) {
      _inside[key] = true;
      return was == false;
    }
    if (meters >= far || was == null) _inside[key] = false;
    return false;
  }

  void forget(bool Function(String key) test) =>
      _inside.removeWhere((key, _) => test(key));
}
