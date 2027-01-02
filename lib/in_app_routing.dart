import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import 'theme.dart';
import 'ui/tactile.dart';

/// Travel profile for OSRM open-source road routing.
enum RouteMode {
  driving('Drive', 'driving', Icons.directions_car_rounded),
  cycling('Cycle', 'cycling', Icons.directions_bike_rounded),
  foot('Walk', 'foot', Icons.directions_walk_rounded);

  const RouteMode(this.label, this.osrmProfile, this.icon);

  final String label;
  final String osrmProfile;
  final IconData icon;
}

/// A single turn-by-turn navigation instruction.
class RouteStep {
  const RouteStep({
    required this.instruction,
    required this.distanceMeters,
    required this.durationSeconds,
    required this.maneuverType,
    this.modifier,
    this.roadName = '',
  });

  final String instruction;
  final double distanceMeters;
  final double durationSeconds;
  final String maneuverType;
  final String? modifier;
  final String roadName;

  IconData get icon {
    final m = (modifier ?? '').toLowerCase();
    final t = maneuverType.toLowerCase();
    if (t == 'arrive') return Icons.flag_rounded;
    if (t == 'depart') return Icons.navigation_rounded;
    if (t == 'roundabout' || t == 'rotary') return Icons.roundabout_right_rounded;
    if (m.contains('sharp left')) return Icons.turn_sharp_left_rounded;
    if (m.contains('sharp right')) return Icons.turn_sharp_right_rounded;
    if (m.contains('slight left')) return Icons.turn_slight_left_rounded;
    if (m.contains('slight right')) return Icons.turn_slight_right_rounded;
    if (m.contains('left')) return Icons.turn_left_rounded;
    if (m.contains('right')) return Icons.turn_right_rounded;
    if (m.contains('uturn')) return Icons.u_turn_left_rounded;
    return Icons.straight_rounded;
  }
}

/// Decoded live road route returned by OSRM.
class InAppRoute {
  const InAppRoute({
    required this.points,
    required this.distanceMeters,
    required this.durationSeconds,
    required this.steps,
    required this.mode,
    required this.origin,
    required this.destination,
    this.isOfflineFallback = false,
  });

  final List<LatLng> points;
  final double distanceMeters;
  final double durationSeconds;
  final List<RouteStep> steps;
  final RouteMode mode;
  final LatLng origin;
  final LatLng destination;
  final bool isOfflineFallback;

  String get etaText {
    final totalMins = (durationSeconds / 60).round();
    if (totalMins < 1) return '< 1 min';
    if (totalMins < 60) return '$totalMins min';
    final totalHours = totalMins ~/ 60;
    final m = totalMins % 60;
    if (totalHours >= 24) {
      final d = totalHours ~/ 24;
      final h = totalHours % 24;
      return h == 0 ? '${d}d' : '${d}d ${h}h';
    }
    return m == 0 ? '${totalHours}h' : '${totalHours}h ${m}m';
  }

  RouteStep? get nextStep {
    if (steps.isEmpty) return null;
    if (steps.length > 1 && steps.first.maneuverType == 'depart') {
      return steps[1];
    }
    return steps.first;
  }
}

