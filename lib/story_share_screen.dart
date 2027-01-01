import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import 'theme.dart';
import 'ui/tactile.dart';

/// 9:16 Story Share Studio backed by a REAL interactive OpenStreetMap map,
/// real route polyline, start/end pins, and location-hidden privacy by default.
class StoryShareScreen extends StatefulWidget {
  const StoryShareScreen({super.key, this.initialIndex = 0});

  final int initialIndex;

  @override
  State<StoryShareScreen> createState() => _StoryShareScreenState();
}

class _StoryShareScreenState extends State<StoryShareScreen> {
  int _backdrop = 0; // 0 Asphalt, 1 Forest, 2 Terra (map tint)
  int _template = 0; // 0 Pill, 1 Glass, 2 Minimal
  bool _showLocation = false;
  late int _actIdx = widget.initialIndex % _stories.length;

  static const _stories = <_StoryItem>[
    _StoryItem(
      iso: AppIso.moto,
      title: 'Dawn Highway Convoy',
      dist: '38.2 km',
      pace: '64 km/h',
      time: '00:36',
      digipin: '495-64P-L3L4',
      center: LatLng(17.4126, 78.4682),
      route: [
        LatLng(17.3850, 78.4560),
        LatLng(17.3982, 78.4618),
        LatLng(17.4095, 78.4704),
        LatLng(17.4239, 78.4738),
        LatLng(17.4342, 78.4812),
      ],
    ),
    _StoryItem(
      iso: AppIso.ops,
      title: 'Evening Crowd Shift',
      dist: '4 zones',
      pace: '11 logs',
      time: '2h 10m',
      digipin: '39J-49L-L8T4',
      center: LatLng(17.3616, 78.4747),
      route: [
        LatLng(17.3562, 78.4695),
        LatLng(17.3595, 78.4732),
        LatLng(17.3638, 78.4765),
        LatLng(17.3672, 78.4792),
      ],
    ),
    _StoryItem(
      iso: AppIso.trek,
      title: 'Ridge Trail Meetup',
      dist: '6.4 km',
      pace: '184 m',
      time: '1h 12m',
      digipin: '4F2-88M-K2C1',
      center: LatLng(17.4485, 78.3820),
      route: [
        LatLng(17.4380, 78.3720),
        LatLng(17.4445, 78.3785),
        LatLng(17.4508, 78.3842),
        LatLng(17.4570, 78.3895),
      ],
    ),
  ];

  Color _tintColor() => switch (_backdrop) {
        1 => const Color(0xFF0D2D25),
        2 => const Color(0xFF3B190D),
        _ => const Color(0xFF151B18),
      };

  Color _routeColor() => switch (_backdrop) {
        1 => AppColors.mint,
        2 => const Color(0xFFFB923C),
        _ => AppColors.orangeBright,
      };

