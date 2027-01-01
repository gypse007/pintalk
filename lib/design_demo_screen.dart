import 'package:flutter/material.dart';

import 'theme.dart';
import 'ui/tactile.dart';

/// Phase 1 showcase screen displaying every PinTalk color token, motion rule,
/// 3D isometric icon, micro-interaction, and async state card on one page.
class DesignDemoScreen extends StatefulWidget {
  const DesignDemoScreen({super.key});

  @override
  State<DesignDemoScreen> createState() => _DesignDemoScreenState();
}

class _DesignDemoScreenState extends State<DesignDemoScreen> {
  int _seg = 0;
  ClosureState _closure = ClosureState.sent;
  int _pinKey = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Design system & motion')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
        children: [
          _heading('Colors (Daylight palette)'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: const [
              _Swatch('Teal', AppColors.green, Colors.white),
              _Swatch('Terracotta', AppColors.orange, Colors.white),
              _Swatch('Call Bar', AppColors.callBar, Colors.white),
              _Swatch('Cream', AppColors.cream, AppColors.ink),
              _Swatch('Sand', AppColors.sand, AppColors.ink),
              _Swatch('Amber', AppColors.amberSoft, AppColors.amberInk),
              _Swatch('SOS Tint', AppColors.sosTint, AppColors.onSosTint),
            ],
          ),
          const SizedBox(height: 22),
          _heading('3D isometric assets'),
          GridView.count(
            crossAxisCount: 4,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            children: const [
              _IsoTile('Core', AppIso.core, float: true),
              _IsoTile('Ops', AppIso.ops),
              _IsoTile('Cycle', AppIso.cycle),
              _IsoTile('Moto', AppIso.moto),
              _IsoTile('Trek', AppIso.trek),
              _IsoTile('DIGIPIN', AppIso.digipin),
              _IsoTile('Zone', AppIso.safezone),
              _IsoTile('Battery', AppIso.battery),
            ],
          ),
          const SizedBox(height: 22),
          _heading('Micro-interactions'),
          LiquidSegmentBar(
            labels: const ['Core', 'Ops', 'Ride'],
            selected: _seg,
            onSelected: (i) => setState(() => _seg = i),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const CopyDigipinButton(code: '422-6J5-CK59'),
              HoldSosButton(
                onTrigger: () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('SOS confirmed (demo)')),
                  );
                },
              ),
              TactilePress(
                onTap: () => setState(() => _pinKey++),
                child: BouncePin(
                  key: ValueKey(_pinKey),
                  child: Container(
                    height: 44,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      color: AppColors.greenSoft,
                      borderRadius: BorderRadius.circular(AppRadii.pill),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.push_pin_rounded,
                            size: 16, color: AppColors.green),
                        SizedBox(width: 6),
                        Text(
                          'Drop pin',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: AppColors.onGreenSoft,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: ClosureState.values
                .map(
                  (s) => GestureDetector(
                    onTap: () => setState(() => _closure = s),
                    child: Opacity(
                      opacity: _closure == s ? 1 : 0.65,
                      child: ClosurePill(state: s),
                    ),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 22),
          _heading('States (Empty · Loading · Error)'),
          const EmptyStateCard(
            isoAsset: AppIso.digipin,
            title: 'No saved pins yet',
            body: 'Drop a pin on the map or decode an offline DIGIPIN to save it here.',
          ),
          const SizedBox(height: 10),
          const LoadingSkeletonCard(),
          const SizedBox(height: 10),
          ErrorStateCard(
            title: 'Could not reach server',
            body: 'Check signal or retry. Offline DIGIPIN tools still work.',
            onRetry: () {},
          ),
        ],
      ),
    );
  }

  Widget _heading(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Text(
          text,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w800,
            color: AppColors.muted,
            letterSpacing: 0.3,
          ),
        ),
      );
}

class _Swatch extends StatelessWidget {
  const _Swatch(this.label, this.bg, this.fg);

  final String label;
  final Color bg;
  final Color fg;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 96,
      height: 52,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppRadii.sm),
        border: Border.all(color: AppColors.border.withValues(alpha: 0.5)),
      ),
      child: Text(
        label,
        style: TextStyle(color: fg, fontSize: 12, fontWeight: FontWeight.w700),
      ),
    );
  }
}

class _IsoTile extends StatelessWidget {
  const _IsoTile(this.label, this.asset, {this.float = false});

  final String label;
  final String asset;
  final bool float;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: AppColors.surfaceLowest,
        borderRadius: BorderRadius.circular(AppRadii.sm),
        border: Border.all(color: AppColors.surfaceHigh),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Expanded(child: IsoArt(asset: asset, size: 48, float: float)),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}