/// 100% open-source in-app routing client backed by OSRM (`router.project-osrm.org`).
/// Zero API keys, zero external app switching, graceful offline fallback.
class InAppRouting {
  static Future<InAppRoute> fetchRoute({
    required LatLng origin,
    required LatLng destination,
    List<LatLng> waypoints = const [],
    RouteMode mode = RouteMode.driving,
  }) async {
    final coords = <LatLng>[origin, ...waypoints.take(8), destination]
        .map((p) => '${p.longitude.toStringAsFixed(6)},${p.latitude.toStringAsFixed(6)}')
        .join(';');

    final url =
        'https://router.project-osrm.org/route/v1/${mode.osrmProfile}/$coords'
        '?overview=full&geometries=geojson&steps=true';

    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 7);
    try {
      final req = await client.getUrl(Uri.parse(url));
      req.headers.set(HttpHeaders.userAgentHeader, 'PinTalk-Android/1.0');
      final res = await req.close().timeout(const Duration(seconds: 8));
      if (res.statusCode != 200) {
        return _offlineFallback(origin, destination, mode);
      }
      final body = await res.transform(utf8.decoder).join();
      final data = jsonDecode(body) as Map<String, dynamic>;
      final routes = data['routes'] as List?;
      if (routes == null || routes.isEmpty) {
        return _offlineFallback(origin, destination, mode);
      }
      final r = routes.first as Map<String, dynamic>;
      final geom = r['geometry'] as Map<String, dynamic>;
      final rawCoords = geom['coordinates'] as List;
      final points = <LatLng>[
        for (final c in rawCoords)
          LatLng((c[1] as num).toDouble(), (c[0] as num).toDouble()),
      ];
      final rawDistance = (r['distance'] as num?)?.toDouble() ?? 0;
      final rawDuration = (r['duration'] as num?)?.toDouble() ?? 0;
      // Sanity-check OSRM duration against physical speed caps so absurd values
      // (e.g., 300 km cycling under 3 hours) can never appear.
      final duration = _calibrateDuration(rawDistance, rawDuration, mode);

      final steps = <RouteStep>[];
      final legs = r['legs'] as List? ?? const [];
      for (final leg in legs) {
        final rawSteps = (leg as Map<String, dynamic>)['steps'] as List? ?? const [];
        for (final s in rawSteps) {
          final sm = s as Map<String, dynamic>;
          final man = sm['maneuver'] as Map<String, dynamic>? ?? const {};
          final type = '${man['type'] ?? 'continue'}';
          final mod = man['modifier'] as String?;
          final name = '${sm['name'] ?? ''}'.trim();
          final d = (sm['distance'] as num?)?.toDouble() ?? 0;
          final t = (sm['duration'] as num?)?.toDouble() ?? 0;
          steps.add(
            RouteStep(
              instruction: _formatInstruction(type, mod, name),
              distanceMeters: d,
              durationSeconds: _calibrateDuration(d, t, mode),
              maneuverType: type,
              modifier: mod,
              roadName: name,
            ),
          );
        }
      }

      return InAppRoute(
        points: points.isEmpty ? [origin, destination] : points,
        distanceMeters: rawDistance,
        durationSeconds: duration,
        steps: steps,
        mode: mode,
        origin: origin,
        destination: destination,
      );
    } catch (_) {
      return _offlineFallback(origin, destination, mode);
    } finally {
      client.close(force: true);
    }
  }

  /// Realistic average speed in m/s for each travel mode and distance band.
  static double _realisticSpeedMps(double distanceMeters, RouteMode mode) {
    final km = distanceMeters / 1000.0;
    return switch (mode) {
      // City driving ~28 km/h, highway trips ~58 km/h
      RouteMode.driving => (km >= 20 ? 58.0 : 28.0) / 3.6,
      // Real-world sustained cycling ~16 km/h (slower on multi-hour rides)
      RouteMode.cycling => (km >= 80 ? 14.0 : 16.5) / 3.6,
      // Real-world walking pace ~4.8 km/h
      RouteMode.foot => 4.8 / 3.6,
    };
  }

  /// Guards against impossible ETAs returned by public routing profiles.
  static double _calibrateDuration(
    double distanceMeters,
    double apiDurationSeconds,
    RouteMode mode,
  ) {
    if (distanceMeters <= 0) return 0;
    final expected = distanceMeters / _realisticSpeedMps(distanceMeters, mode);
    // Max physically plausible speed caps (m/s): Drive 105 km/h, Cycle 28 km/h, Walk 6.5 km/h.
    final maxPlausibleSpeed = switch (mode) {
      RouteMode.driving => 105.0 / 3.6,
      RouteMode.cycling => 28.0 / 3.6,
      RouteMode.foot => 6.5 / 3.6,
    };
    final minAllowedSeconds = distanceMeters / maxPlausibleSpeed;
    if (apiDurationSeconds <= 0 || apiDurationSeconds < minAllowedSeconds) {
      return expected;
    }
    return apiDurationSeconds;
  }

  static InAppRoute _offlineFallback(
    LatLng origin,
    LatLng destination,
    RouteMode mode,
  ) {
    final straightMeters = const Distance().as(LengthUnit.Meter, origin, destination);
    // Apply ~1.28x road-detour factor so offline estimates stay honest.
    final estRoadMeters = straightMeters * 1.28;
    final estSeconds = estRoadMeters / _realisticSpeedMps(estRoadMeters, mode);
    return InAppRoute(
      points: [origin, destination],
      distanceMeters: estRoadMeters,
      durationSeconds: estSeconds,
      steps: [
        RouteStep(
          instruction: 'Offline direct bearing to destination',
          distanceMeters: estRoadMeters,
          durationSeconds: estSeconds,
          maneuverType: 'depart',
        ),
      ],
      mode: mode,
      origin: origin,
      destination: destination,
      isOfflineFallback: true,
    );
  }

  static String _formatInstruction(
    String type,
    String? modifier,
    String roadName,
  ) {
    final road = roadName.isNotEmpty ? ' onto $roadName' : '';
    final mod = (modifier ?? '').trim();
    switch (type) {
      case 'depart':
        return 'Start${roadName.isNotEmpty ? ' on $roadName' : ''}';
      case 'arrive':
        return 'Arrive at destination';
      case 'roundabout':
      case 'rotary':
        return 'Take roundabout$road';
      case 'merge':
        return 'Merge ${mod.isNotEmpty ? '$mod ' : ''}$road'.trim();
      case 'fork':
        return 'Keep ${mod.isNotEmpty ? mod : 'ahead'}$road';
      case 'continue':
        return 'Continue${mod.isNotEmpty ? ' $mod' : ''}$road';
      default:
        if (mod.isNotEmpty) {
          final cap = mod[0].toUpperCase() + mod.substring(1);
          return '$cap$road';
        }
        return 'Continue$road';
    }
  }
}