  void _copyCaption() {
    final s = _stories[_actIdx];
    final pin = _showLocation ? ' · DIGIPIN ${s.digipin}' : '';
    final text = 'PinTalk · ${s.title} — ${s.dist} · ${s.pace} · ${s.time}$pin';
    Clipboard.setData(ClipboardData(text: text));
    HapticFeedback.mediumImpact();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Story caption copied!')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = _stories[_actIdx];
    final routeColor = _routeColor();
    final isGlass = _template == 1;
    final isMinimal = _template == 2;

    return Scaffold(
      body: AmbientBackdrop(
        child: SafeArea(
          child: Column(
            children: [
              // Header
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppGrid.s1,
                  AppGrid.s1,
                  AppGrid.s2,
                  AppGrid.s1,
                ),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.arrow_back_rounded),
                    ),
                    const Expanded(
                      child: Text(
                        'Story Share',
                        style: TextStyle(
                          fontSize: AppType.title,
                          fontWeight: FontWeight.w800,
                          color: AppColors.ink,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () => setState(
                        () => _actIdx = (_actIdx + 1) % _stories.length,
                      ),
                      child: const Text(
                        'Next →',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: AppColors.greenDark,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // 9:16 Real Map Story Card
              Expanded(
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: AppGrid.s2),
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(28),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x400F1714),
                        blurRadius: 30,
                        offset: Offset(0, 14),
                      ),
                    ],
                  ),
                  child: Stack(
                    children: [
                      // Real interactive OpenStreetMap layer!
                      FlutterMap(
                        key: ValueKey('story_map_$_actIdx'),
                        options: MapOptions(
                          initialCenter: s.center,
                          initialZoom: 13.5,
                        ),
                        children: [
                          TileLayer(
                            urlTemplate:
                                'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                            userAgentPackageName: 'app.circles.talkloc',
                          ),
                          PolylineLayer(
                            polylines: [
                              Polyline(
                                points: s.route,
                                color: Colors.white.withValues(alpha: 0.9),
                                strokeWidth: 9,
                              ),
                              Polyline(
                                points: s.route,
                                color: routeColor,
                                strokeWidth: 5,
                              ),
                            ],
                          ),
                          MarkerLayer(
                            markers: [
                              Marker(
                                point: s.route.first,
                                width: 18,
                                height: 18,
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: AppColors.callBar,
                                      width: 3,
                                    ),
                                  ),
                                ),
                              ),
                              Marker(
                                point: s.route.last,
                                width: 22,
                                height: 22,
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: routeColor,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: Colors.white,
                                      width: 3,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),

                      // Subtle atmospheric gradient scrim for legibility
                      IgnorePointer(
                        child: Container(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                _tintColor().withValues(alpha: 0.72),
                                _tintColor().withValues(alpha: 0.14),
                                _tintColor().withValues(alpha: 0.80),
                              ],
                              stops: const [0.0, 0.45, 1.0],
                            ),
                          ),
                        ),
                      ),

                      // Foreground overlay content
                      Padding(
                        padding: const EdgeInsets.all(AppGrid.s2),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      width: 28,
                                      height: 28,
                                      padding: const EdgeInsets.all(3),
                                      decoration: BoxDecoration(
                                        color: AppColors.green,
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Image.asset(AppIso.core),
                                    ),
                                    const SizedBox(width: AppGrid.s1),
                                    const Text(
                                      'PinTalk',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: AppType.body,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ],
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.4),
                                    borderRadius: BorderRadius.circular(99),
                                  ),
                                  child: Text(
                                    _showLocation
                                        ? s.digipin
                                        : 'Location Hidden',
                                    style: tabularStyle(
                                      const TextStyle(
                                        fontSize: AppType.caption,
                                        fontWeight: FontWeight.w700,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            Column(
                              children: [
                                Row(
                                  children: [
                                    IsoArt(asset: s.iso, size: 48),
                                    const SizedBox(width: AppGrid.s1),
                                    Expanded(
                                      child: Text(
                                        s.title,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: AppType.display,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: -0.5,
                                          shadows: [
                                            Shadow(
                                              color: Color(0x99000000),
                                              blurRadius: 12,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: AppGrid.s2),
                                if (isGlass)
                                  GlassCard(
                                    tint: Colors.black.withValues(alpha: 0.35),
                                    borderColor:
                                        Colors.white.withValues(alpha: 0.28),
                                    radius: 20,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: AppGrid.s2,
                                      vertical: 12,
                                    ),
                                    child: _metricRow(s, light: true),
                                  )
                                else if (isMinimal)
                                  _metricRow(s, light: true)
                                else
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: AppGrid.s2,
                                      vertical: 12,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(99),
                                      boxShadow: const [
                                        BoxShadow(
                                          color: Color(0x40000000),
                                          blurRadius: 20,
                                          offset: Offset(0, 8),
                                        ),
                                      ],
                                    ),
                                    child: _metricRow(s, light: false),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Controls
              Padding(
                padding: const EdgeInsets.all(AppGrid.s2),
                child: Column(
                  children: [
                    LiquidSegmentBar(
                      labels: const ['Asphalt', 'Forest', 'Terra'],
                      selected: _backdrop,
                      onSelected: (i) => setState(() => _backdrop = i),
                      height: 36,
                      activeTextColor: AppColors.ink,
                    ),
                    const SizedBox(height: AppGrid.s1),
                    LiquidSegmentBar(
                      labels: const ['Pill', 'Glass', 'Minimal'],
                      selected: _template,
                      onSelected: (i) => setState(() => _template = i),
                      height: 36,
                      activeTextColor: AppColors.ink,
                    ),
                    const SizedBox(height: AppGrid.s1),
                    Row(
                      children: [
                        Switch(
                          value: _showLocation,
                          activeThumbColor: Colors.white,
                          activeTrackColor: AppColors.green,
                          onChanged: (v) => setState(() => _showLocation = v),
                        ),
                        const Expanded(
                          child: Text(
                            'Show DIGIPIN (hidden by default)',
                            style: TextStyle(
                              fontSize: AppType.caption,
                              fontWeight: FontWeight.w700,
                              color: AppColors.muted,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppGrid.s1),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: FilledButton(
                        onPressed: _copyCaption,
                        child: const Text('Copy Story Caption'),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _metricRow(_StoryItem s, {required bool light}) => Row(
        children: [
          _metric('DIST', s.dist, light: light),
          _metric('PACE', s.pace, light: light),
          _metric('TIME', s.time, light: light),
        ],
      );

  Widget _metric(String label, String val, {required bool light}) => Expanded(
        child: Column(
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: AppType.caption,
                fontWeight: FontWeight.w700,
                color: light
                    ? Colors.white.withValues(alpha: 0.72)
                    : AppColors.inkSubtle,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              val,
              style: tabularStyle(
                TextStyle(
                  fontSize: AppType.title,
                  fontWeight: FontWeight.w800,
                  color: light ? Colors.white : AppColors.ink,
                ),
              ),
            ),
          ],
        ),
      );
}

class _StoryItem {
  const _StoryItem({
    required this.iso,
    required this.title,
    required this.dist,
    required this.pace,
    required this.time,
    required this.digipin,
    required this.center,
    required this.route,
  });

  final String iso;
  final String title;
  final String dist;
  final String pace;
  final String time;
  final String digipin;
  final LatLng center;
  final List<LatLng> route;
}
