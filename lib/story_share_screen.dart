import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'theme.dart';
import 'ui/tactile.dart';

/// Screen 7: 9:16 Strava-style Story Share Studio.
/// Backdrops: Asphalt | Forest | Terra. Templates: Pill | Coords | Oval.
/// Location / DIGIPIN hidden by default for privacy.
class StoryShareScreen extends StatefulWidget {
  const StoryShareScreen({super.key, this.initialIndex = 0});

  final int initialIndex;

  @override
  State<StoryShareScreen> createState() => _StoryShareScreenState();
}

class _StoryShareScreenState extends State<StoryShareScreen> {
  int _backdrop = 0; // 0 Asphalt, 1 Forest, 2 Terra
  int _template = 0; // 0 Pill, 1 Coords, 2 Oval
  bool _showLocation = false;
  late int _actIdx = widget.initialIndex % _stories.length;

  static const _stories = <(String, String, String, String, String, String)>[
    (
      AppIso.moto,
      'Dawn Highway Convoy',
      '38.2 km',
      '64 km/h',
      '00:36',
      '495-64P-L3L4',
    ),
    (
      AppIso.ops,
      'Evening Crowd Shift',
      '4 zones',
      '11 logs',
      '2h 10m',
      '39J-49L-L8T4',
    ),
    (
      AppIso.trek,
      'Ridge Trail Meetup',
      '6.4 km',
      '184 m',
      '1h 12m',
      '4F2-88M-K2C1',
    ),
  ];

  LinearGradient _bgGradient() => switch (_backdrop) {
        1 => const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF174B3E), Color(0xFF0D2D25), Color(0xFF071A15)],
          ),
        2 => const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF5C2211), Color(0xFF2B130B), Color(0xFF140906)],
          ),
        _ => const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF2D3330), Color(0xFF171B19), Color(0xFF0D100F)],
          ),
      };

  void _copyCaption() {
    final s = _stories[_actIdx];
    final pin = _showLocation ? ' · DIGIPIN ${s.$6}' : '';
    final text = 'PinTalk · ${s.$2} — ${s.$3} · ${s.$4} · ${s.$5}$pin';
    Clipboard.setData(ClipboardData(text: text));
    HapticFeedback.mediumImpact();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Story caption copied!')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = _stories[_actIdx];
    final isCoords = _template == 1;
    final isOval = _template == 2;

    return Scaffold(
      backgroundColor: AppColors.cream,
      appBar: AppBar(
        title: const Text(
          'Story Share',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 19),
        ),
        actions: [
          TextButton(
            onPressed: () =>
                setState(() => _actIdx = (_actIdx + 1) % _stories.length),
            child: const Text(
              'Next',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: AppColors.greenDark,
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            // 9:16 Preview Card
            Expanded(
              child: Container(
                margin: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  gradient: _bgGradient(),
                  borderRadius: BorderRadius.circular(28),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x470F1714),
                      blurRadius: 34,
                      offset: Offset(0, 16),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    // Top lockup
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 24,
                              height: 24,
                              padding: const EdgeInsets.all(3),
                              decoration: BoxDecoration(
                                color: AppColors.green,
                                borderRadius: BorderRadius.circular(7),
                              ),
                              child: Image.asset(AppIso.core),
                            ),
                            const SizedBox(width: 7),
                            const Text(
                              'PinTalk',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                        Text(
                          _showLocation ? s.$6 : 'Location Hidden',
                          style: tabularStyle(
                            TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: Colors.white.withValues(alpha: 0.78),
                            ),
                          ),
                        ),
                      ],
                    ),

                    // Center stage (with optional Oval mask)
                    Expanded(
                      child: Container(
                        width: double.infinity,
                        margin: EdgeInsets.symmetric(
                          horizontal: isOval ? 16 : 0,
                          vertical: 14,
                        ),
                        padding: const EdgeInsets.all(18),
                        decoration: isOval
                            ? BoxDecoration(
                                borderRadius: BorderRadius.circular(999),
                                color: Colors.black.withValues(alpha: 0.2),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.28),
                                  width: 1.5,
                                ),
                              )
                            : null,
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            IsoArt(asset: s.$1, size: 96, float: true),
                            const SizedBox(height: 8),
                            Text(
                              s.$2,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.3,
                              ),
                            ),
                            const SizedBox(height: 12),
                            SizedBox(
                              width: double.infinity,
                              height: 92,
                              child: CustomPaint(
                                painter: StoryRoutePainter(
                                  accent: _backdrop == 1
                                      ? AppColors.mint
                                      : const Color(0xFFFB923C),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    // Bottom metric pill (Pill / Oval vs Coords)
                    Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: isCoords ? 6 : 11,
                      ),
                      decoration: BoxDecoration(
                        color: isCoords ? Colors.transparent : Colors.white,
                        borderRadius: BorderRadius.circular(99),
                        boxShadow: isCoords
                            ? const []
                            : const [
                                BoxShadow(
                                  color: Color(0x40000000),
                                  blurRadius: 22,
                                  offset: Offset(0, 8),
                                ),
                              ],
                      ),
                      child: Row(
                        children: [
                          _metric('Dist', s.$3, light: isCoords),
                          _metric('Pace / Log', s.$4, light: isCoords),
                          _metric('Time', s.$5, light: isCoords),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Controls
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: LiquidSegmentBar(
                          labels: const ['Asphalt', 'Forest', 'Terra'],
                          selected: _backdrop,
                          onSelected: (i) => setState(() => _backdrop = i),
                          height: 36,
                          activeTextColor: AppColors.ink,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: LiquidSegmentBar(
                          labels: const ['Pill', 'Coords', 'Oval'],
                          selected: _template,
                          onSelected: (i) => setState(() => _template = i),
                          height: 36,
                          activeTextColor: AppColors.ink,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Switch(
                        value: _showLocation,
                        activeThumbColor: Colors.white,
                        activeTrackColor: AppColors.green,
                        onChanged: (v) => setState(() => _showLocation = v),
                      ),
                      const SizedBox(width: 4),
                      const Expanded(
                        child: Text(
                          'Include DIGIPIN code (hidden by default)',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppColors.muted,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  TactilePress(
                    onTap: _copyCaption,
                    child: Container(
                      height: 48,
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: AppColors.green,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: const Center(
                        child: Text(
                          'Copy Story Caption',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _metric(String label, String val, {required bool light}) => Expanded(
        child: Column(
          children: [
            Text(
              label.toUpperCase(),
              style: TextStyle(
                fontSize: 8.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.6,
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
                  fontSize: light ? 16 : 14.5,
                  fontWeight: FontWeight.w800,
                  color: light ? Colors.white : AppColors.ink,
                ),
              ),
            ),
          ],
        ),
      );
}
