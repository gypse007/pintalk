import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import 'digipin.dart';
import 'in_app_routing.dart';
import 'theme.dart';
import 'ui/tactile.dart';

/// 100% In-App OpenStreetMap browser + live OSRM turn-by-turn routing +
/// optional OpenStreetMap iD editor launcher.
/// Never opens Google Maps or Apple Maps.
class OsmIdScreen extends StatefulWidget {
  const OsmIdScreen({super.key, this.initialCenter});

  final LatLng? initialCenter;

  @override
  State<OsmIdScreen> createState() => _OsmIdScreenState();
}

class _OsmIdScreenState extends State<OsmIdScreen> {
  static const _channel = MethodChannel('pintalk/native');

  final MapController _map = MapController();
  late LatLng _center = widget.initialCenter ?? const LatLng(17.3850, 78.4867);
  LatLng? _me;
  double _zoom = 16;
  int _layer = 0; // 0 Standard, 1 Topo, 2 Cycle
  bool _locating = false;

  InAppRoute? _route;
  bool _routing = false;
  RouteMode _routeMode = RouteMode.driving;

  static const _layers = <(String, String)>[
    ('Standard', 'https://tile.openstreetmap.org/{z}/{x}/{y}.png'),
    ('Topo', 'https://tile.opentopomap.org/{z}/{x}/{y}.png'),
    ('Cycle', 'https://c.tile-cyclosm.openstreetmap.fr/cyclosm/{z}/{x}/{y}.png'),
  ];

  String get _osmEditUrl =>
      'https://www.openstreetmap.org/edit?editor=id#map=${_zoom.round()}/'
      '${_center.latitude.toStringAsFixed(6)}/${_center.longitude.toStringAsFixed(6)}';

  String get _osmViewUrl =>
      'https://www.openstreetmap.org/#map=${_zoom.round()}/'
      '${_center.latitude.toStringAsFixed(6)}/${_center.longitude.toStringAsFixed(6)}';

