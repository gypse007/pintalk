import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'auth_screens.dart';
import 'theme.dart';
import 'ui/tactile.dart';

/// 5-screen 3D isometric onboarding flow matching the HTML studio prototype.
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
  String _selectedLens = LensPickGrid.currentLensKey();
  static const int _total = 5;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    HapticFeedback.mediumImpact();
    await LensPickGrid.applyLens(LensSpec.fromKey(_selectedLens));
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
      curve: AppMotion.spring,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isLast = _index == _total - 1;
    final reduce = AppMotion.reduced(context);

    return Scaffold(
      backgroundColor: AppColors.cream,
      body: SafeArea(
        child: Column(
          children: [
            // Minimal header
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 10, 14, 0),
              child: Row(
                children: [
                  Container(
                    width: 30,
                    height: 30,
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      color: AppColors.green,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Image.asset(AppIso.core, fit: BoxFit.contain),
                  ),
                  const SizedBox(width: 8),
                  const Text(
                    'PinTalk',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.4,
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
                          fontWeight: FontWeight.w700,
                          color: AppColors.inkSubtle,
                        ),
                      ),
                    ),
                ],
              ),
            ),

            // 5 slides
            Expanded(
              child: PageView(
                controller: _pages,
                onPageChanged: (i) => setState(() => _index = i),
                children: [
                  _SlideShell(
                    isoAsset: AppIso.core,
                    kicker: 'PERSISTENT VOICE',
                    title: 'Talk & see live pins together',
                    body:
                        'Hold to talk in any circle with live GPS. Press Back anytime — your voice stays alive in the floating pill.',
                    card: _MiniPreviewRow(
                      items: const [
                        (Icons.mic_rounded, 'Hold PTT', 'Live Opus'),
                        (Icons.lock_rounded, '2× Tap', 'VOX Lock'),
                        (Icons.chevron_left_rounded, 'Back', 'Keeps Call'),
                      ],
                    ),
                  ),
                  _SlideShell(
                    isoAsset: AppIso.digipin,
                    kicker: 'ZERO SIGNAL NEEDED',
                    title: 'Offline 4m × 4m DIGIPIN',
                    body:
                        'Turn any exact spot into a short, shareable postal grid code. Copy, decode, and navigate without mobile data.',
                    card: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 12),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'OFFLINE PIN',
                                style: TextStyle(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.7,
                                  color: AppColors.inkSubtle,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '495-64P-L3L4',
                                style: tabularStyle(
                                  const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.greenDark,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const CopyDigipinButton(code: '495-64P-L3L4'),
                        ],
                      ),
                    ),
                  ),
                  _SlideShell(
                    isoAsset: AppIso.safezone,
                    kicker: 'GEOFENCES & SAFETY',
                    title: 'Safe Zones & Hold SOS',
                    body:
                        'Draw circular safe zones around gates, camps, or trails. Hold SOS for 1.1s to alert everyone with live Ack tracking.',
                    card: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: AppColors.sosTint,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: const Color(0xFFE7B7A8)),
                      ),
                      child: Row(
                        children: const [
                          Icon(Icons.shield_outlined,
                              color: AppColors.orange, size: 22),
                          SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Prevent accidental triggers — ring fills smoothly while holding.',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: AppColors.onSosTint,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  _SlideShell(
                    isoAsset: AppIso.ops,
                    kicker: 'BUILT FOR MOVEMENT',
                    title: 'One app, 5 morphing lenses',
                    body:
                        'Switch seamlessly between Core, Operations, Cycling, Motorbike (dark glove mode), and Run/Trek without changing apps.',
                    card: _MiniPreviewRow(
                      items: const [
                        (Icons.support_agent_rounded, 'Ops', 'Logs'),
                        (Icons.two_wheeler_rounded, 'Moto', 'Dark PTT'),
                        (Icons.hiking_rounded, 'Trek', 'Crumbs'),
                      ],
                    ),
                  ),
                  // Slide 5: Real 3D Isometric Lens Picker
                  SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(18, 8, 18, 12),
                    child: Column(
                      children: [
                        IsoHeroStage(
                          isoAsset: LensSpec.fromKey(_selectedLens).isoAsset,
                          size: 148,
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Pick your starting lens',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.5,
                            color: AppColors.ink,
                          ),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'You can switch ecosystems anytime right from the Circles header.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 12.5,
                            height: 1.45,
                            color: AppColors.muted,
                          ),
                        ),
                        const SizedBox(height: 16),
                        LensPickGrid(
                          selectedKey: _selectedLens,
                          onSelect: (lens) =>
                              setState(() => _selectedLens = lens.key),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Dots + CTA
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 18),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (var i = 0; i < _total; i++)
                        GestureDetector(
                          onTap: () => _pages.animateToPage(
                            i,
                            duration: const Duration(milliseconds: 260),
                            curve: AppMotion.spring,
                          ),
                          child: AnimatedContainer(
                            duration: Duration(milliseconds: reduce ? 0 : 240),
                            curve: AppMotion.spring,
                            margin: const EdgeInsets.symmetric(horizontal: 3),
                            width: i == _index ? 22 : 7,
                            height: 7,
                            decoration: BoxDecoration(
                              color: i == _index
                                  ? AppColors.green
                                  : AppColors.border,
                              borderRadius: BorderRadius.circular(99),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  TactilePress(
                    onTap: _next,
                    child: Container(
                      height: 50,
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: AppColors.green,
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x380E6B5B),
                            blurRadius: 18,
                            offset: Offset(0, 8),
                          ),
                        ],
                      ),
                      child: Center(
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              isLast ? 'Enter Circles' : 'Continue',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 14.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(width: 6),
                            const Icon(Icons.arrow_forward_rounded,
                                color: Colors.white, size: 17),
                          ],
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
}

class _SlideShell extends StatelessWidget {
  const _SlideShell({
    required this.isoAsset,
    required this.kicker,
    required this.title,
    required this.body,
    required this.card,
  });

  final String isoAsset;
  final String kicker;
  final String title;
  final String body;
  final Widget card;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
      child: Column(
        children: [
          IsoHeroStage(isoAsset: isoAsset, size: 190),
          const SizedBox(height: 14),
          Text(
            kicker,
            style: const TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.9,
              color: AppColors.green,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.6,
              color: AppColors.ink,
            ),
          ),
          const SizedBox(height: 8),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 320),
            child: Text(
              body,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13.5,
                height: 1.48,
                color: AppColors.muted,
              ),
            ),
          ),
          const SizedBox(height: 20),
          card,
        ],
      ),
    );
  }
}

class _MiniPreviewRow extends StatelessWidget {
  const _MiniPreviewRow({required this.items});

  final List<(IconData, String, String)> items;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: AppColors.greenSoft,
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Icon(items[i].$1,
                        size: 18, color: AppColors.greenDark),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    items[i].$2,
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: AppColors.ink,
                    ),
                  ),
                  Text(
                    items[i].$3,
                    style: const TextStyle(
                      fontSize: 10,
                      color: AppColors.inkSubtle,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}