/// Sleek floating dark-charcoal Turn-by-Turn In-App Navigation HUD.
class InAppNavBanner extends StatelessWidget {
  const InAppNavBanner({
    super.key,
    required this.targetLabel,
    required this.route,
    required this.loading,
    required this.mode,
    required this.onModeChange,
    required this.onShowSteps,
    required this.onStop,
  });

  final String targetLabel;
  final InAppRoute? route;
  final bool loading;
  final RouteMode mode;
  final ValueChanged<RouteMode> onModeChange;
  final VoidCallback onShowSteps;
  final VoidCallback onStop;

  @override
  Widget build(BuildContext context) {
    final step = route?.nextStep;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
      decoration: BoxDecoration(
        color: AppColors.callBar.withValues(alpha: 0.96),
        borderRadius: BorderRadius.circular(20),
        boxShadow: const [
          BoxShadow(
            color: Color(0x400F1714),
            blurRadius: 20,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppColors.green,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: loading
                    ? const Padding(
                        padding: EdgeInsets.all(10),
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          color: Colors.white,
                        ),
                      )
                    : Icon(
                        step?.icon ?? Icons.navigation_rounded,
                        color: Colors.white,
                        size: 22,
                      ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      loading
                          ? 'Routing to $targetLabel…'
                          : (step?.instruction ?? 'Heading to $targetLabel'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      route == null
                          ? targetLabel
                          : '${formatDistance(route!.distanceMeters)} · ${route!.etaText}'
                              '${route!.isOfflineFallback ? ' · Offline bearing' : ''}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: tabularStyle(
                        TextStyle(
                          color: route?.isOfflineFallback == true
                              ? AppColors.amberSoft
                              : AppColors.mint,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Turn-by-turn steps',
                onPressed: route == null ? null : onShowSteps,
                icon: const Icon(Icons.list_alt_rounded,
                    color: Colors.white, size: 20),
              ),
              IconButton(
                tooltip: 'Stop navigation',
                onPressed: onStop,
                icon: const Icon(Icons.close_rounded,
                    color: AppColors.navInactive, size: 20),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              // Show ONLY the active travel mode pill; tap to switch mode cleanly.
              PopupMenuButton<RouteMode>(
                initialValue: mode,
                color: AppColors.callBarSurface,
                onSelected: onModeChange,
                itemBuilder: (_) => [
                  for (final m in RouteMode.values)
                    PopupMenuItem<RouteMode>(
                      value: m,
                      child: Row(
                        children: [
                          Icon(
                            m.icon,
                            size: 16,
                            color: m == mode ? AppColors.mint : Colors.white70,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            m.label,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: AppType.caption,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: AppColors.cream,
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(mode.icon, size: 14, color: AppColors.ink),
                      const SizedBox(width: 6),
                      Text(
                        mode.label,
                        style: const TextStyle(
                          fontSize: AppType.caption,
                          fontWeight: FontWeight.w800,
                          color: AppColors.ink,
                        ),
                      ),
                      const SizedBox(width: 4),
                      const Icon(Icons.expand_more_rounded,
                          size: 15, color: AppColors.muted),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              if (route != null)
                Expanded(
                  child: Text(
                    route!.isOfflineFallback
                        ? 'Est. road · offline'
                        : 'Live ${mode.label.toLowerCase()} ETA',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: AppType.caption,
                      color: AppColors.callBarMuted,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Bottom sheet displaying full turn-by-turn steps for the active route.
void showRouteStepsSheet(
  BuildContext context, {
  required String targetLabel,
  required InAppRoute route,
}) {
  showModalBottomSheet<void>(
    context: context,
    backgroundColor: AppColors.cream,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
    ),
    builder: (ctx) => SafeArea(
      child: DraggableScrollableSheet(
        initialChildSize: 0.55,
        minChildSize: 0.35,
        maxChildSize: 0.85,
        expand: false,
        builder: (_, ctrl) => Column(
          children: [
            Container(
              width: 38,
              height: 4,
              margin: const EdgeInsets.symmetric(vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.surfaceHighest,
                borderRadius: BorderRadius.circular(99),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Route to $targetLabel',
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: AppColors.ink,
                          ),
                        ),
                        Text(
                          '${formatDistance(route.distanceMeters)} · ${route.etaText} (${route.mode.label})',
                          style: tabularStyle(
                            const TextStyle(
                              fontSize: 12.5,
                              color: AppColors.greenDark,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(route.mode.icon, color: AppColors.green, size: 22),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: ListView.separated(
                controller: ctrl,
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
                itemCount: route.steps.length,
                separatorBuilder: (_, __) => const Divider(height: 1),
                itemBuilder: (_, i) {
                  final s = route.steps[i];
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Row(
                      children: [
                        Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: AppColors.greenSoft,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(s.icon,
                              size: 18, color: AppColors.greenDark),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            s.instruction,
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.ink,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          s.distanceMeters < 5
                              ? ''
                              : formatDistance(s.distanceMeters),
                          style: tabularStyle(
                            const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: AppColors.inkSubtle,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