  Future<LatLng?> _getLivePos() async {
    try {
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 10),
        ),
      );
      final pt = LatLng(pos.latitude, pos.longitude);
      if (mounted) setState(() => _me = pt);
      return pt;
    } catch (_) {
      return _me;
    }
  }

  Future<void> _centerMe() async {
    setState(() => _locating = true);
    final pt = await _getLivePos();
    if (!mounted) return;
    setState(() => _locating = false);
    if (pt == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not get your live location.')),
      );
      return;
    }
    _map.move(pt, 17);
    setState(() {
      _center = pt;
      _zoom = 17;
    });
  }

  Future<void> _routeInApp() async {
    HapticFeedback.selectionClick();
    setState(() => _routing = true);
    final origin = _me ?? await _getLivePos();
    if (!mounted) return;
    if (origin == null) {
      setState(() => _routing = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Enable GPS to calculate a live in-app route.'),
        ),
      );
      return;
    }
    final dest = _center;
    final route = await InAppRouting.fetchRoute(
      origin: origin,
      destination: dest,
      mode: _routeMode,
    );
    if (!mounted) return;
    setState(() {
      _route = route;
      _routing = false;
    });
    if (route.points.length >= 2) {
      try {
        _map.fitCamera(
          CameraFit.coordinates(
            coordinates: route.points,
            padding: const EdgeInsets.fromLTRB(48, 170, 48, 250),
            maxZoom: 17,
          ),
        );
      } catch (_) {}
    }
  }

  Future<void> _openInId() async {
    HapticFeedback.mediumImpact();
    try {
      await _channel.invokeMethod<bool>('openUrl', _osmEditUrl);
    } catch (_) {
      await Clipboard.setData(ClipboardData(text: _osmEditUrl));
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('OSM iD link copied. Open it in your browser to edit.'),
        ),
      );
    }
  }

  Future<void> _shareSpot() async {
    final pin = Digipin.encode(_center.latitude, _center.longitude) ?? '';
    final text = pin.isNotEmpty
        ? 'PinTalk spot · DIGIPIN: $pin\n$_osmViewUrl'
        : 'PinTalk spot\n$_osmViewUrl';
    try {
      await _channel.invokeMethod<bool>('shareText', text);
    } catch (_) {
      await Clipboard.setData(ClipboardData(text: text));
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Spot link copied to clipboard.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final pin = Digipin.encode(_center.latitude, _center.longitude) ?? '---';
    final route = _route;

    return Scaffold(
      backgroundColor: AppColors.cream,
      body: Stack(
        children: [
          FlutterMap(
            mapController: _map,
            options: MapOptions(
              initialCenter: _center,
              initialZoom: _zoom,
              onPositionChanged: (camera, _) {
                _center = camera.center;
                _zoom = camera.zoom;
                if (mounted) setState(() {});
              },
            ),
            children: [
              TileLayer(
                urlTemplate: _layers[_layer].$2,
                userAgentPackageName: 'app.circles.talkloc',
              ),
              if (route != null && route.points.length >= 2)
                PolylineLayer(
                  polylines: [
                    Polyline(
                      points: route.points,
                      color: Colors.white.withValues(alpha: 0.9),
                      strokeWidth: 8.5,
                    ),
                    Polyline(
                      points: route.points,
                      color: route.isOfflineFallback
                          ? AppColors.orange
                          : AppColors.green,
                      strokeWidth: 5,
                      pattern: route.isOfflineFallback
                          ? const StrokePattern.dotted()
                          : const StrokePattern.solid(),
                    ),
                  ],
                ),
              MarkerLayer(
                markers: [
                  if (_me != null)
                    Marker(
                      point: _me!,
                      width: 24,
                      height: 24,
                      child: Container(
                        decoration: BoxDecoration(
                          color: AppColors.orange,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 3),
                        ),
                      ),
                    ),
                  if (route != null)
                    Marker(
                      point: route.destination,
                      width: 36,
                      height: 36,
                      child: const Icon(
                        Icons.location_on_rounded,
                        size: 36,
                        color: AppColors.green,
                      ),
                    ),
                ],
              ),
            ],
          ),

          // Center crosshair target
          if (route == null)
            const IgnorePointer(
              child: Center(
                child: Icon(
                  Icons.add_circle_outline_rounded,
                  size: 38,
                  color: AppColors.orange,
                ),
              ),
            ),

          // Top bar
          Positioned(
            top: MediaQuery.of(context).padding.top + 10,
            left: 12,
            right: 12,
            child: Row(
              children: [
                TactilePress(
                  onTap: () => Navigator.of(context).pop(),
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.95),
                      shape: BoxShape.circle,
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x1E151B18),
                          blurRadius: 10,
                          offset: Offset(0, 3),
                        ),
                      ],
                    ),
                    child: const Icon(Icons.arrow_back_rounded,
                        size: 20, color: AppColors.ink),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.95),
                      borderRadius: BorderRadius.circular(99),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x1E151B18),
                          blurRadius: 10,
                          offset: Offset(0, 3),
                        ),
                      ],
                    ),
                    child: LiquidSegmentBar(
                      labels: [for (final l in _layers) l.$1],
                      selected: _layer,
                      onSelected: (i) => setState(() => _layer = i),
                      height: 32,
                      activeTextColor: AppColors.ink,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                TactilePress(
                  onTap: _locating ? null : _centerMe,
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.95),
                      shape: BoxShape.circle,
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x1E151B18),
                          blurRadius: 10,
                          offset: Offset(0, 3),
                        ),
                      ],
                    ),
                    child: _locating
                        ? const Padding(
                            padding: EdgeInsets.all(11),
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.green,
                            ),
                          )
                        : const Icon(Icons.my_location_rounded,
                            size: 19, color: AppColors.green),
                  ),
                ),
              ],
            ),
          ),

          // Live In-App Turn-by-Turn HUD when routing
          if (route != null || _routing)
            Positioned(
              top: MediaQuery.of(context).padding.top + 62,
              left: 12,
              right: 12,
              child: InAppNavBanner(
                targetLabel: pin,
                route: route,
                loading: _routing,
                mode: _routeMode,
                onModeChange: (m) {
                  setState(() => _routeMode = m);
                  _routeInApp();
                },
                onShowSteps: () {
                  if (route != null) {
                    showRouteStepsSheet(
                      context,
                      targetLabel: pin,
                      route: route,
                    );
                  }
                },
                onStop: () => setState(() => _route = null),
              ),
            ),

          // Bottom Navigation + OSM iD Sheet
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              padding: EdgeInsets.fromLTRB(
                18,
                14,
                18,
                MediaQuery.of(context).padding.bottom + 16,
              ),
              decoration: const BoxDecoration(
                color: AppColors.cream,
                borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
                boxShadow: [
                  BoxShadow(
                    color: Color(0x28151B18),
                    blurRadius: 24,
                    offset: Offset(0, -6),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              '100% IN-APP MAP & ROUTING',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.7,
                                color: AppColors.green,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${_center.latitude.toStringAsFixed(5)}, ${_center.longitude.toStringAsFixed(5)}',
                              style: tabularStyle(
                                const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.ink,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      CopyDigipinButton(code: pin),
                    ],
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Move the crosshair to any spot for live road routing right inside PinTalk — no external maps app needed.',
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.4,
                      color: AppColors.muted,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TactilePress(
                          onTap: _routing ? null : _routeInApp,
                          child: Container(
                            height: 46,
                            decoration: BoxDecoration(
                              color: AppColors.green,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(Icons.near_me_rounded,
                                    size: 17, color: Colors.white),
                                const SizedBox(width: 6),
                                Text(
                                  _routing ? 'Routing…' : 'Route Here',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TactilePress(
                          onTap: _openInId,
                          child: Container(
                            height: 46,
                            decoration: BoxDecoration(
                              color: AppColors.callBar,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: const Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.edit_location_alt_outlined,
                                    size: 17, color: Colors.white),
                                SizedBox(width: 6),
                                Text(
                                  'Edit in iD',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      TactilePress(
                        onTap: _shareSpot,
                        child: Container(
                          width: 46,
                          height: 46,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: const Icon(Icons.share_outlined,
                              size: 19, color: AppColors.ink),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
