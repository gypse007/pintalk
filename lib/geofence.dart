import 'dart:convert';
import 'dart:math' as math;

import 'package:shared_preferences/shared_preferences.dart';

/// A circular geofence ("Safe Zone") monitored for a room or circle.
///
/// The data model mirrors Tile38 `WITHIN ... CIRCLE lat lng radius` queries so
/// the exact same zone definitions can be pushed to a Tile38 webhook backend
/// (`SETHOOK`) without changing the client schema.
class SafeZone {
  const SafeZone({
    required this.id,
    required this.name,
    required this.lat,
    required this.lng,
    required this.radiusMeters,
    this.by = '',
    this.enabled = true,
    this.createdAtMs = 0,
  });

  final String id;
  final String name;
  final double lat;
  final double lng;
  final double radiusMeters;
  final String by;
  final bool enabled;
  final int createdAtMs;

  SafeZone copyWith({
    String? name,
    double? lat,
    double? lng,
    double? radiusMeters,
    bool? enabled,
  }) =>
      SafeZone(
        id: id,
        name: name ?? this.name,
        lat: lat ?? this.lat,
        lng: lng ?? this.lng,
        radiusMeters: radiusMeters ?? this.radiusMeters,
        by: by,
        enabled: enabled ?? this.enabled,
        createdAtMs: createdAtMs,
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'name': name,
        'lat': lat,
        'lng': lng,
        'r': radiusMeters,
        'by': by,
        'on': enabled,
        'at': createdAtMs,
      };

  static SafeZone? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id'];
    final name = raw['name'];
    final lat = raw['lat'];
    final lng = raw['lng'];
    final r = raw['r'];
    if (id is! String || name is! String || lat is! num || lng is! num || r is! num) {
      return null;
    }
    return SafeZone(
      id: id,
      name: name,
      lat: lat.toDouble(),
      lng: lng.toDouble(),
      radiusMeters: r.toDouble(),
      by: raw['by']?.toString() ?? '',
      enabled: raw['on'] != false,
      createdAtMs: raw['at'] is num ? (raw['at'] as num).toInt() : 0,
    );
  }

  /// Generates the equivalent Tile38 `SETHOOK` command for server-side geofencing.
  String toTile38SetHook(String roomKey, String webhookUrl) {
    final safeHook = 'pintalk_${roomKey}_$id'.replaceAll(RegExp(r'[^a-zA-Z0-9_]'), '_');
    return 'SETHOOK $safeHook $webhookUrl '
        'WITHIN pintalk_$roomKey DETECT enter,exit '
        'CIRCLE ${lat.toStringAsFixed(6)} ${lng.toStringAsFixed(6)} '
        '${radiusMeters.round()}';
  }
}

enum GeofenceTransition { enter, exit }

class GeofenceAlert {
  const GeofenceAlert({
    required this.zone,
    required this.memberId,
    required this.memberName,
    required this.transition,
    required this.distanceMeters,
    required this.at,
  });

  final SafeZone zone;
  final String memberId;
  final String memberName;
  final GeofenceTransition transition;
  final double distanceMeters;
  final DateTime at;

  String get message {
    final dist = distanceMeters < 1000
        ? '${distanceMeters.round()} m'
        : '${(distanceMeters / 1000).toStringAsFixed(1)} km';
    return transition == GeofenceTransition.exit
        ? '$memberName left ${zone.name} ($dist away)'
        : '$memberName entered ${zone.name}';
  }
}

/// Evaluates enter/exit transitions with hysteresis so GPS jitter near the
/// boundary does not spam alerts.
class GeofenceEngine {
  final Map<String, bool> _inside = <String, bool>{};

  static double distanceMeters(
    double lat1,
    double lng1,
    double lat2,
    double lng2,
  ) {
    const r = 6371000.0;
    final dLat = _rad(lat2 - lat1);
    final dLng = _rad(lng2 - lng1);
    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(_rad(lat1)) *
            math.cos(_rad(lat2)) *
            math.sin(dLng / 2) *
            math.sin(dLng / 2);
    return r * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
  }

  static double _rad(double deg) => deg * math.pi / 180.0;

  /// Checks one member position against all enabled zones.
  /// Returns any new enter/exit transitions. The first reading establishes
  /// initial state silently so opening the app never triggers false alarms.
  List<GeofenceAlert> evaluate({
    required String memberId,
    required String memberName,
    required double lat,
    required double lng,
    required double accuracyMeters,
    required List<SafeZone> zones,
  }) {
    if (accuracyMeters > 100) return const <GeofenceAlert>[];
    final alerts = <GeofenceAlert>[];
    final now = DateTime.now();

    for (final zone in zones) {
      if (!zone.enabled) continue;
      final key = '${zone.id}::$memberId';
      final d = distanceMeters(lat, lng, zone.lat, zone.lng);
      final hysteresis = math.max(25.0, zone.radiusMeters * 0.12);
      final wasInside = _inside[key];

      if (wasInside == null) {
        _inside[key] = d <= zone.radiusMeters;
        continue;
      }

      if (wasInside && d > zone.radiusMeters + hysteresis) {
        _inside[key] = false;
        alerts.add(
          GeofenceAlert(
            zone: zone,
            memberId: memberId,
            memberName: memberName,
            transition: GeofenceTransition.exit,
            distanceMeters: d,
            at: now,
          ),
        );
      } else if (!wasInside && d <= math.max(10.0, zone.radiusMeters - hysteresis)) {
        _inside[key] = true;
        alerts.add(
          GeofenceAlert(
            zone: zone,
            memberId: memberId,
            memberName: memberName,
            transition: GeofenceTransition.enter,
            distanceMeters: d,
            at: now,
          ),
        );
      }
    }
    return alerts;
  }

  void forgetZone(String zoneId) {
    _inside.removeWhere((k, _) => k.startsWith('$zoneId::'));
  }

  void forgetMember(String memberId) {
    _inside.removeWhere((k, _) => k.endsWith('::$memberId'));
  }
}

/// Persists room geofences locally so they survive app restarts and offline use.
class GeofenceStore {
  GeofenceStore(this.roomKey);

  final String roomKey;
  final List<SafeZone> zones = <SafeZone>[];

  String get _prefsKey => 'geofences_$roomKey';

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_prefsKey);
    if (raw == null || raw.isEmpty) return;
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      zones
        ..clear()
        ..addAll(list.map(SafeZone.fromJson).whereType<SafeZone>());
    } catch (_) {}
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _prefsKey,
      jsonEncode(zones.map((z) => z.toJson()).toList()),
    );
  }

  Future<void> upsert(SafeZone zone) async {
    final idx = zones.indexWhere((z) => z.id == zone.id);
    if (idx >= 0) {
      zones[idx] = zone;
    } else {
      zones.add(zone);
    }
    await _save();
  }

  Future<void> remove(String zoneId) async {
    zones.removeWhere((z) => z.id == zoneId);
    await _save();
  }
}
