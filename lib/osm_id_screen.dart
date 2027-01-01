import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import 'digipin.dart';
import 'theme.dart';
import 'ui/tactile.dart';

/// Navigation-friendly in-app OpenStreetMap + iD editor launcher.
///
/// Since `openstreetmap/iD` is a desktop/browser JavaScript editor, this
/// screen keeps browsing, crosshair targeting, DIGIPIN decoding, layer
/// switching, and navigation 100% native inside PinTalk, and opens the exact
/// spot cleanly in OSM iD (`openstreetmap.org/edit?editor=id`) in one tap.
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
  double _zoom = 16;
  int _layer = 0; // 0 Standard, 1 Topo, 2 Cycle
  bool _locating = false;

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

  Future<void> _centerMe() async {
    setState(() => _locating = true);
    try {
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 10),
        ),
      );
      final target = LatLng(pos.latitude, pos.longitude);
      _map.move(target, 17);
      if (mounted) {
        setState(() {
          _center = target;
          _zoom = 17;
          _locating = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _locating = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not get your live location.')),
        );
      }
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

  Future<void> _navigateHere() async {
    HapticFeedback.selectionClick();
    try {
      await _channel.invokeMethod<bool>('navigate', {
        'lat': _center.latitude,
        'lng': _center.longitude,
      });
    } catch (_) {
      await Clipboard.setData(ClipboardData(text: _osmViewUrl));
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Map link copied to clipboard.')),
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
            ],
          ),

          // Center crosshair target
          const IgnorePointer(
            child: Center(
              child: Icon(
                Icons.add_circle_outline_rounded,
                size: 38,
                color: AppColors.orange,
              ),
            ),
          ),

          // Top floating bar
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
                              'OPENSTREETMAP · iD EDITOR',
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
                    'Move the crosshair over any road, trail, or landmark to navigate or open it directly in OpenStreetMap iD.',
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
                          onTap: _navigateHere,
                          child: Container(
                            height: 46,
                            decoration: BoxDecoration(
                              color: AppColors.green,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: const Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.near_me_rounded,
                                    size: 17, color: Colors.white),
                                SizedBox(width: 6),
                                Text(
                                  'Navigate',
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
