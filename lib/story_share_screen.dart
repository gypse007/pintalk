import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'theme.dart';
import 'ui/tactile.dart';

/// Phase 6: 9:16 Story Share screen.
/// Privacy-first: exact location / DIGIPIN is hidden by default until the user
/// explicitly opts in.
class StoryShareScreen extends StatefulWidget {
  const StoryShareScreen({
    super.key,
    this.title = 'Morning Circle',
    this.metric = '12 min · Clear voice',
    this.digipin = '422-6J5-CK59',
    this.isoAsset = AppIso.core,
  });

  final String title;
  final String metric;
  final String digipin;
  final String isoAsset;

  @override
  State<StoryShareScreen> createState() => _StoryShareScreenState();
}

class _StoryShareScreenState extends State<StoryShareScreen> {
  int _template = 0; // 0 Pill, 1 Coords, 2 Oval
  int _backdrop = 0;
  bool _includeLocation = false; // Hidden by default for privacy!

  static const _backdrops = <List<Color>>[
    [Color(0xFF0E6B5B), Color(0xFF094F43)],
    [Color(0xFF19201D), Color(0xFF2E3B35)],
    [Color(0xFFB32B00), Color(0xFF6E1A00)],
  ];

  String _caption() {
    final loc = _includeLocation ? ' · DIGIPIN ${widget.digipin}' : '';
    return '${widget.title} on PinTalk — ${widget.metric}$loc';
  }

  @override
  Widget build(BuildContext context) {
    final grad = _backdrops[_backdrop];
    return Scaffold(
      appBar: AppBar(title: const Text('Story Share')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          Center(
            child: AspectRatio(
              aspectRatio: 9 / 14,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 420),
                child: AnimatedContainer(
                  duration: AppMotion.adapt(context, AppMotion.normal),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: grad,
                    ),
                    borderRadius: BorderRadius.circular(AppRadii.lg),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x2A151B18),
                        blurRadius: 24,
                        offset: Offset(0, 10),
                      ),
                    ],
                  ),
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'PinTalk',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.16),
                              borderRadius:
                                  BorderRadius.circular(AppRadii.pill),
                            ),
                            child: Text(
                              _includeLocation
                                  ? 'Location visible'
                                  : 'Location hidden',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      Column(
                        children: [
                          IsoArt(asset: widget.isoAsset, size: 96, float: true),
                          const SizedBox(height: 16),
                          _templateBadge(),
                        ],
                      ),
                      Text(
                        widget.title,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          LiquidSegmentBar(
            labels: const ['Pill', 'Coords', 'Oval'],
            selected: _template,
            onSelected: (i) => setState(() => _template = i),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              const Text(
                'Backdrop',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
              ),
              const SizedBox(width: 12),
              for (var i = 0; i < _backdrops.length; i++)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: TactilePress(
                    onTap: () => setState(() => _backdrop = i),
                    child: Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(colors: _backdrops[i]),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: _backdrop == i
                              ? AppColors.ink
                              : Colors.transparent,
                          width: 2.5,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text(
              'Include DIGIPIN location',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5),
            ),
            subtitle: const Text(
              'Hidden by default so you never leak your spot.',
              style: TextStyle(fontSize: 12.5, color: AppColors.muted),
            ),
            value: _includeLocation,
            activeThumbColor: AppColors.green,
            onChanged: (v) => setState(() => _includeLocation = v),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: _caption()));
              HapticFeedback.selectionClick();
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Story caption copied')),
              );
            },
            icon: const Icon(Icons.copy_rounded, size: 18),
            label: const Text('Copy caption'),
          ),
        ],
      ),
    );
  }

  Widget _templateBadge() {
    final text = _includeLocation ? widget.digipin : widget.metric;
    if (_template == 2) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 18),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: Colors.white30),
        ),
        child: Text(
          text,
          style: tabularStyle(
            const TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      );
    }
    if (_template == 1) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.35),
          borderRadius: BorderRadius.circular(AppRadii.sm),
        ),
        child: Column(
          children: [
            Text(
              _includeLocation ? 'DIGIPIN' : 'SUMMARY',
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.2,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              text,
              style: tabularStyle(
                const TextStyle(
                  color: Colors.white,
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
      );
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppRadii.pill),
      ),
      child: Text(
        text,
        style: tabularStyle(
          const TextStyle(
            color: AppColors.ink,
            fontSize: 14,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }
}
