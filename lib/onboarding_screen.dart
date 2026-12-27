import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'ecosystem.dart';
import 'theme.dart';
import 'ui/tactile.dart';

/// 5-screen visual-first onboarding flow for PinTalk.
///
/// Stored once via `SharedPreferences` key `onboarding_done`. Users can also
/// replay it anytime from the `Me` tab.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, required this.onFinished});

  static const String prefsKey = 'onboarding_done';

  final VoidCallback onFinished;

  static Future<bool> isDone() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(prefsKey) ?? false;
  }

  static Future<void> markDone() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(prefsKey, true);
  }

  static Future<void> reset() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(prefsKey, false);
  }

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _pages = PageController();
  int _index = 0;
  int _demoSolo = 1; // Interactive preview on Slide 3

  static const int _total = 5;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    HapticFeedback.mediumImpact();
    await OnboardingScreen.markDone();
    if (mounted) widget.onFinished();
  }

  void _next() {
    HapticFeedback.selectionClick();
    if (_index >= _total - 1) {
      _finish();
      return;
    }
    _pages.nextPage(
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isLast = _index == _total - 1;
    return Scaffold(
      backgroundColor: AppColors.cream,
      body: SafeArea(
        child: Column(
          children: [
            // Top bar: brand + step counter + Skip
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 14, 4),
              child: Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: AppColors.orange,
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: const Icon(Icons.mic, color: Colors.white, size: 19),
                  ),
                  const SizedBox(width: 9),
                  const Text(
                    'PinTalk',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: AppColors.ink,
                    ),
                  ),
                  const Spacer(),
                  if (!isLast)
                    TextButton(
                      onPressed: _finish,
                      child: const Text(
                        'Skip',
                        style: TextStyle(
                          color: AppColors.muted,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                ],
              ),
            ),

            // 5-page carousel
            Expanded(
              child: PageView(
                controller: _pages,
                onPageChanged: (i) => setState(() => _index = i),
                children: [
                  _slide(
                    step: '1 / 5',
                    title: 'Talk & see live pins\non one screen',
                    body:
                        'Hold or tap to talk with zero typing. Your group stays '
                        'on the map while you move.',
                    visual: _voiceMapVisual(),
                  ),
                  _slide(
                    step: '2 / 5',
                    title: 'Back never drops\nyour call',
                    body:
                        'Minimize into the compact call bar or swipe the '
                        'floating Dynamic Island while using any other app.',
                    visual: _backgroundCallVisual(),
                  ),
                  _slide(
                    step: '3 / 5',
                    title: 'Mute anyone or\nisolate one voice',
                    body:
                        'In circles of up to 8, silence noisy mics or focus on '
                        'a single teammate. Tap a dot below to preview.',
                    visual: _groupAudioVisual(),
                  ),
                  _slide(
                    step: '4 / 5',
                    title: 'Safe zones & offline\nDIGIPIN sharing',
                    body:
                        'Long-press the map to create geofence alerts, guide '
                        'in-app with live bearings, or share 4 m DIGIPIN codes.',
                    visual: _geofenceDigipinVisual(),
                  ),
                  _slide(
                    step: '5 / 5',
                    title: 'Pick your PinTalk\nlens to start',
                    body:
                        'Same instant voice & live map — switch lenses anytime '
                        'from the top pill on Circles.',
                    visual: _lensPickerVisual(),
                  ),
                ],
              ),
            ),

            // Bottom progress dots + Next / Get Started button
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
              child: Row(
                children: [
                  Row(
                    children: [
                      for (var i = 0; i < _total; i++)
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 220),
                          margin: const EdgeInsets.only(right: 6),
                          width: i == _index ? 24 : 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: i == _index
                                ? AppColors.orange
                                : AppColors.surfaceHighest,
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                    ],
                  ),
                  const Spacer(),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor:
                          isLast ? AppColors.green : AppColors.orange,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 22,
                        vertical: 14,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                    onPressed: _next,
                    icon: Icon(
                      isLast
                          ? Icons.check_rounded
                          : Icons.arrow_forward_rounded,
                      size: 19,
                    ),
                    label: Text(
                      isLast ? 'Get started' : 'Next',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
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

  Widget _slide({
    required String step,
    required String title,
    required String body,
    required Widget visual,
  }) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Center(child: visual),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: AppColors.sand,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              step,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: AppColors.muted,
                letterSpacing: 0.6,
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            title,
            style: const TextStyle(
              fontSize: 28,
              height: 1.12,
              fontWeight: FontWeight.w800,
              color: AppColors.ink,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            body,
            style: const TextStyle(
              fontSize: 15,
              height: 1.42,
              color: AppColors.muted,
            ),
          ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }

  // Slide 1 visual: live radar card with pulsing pins
  Widget _voiceMapVisual() {
    return Container(
      width: double.infinity,
      height: 280,
      decoration: BoxDecoration(
        color: AppColors.greenSoft,
        borderRadius: BorderRadius.circular(32),
        border: Border.all(color: AppColors.green.withValues(alpha: 0.16)),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: 210,
            height: 210,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.green.withValues(alpha: 0.18)),
            ),
          ),
          Container(
            width: 132,
            height: 132,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.green.withValues(alpha: 0.28)),
            ),
          ),
          Positioned(
            top: 48,
            left: 62,
            child: _miniAvatar('RK', AppColors.green, '420 m'),
          ),
          Positioned(
            bottom: 58,
            right: 54,
            child: _miniAvatar('AN', AppColors.ink, '680 m'),
          ),
          Container(
            width: 68,
            height: 68,
            decoration: BoxDecoration(
              color: AppColors.orange,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: AppColors.orange.withValues(alpha: 0.28),
                  spreadRadius: 12,
                ),
              ],
            ),
            child: const Icon(Icons.mic, color: Colors.white, size: 32),
          ),
        ],
      ),
    );
  }

  // Slide 2 visual: Dynamic Island pill + Mini Call Bar
  Widget _backgroundCallVisual() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 280,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          decoration: BoxDecoration(
            color: const Color(0xFF111716),
            borderRadius: BorderRadius.circular(28),
            boxShadow: const [
              BoxShadow(color: Color(0x3314201F), blurRadius: 20, offset: Offset(0, 8)),
            ],
          ),
          child: const Row(
            children: [
              PulseOrb(color: Color(0xFF34D399), size: 9),
              SizedBox(width: 9),
              Expanded(
                child: Text(
                  'Weekend Crew · 420 m',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                '1/3',
                style: TextStyle(
                  color: Color(0xFF9DE6CF),
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.ink,
            borderRadius: BorderRadius.circular(22),
          ),
          child: Row(
            children: [
              const PulseOrb(color: AppColors.orange, size: 9),
              const SizedBox(width: 10),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Rahul speaking',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                    Text(
                      'Minimized · audio & GPS live',
                      style: TextStyle(
                        color: Color(0xB3FFFFFF),
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                width: 36,
                height: 36,
                decoration: const BoxDecoration(
                  color: AppColors.orange,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.mic, color: Colors.white, size: 18),
              ),
              const SizedBox(width: 8),
              Container(
                width: 36,
                height: 36,
                decoration: const BoxDecoration(
                  color: Color(0xFFB3261E),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.call_end_rounded, color: Colors.white, size: 18),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // Slide 3 visual: interactive voice isolation preview
  Widget _groupAudioVisual() {
    final people = const [('AR', 'Aarav'), ('PR', 'Priya'), ('NK', 'Nikhil'), ('DV', 'Divya')];
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: const Color(0xFFECE9E1)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              for (var i = 0; i < people.length; i++)
                TactilePress(
                  onTap: () => setState(() => _demoSolo = i),
                  child: Column(
                    children: [
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        width: 54,
                        height: 54,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: _demoSolo == i
                              ? AppColors.orange
                              : AppColors.sand,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: _demoSolo == i
                                ? AppColors.orangeDark
                                : Colors.transparent,
                            width: 2.5,
                          ),
                        ),
                        child: Text(
                          people[i].$1,
                          style: TextStyle(
                            color: _demoSolo == i
                                ? Colors.white
                                : AppColors.muted,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        people[i].$2,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: _demoSolo == i
                              ? FontWeight.w800
                              : FontWeight.w500,
                          color: _demoSolo == i
                              ? AppColors.ink
                              : AppColors.muted,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            decoration: BoxDecoration(
              color: AppColors.greenSoft,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.graphic_eq_rounded, size: 17, color: AppColors.green),
                const SizedBox(width: 7),
                Text(
                  'Voice isolated: ${people[_demoSolo].$2} only',
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.green,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // Slide 4 visual: Geofence ring + clickable DIGIPIN
  Widget _geofenceDigipinVisual() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: AppColors.sand,
        borderRadius: BorderRadius.circular(28),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 132,
            height: 132,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: const Color(0x1F0B6B5D),
              shape: BoxShape.circle,
              border: Border.all(
                color: AppColors.green,
                width: 2,
              ),
            ),
            child: const Icon(
              Icons.radar_rounded,
              color: AppColors.green,
              size: 46,
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.green.withValues(alpha: 0.3)),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.grid_3x3_rounded, size: 16, color: AppColors.green),
                SizedBox(width: 6),
                Text(
                  '39J-49L-L8T4',
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: AppColors.green,
                    letterSpacing: 0.8,
                  ),
                ),
                SizedBox(width: 8),
                Icon(Icons.share_rounded, size: 16, color: AppColors.muted),
                SizedBox(width: 6),
                Icon(Icons.near_me_rounded, size: 16, color: AppColors.orange),
              ],
            ),
          ),
          const SizedBox(height: 10),
          const Text(
            'Offline 4 m × 4 m code · Copy, share, or guide',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.muted,
            ),
          ),
        ],
      ),
    );
  }

  // Slide 5 visual: live Lens selector (Core / Operations / Ride)
  Widget _lensPickerVisual() {
    return ValueListenableBuilder<Ecosystem?>(
      valueListenable: Ecosystem.current,
      builder: (context, chosen, _) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          EcoCard(
            title: 'Core',
            subtitle: 'Minimal voice, live map & safe zones',
            icon: Icons.radar_rounded,
            selected: chosen == null,
            onTap: () => Ecosystem.choose(null),
          ),
          const SizedBox(height: 10),
          for (final e in Ecosystem.values) ...[
            EcoCard(
              title: e.title,
              subtitle: e.who,
              icon: e.icon,
              selected: chosen == e,
              onTap: () => Ecosystem.choose(e),
            ),
            const SizedBox(height: 10),
          ],
        ],
      ),
    );
  }

  Widget _miniAvatar(String initials, Color color, String dist) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 46,
          height: 46,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 3),
          ),
          child: Text(
            initials,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w800,
              fontSize: 13,
            ),
          ),
        ),
        const SizedBox(height: 4),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            dist,
            style: const TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: AppColors.ink,
            ),
          ),
        ),
      ],
    );
  }
}
