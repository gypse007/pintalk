import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'theme.dart';
import 'ui/tactile.dart';

/// Activity preset under the Ride ecosystem.
enum RideKind {
  cycling('Cycling', 'Road & group rides', Icons.pedal_bike_rounded),
  bike('Motorbike', 'Highway & touring', Icons.two_wheeler_rounded),
  trek('Run / Trek', 'Runners, walkers, trails', Icons.hiking_rounded);

  const RideKind(this.label, this.hint, this.icon);

  final String label;
  final String hint;
  final IconData icon;

  static const _key = 'ride_kind';
  static final ValueNotifier<RideKind> current = ValueNotifier(RideKind.bike);

  static Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    current.value = values.asNameMap()[prefs.getString(_key)] ?? RideKind.bike;
  }

  static Future<void> choose(RideKind k) async {
    current.value = k;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, k.name);
  }
}

/// Tracks elapsed time, distance, speed, and calls for a live ride session.
/// Pure Dart so it is easy to unit test and reuse across ecosystems.
class RideTracker {
  bool active = false;
  DateTime? startedAt;
  DateTime? endedAt;
  Duration _accumulated = Duration.zero;

  double distanceMeters = 0;
  double currentSpeedKmh = 0;
  double maxSpeedKmh = 0;
  int callCount = 0;
  int sosCount = 0;

  double? _lastLat;
  double? _lastLng;
  DateTime? _lastAt;

  void start([DateTime? now]) {
    if (active) return;
    final t = now ?? DateTime.now();
    active = true;
    endedAt = null;
    startedAt = t;
    _lastLat = null;
    _lastLng = null;
    _lastAt = null;
  }

  void pause([DateTime? now]) {
    if (!active) return;
    final t = now ?? DateTime.now();
    if (startedAt != null) {
      _accumulated += t.difference(startedAt!);
    }
    startedAt = null;
    active = false;
    currentSpeedKmh = 0;
  }

  void stop([DateTime? now]) {
    final t = now ?? DateTime.now();
    if (active && startedAt != null) {
      _accumulated += t.difference(startedAt!);
    }
    startedAt = null;
    active = false;
    endedAt = t;
    currentSpeedKmh = 0;
  }

  void reset() {
    active = false;
    startedAt = null;
    endedAt = null;
    _accumulated = Duration.zero;
    distanceMeters = 0;
    currentSpeedKmh = 0;
    maxSpeedKmh = 0;
    callCount = 0;
    sosCount = 0;
    _lastLat = null;
    _lastLng = null;
    _lastAt = null;
  }

  Duration elapsed([DateTime? now]) {
    final t = now ?? DateTime.now();
    if (active && startedAt != null) {
      return _accumulated + t.difference(startedAt!);
    }
    return _accumulated;
  }

  double get distanceKm => distanceMeters / 1000.0;

  double avgSpeedKmh([DateTime? now]) {
    final secs = elapsed(now).inSeconds;
    if (secs <= 0 || distanceMeters <= 0) return 0;
    return (distanceMeters / secs) * 3.6;
  }

  /// Adds a GPS sample. Ignores noisy fixes and unrealistic jumps.
  void addFix({
    required double lat,
    required double lng,
    required double accuracyMeters,
    double speedMps = -1,
    DateTime? at,
  }) {
    if (!active) return;
    if (accuracyMeters > 50) return;
    final t = at ?? DateTime.now();

    if (speedMps >= 0 && speedMps < 60) {
      currentSpeedKmh = speedMps * 3.6;
      if (currentSpeedKmh > maxSpeedKmh) maxSpeedKmh = currentSpeedKmh;
    }

    if (_lastLat != null && _lastLng != null && _lastAt != null) {
      final d = _haversineMeters(_lastLat!, _lastLng!, lat, lng);
      final dt = t.difference(_lastAt!).inMilliseconds / 1000.0;
      if (d >= 5 && dt > 0 && (d / dt) < 60) {
        distanceMeters += d;
        if (speedMps < 0) {
          currentSpeedKmh = (d / dt) * 3.6;
          if (currentSpeedKmh > maxSpeedKmh) maxSpeedKmh = currentSpeedKmh;
        }
        _lastLat = lat;
        _lastLng = lng;
        _lastAt = t;
      }
    } else {
      _lastLat = lat;
      _lastLng = lng;
      _lastAt = t;
    }
  }

  void recordCall() => callCount++;
  void recordSos() => sosCount++;

  String formattedElapsed([DateTime? now]) {
    final d = elapsed(now);
    final h = d.inHours;
    final m = (d.inMinutes % 60).toString().padLeft(2, '0');
    final s = (d.inSeconds % 60).toString().padLeft(2, '0');
    return h > 0 ? '$h:$m:$s' : '$m:$s';
  }

  String summaryText(RideKind kind, {String roomName = ''}) {
    final buf = StringBuffer();
    buf.writeln('PinTalk ${kind.label} Summary');
    if (roomName.isNotEmpty) buf.writeln('Group: $roomName');
    buf.writeln('Duration: ${formattedElapsed()}');
    buf.writeln('Distance: ${distanceKm.toStringAsFixed(2)} km');
    buf.writeln('Avg speed: ${avgSpeedKmh().toStringAsFixed(1)} km/h');
    buf.writeln('Top speed: ${maxSpeedKmh.toStringAsFixed(1)} km/h');
    buf.writeln('Quick calls: $callCount · SOS: $sosCount');
    return buf.toString().trim();
  }

  static double _haversineMeters(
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
    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return r * c;
  }

  static double _rad(double deg) => deg * math.pi / 180.0;
}

/// Compact tactile Ride strip shown inside TalkScreen when Ride mode is active.
class RideControlStrip extends StatelessWidget {
  const RideControlStrip({
    super.key,
    required this.tracker,
    required this.kind,
    required this.onToggle,
    required this.onEnd,
    required this.onSos,
  });

  final RideTracker tracker;
  final RideKind kind;
  final VoidCallback onToggle;
  final VoidCallback onEnd;
  final VoidCallback onSos;

  @override
  Widget build(BuildContext context) {
    final hasProgress = tracker.elapsed().inSeconds > 0 || tracker.distanceMeters > 0;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          TactilePress(
            onTap: onToggle,
            child: Container(
              height: 36,
              padding: const EdgeInsets.symmetric(horizontal: 11),
              decoration: BoxDecoration(
                color: tracker.active ? AppColors.green : AppColors.greenSoft,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (tracker.active) ...[
                    const PulseOrb(color: Colors.white, size: 6),
                    const SizedBox(width: 2),
                  ] else
                    Icon(kind.icon, size: 15, color: AppColors.green),
                  const SizedBox(width: 4),
                  Text(
                    tracker.active
                        ? 'Pause'
                        : (hasProgress ? 'Resume' : 'Start'),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: tracker.active ? Colors.white : AppColors.green,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: TactilePress(
              onTap: hasProgress ? onEnd : null,
              child: Container(
                height: 36,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  color: AppColors.sand,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: const Color(0xFFE3DED2)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    Text(
                      tracker.formattedElapsed(),
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.ink,
                      ),
                    ),
                    const Text('·', style: TextStyle(color: AppColors.muted)),
                    Text(
                      '${tracker.distanceKm.toStringAsFixed(2)} km',
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.green,
                      ),
                    ),
                    const Text('·', style: TextStyle(color: AppColors.muted)),
                    Text(
                      '${tracker.currentSpeedKmh.round()} km/h',
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.ink,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 6),
          HoldSosButton(onTrigger: onSos),
        ],
      ),
    );
  }
}

/// Interactive picker for Cycling / Motorbike / Run & Trek.
Future<void> showRideKindSheet(BuildContext context) async {
  await showModalBottomSheet<void>(
    context: context,
    backgroundColor: AppColors.cream,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
        child: ValueListenableBuilder<RideKind>(
          valueListenable: RideKind.current,
          builder: (ctx, selected, _) => Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFD6D0C4),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'Choose Ride Style',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: AppColors.ink,
                ),
              ),
              const SizedBox(height: 12),
              for (final k in RideKind.values) ...[
                EcoCard(
                  title: k.label,
                  subtitle: k.hint,
                  icon: k.icon,
                  selected: k == selected,
                  onTap: () async {
                    await RideKind.choose(k);
                    if (ctx.mounted) Navigator.of(ctx).pop();
                  },
                ),
                const SizedBox(height: 8),
              ],
            ],
          ),
        ),
      ),
    ),
  );
}

/// Trip summary sheet shown when a rider finishes or checks their live stats.
Future<void> showRideSummarySheet(
  BuildContext context, {
  required RideTracker tracker,
  required RideKind kind,
  required String roomName,
  required VoidCallback onReset,
}) async {
  await showModalBottomSheet<void>(
    context: context,
    backgroundColor: AppColors.cream,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFD6D0C4),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Icon(kind.icon, color: AppColors.green, size: 24),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${kind.label} Summary',
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: AppColors.ink,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                _statBox('TIME', tracker.formattedElapsed()),
                const SizedBox(width: 8),
                _statBox('DISTANCE', '${tracker.distanceKm.toStringAsFixed(2)} km'),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                _statBox('AVG SPEED', '${tracker.avgSpeedKmh().toStringAsFixed(1)} km/h'),
                const SizedBox(width: 8),
                _statBox('TOP SPEED', '${tracker.maxSpeedKmh.toStringAsFixed(1)} km/h'),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                _statBox('QUICK CALLS', '${tracker.callCount}'),
                const SizedBox(width: 8),
                _statBox('SOS ALERTS', '${tracker.sosCount}'),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.refresh_rounded, size: 18),
                    label: const Text('New Ride'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.ink,
                      side: const BorderSide(color: Color(0xFFD6D0C4)),
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: () {
                      onReset();
                      Navigator.of(ctx).pop();
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.icon(
                    icon: const Icon(Icons.copy_rounded, size: 18),
                    label: const Text('Copy Summary'),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.green,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: () {
                      Clipboard.setData(
                        ClipboardData(
                          text: tracker.summaryText(kind, roomName: roomName),
                        ),
                      );
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Ride summary copied.')),
                      );
                      Navigator.of(ctx).pop();
                    },
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

Widget _statBox(String label, String value) {
  return Expanded(
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFECE9E1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.7,
              color: AppColors.muted,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: AppColors.ink,
            ),
          ),
        ],
      ),
    ),
  );
}
