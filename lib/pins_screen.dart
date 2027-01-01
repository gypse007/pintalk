import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'digipin.dart';
import 'digipin_ui.dart';
import 'geofence.dart';
import 'theme.dart';
import 'ui/tactile.dart';

/// Screen 4: Pins & Zones — dark-teal gradient hero card with 3D DIGIPIN tile,
/// inline 10-char DIGIPIN lookup, offline vault cards, and Safe Zone switches.
class PinsScreen extends StatefulWidget {
  const PinsScreen({super.key});

  @override
  State<PinsScreen> createState() => _PinsScreenState();
}

class _PinsScreenState extends State<PinsScreen> {
  final GeofenceStore _store = GeofenceStore('global');
  final TextEditingController _search = TextEditingController();
  bool _loading = true;
  String? _error;
  List<SafeZone> _zones = const [];
  final Set<String> _enabledZones = <String>{};

  static const _savedPins = <(String, String, String)>[
    ('495-64P-L3L4', 'Base Camp · Gate A', 'Cached offline · 4m grid'),
    ('39J-49L-L8T4', 'Medical Tent', 'Operations sector pin'),
    ('4F2-88M-K2C1', 'Regroup Point', 'Last ride marker'),
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await _store.load();
      if (!mounted) return;
      setState(() {
        _zones = List<SafeZone>.from(_store.zones);
        _enabledZones
          ..clear()
          ..addAll(_zones.map((z) => z.id));
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Could not load saved zones right now.';
        _loading = false;
      });
    }
  }

  void _locatePin() {
    final raw = _search.text.trim().toUpperCase();
    if (raw.isEmpty) {
      showDigipinLookupSheet(context);
      return;
    }
    final decoded = Digipin.decode(raw);
    if (decoded == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter a valid 10-character DIGIPIN.')),
      );
      return;
    }
    HapticFeedback.mediumImpact();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Decoded $raw → ${decoded.latitude.toStringAsFixed(5)}, ${decoded.longitude.toStringAsFixed(5)}',
        ),
      ),
    );
  }

  void _copy(String code) {
    Clipboard.setData(ClipboardData(text: code));
    HapticFeedback.selectionClick();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Copied $code')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 118),
      children: [
        // Header
        Row(
          children: [
            const Expanded(
              child: Text(
                'Pins & Zones',
                style: TextStyle(
                  fontSize: 27,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.8,
                  color: AppColors.ink,
                ),
              ),
            ),
            TactilePress(
              onTap: () => showDigipinLookupSheet(context),
              child: Container(
                width: 34,
                height: 34,
                decoration: const BoxDecoration(
                  color: AppColors.green,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: Color(0x470E6B5B),
                      blurRadius: 12,
                      offset: Offset(0, 4),
                    ),
                  ],
                ),
                child: const Icon(Icons.add_rounded,
                    size: 20, color: Colors.white),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // Dark-teal gradient hero card with 3D DIGIPIN icon
        EcoHeroCard(
          kicker: '100% offline spatial vault',
          title: '495-64P-L3L4',
          subtitle: 'Your current 4m × 4m DIGIPIN grid cell. Zero signal required.',
          ctaLabel: 'Copy pin',
          ctaIcon: Icons.copy_rounded,
          isoAsset: AppIso.digipin,
          gradient: const [Color(0xFF0E6B5B), Color(0xFF19201D)],
          onTap: () => _copy('495-64P-L3L4'),
        ),
        const SizedBox(height: 12),

        // Inline DIGIPIN search + Locate CTA
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _search,
                textCapitalization: TextCapitalization.characters,
                style: tabularStyle(
                  const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.ink,
                  ),
                ),
                decoration: InputDecoration(
                  hintText: 'Enter 10-char DIGIPIN…',
                  filled: true,
                  fillColor: Colors.white,
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(13),
                    borderSide:
                        const BorderSide(color: AppColors.border, width: 1.5),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(13),
                    borderSide:
                        const BorderSide(color: AppColors.border, width: 1.5),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(13),
                    borderSide:
                        const BorderSide(color: AppColors.green, width: 1.5),
                  ),
                ),
                onSubmitted: (_) => _locatePin(),
              ),
            ),
            const SizedBox(width: 8),
            TactilePress(
              onTap: _locatePin,
              child: Container(
                height: 44,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(
                  color: AppColors.green,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: const Center(
                  child: Text(
                    'Locate',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),

        const Padding(
          padding: EdgeInsets.fromLTRB(2, 0, 2, 6),
          child: Text(
            'SAVED OFFLINE PINS',
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.7,
              color: AppColors.inkSubtle,
            ),
          ),
        ),
        for (final pin in _savedPins)
          Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: AppColors.greenSoft,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          pin.$1,
                          style: tabularStyle(
                            const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: AppColors.greenDark,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        pin.$2,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.ink,
                        ),
                      ),
                      Text(
                        pin.$3,
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.inkSubtle,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                CopyDigipinButton(code: pin.$1),
              ],
            ),
          ),

        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'SAFE ZONES (GEOFENCES)',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.7,
                color: AppColors.inkSubtle,
              ),
            ),
            Text(
              '${_enabledZones.length} active',
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: AppColors.greenDark,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),

        if (_loading)
          const LoadingSkeletonCard(height: 84)
        else if (_error != null)
          ErrorStateCard(
            title: 'Could not load zones',
            body: _error!,
            onRetry: _load,
          )
        else if (_zones.isEmpty)
          const EmptyStateCard(
            isoAsset: AppIso.safezone,
            title: 'No Safe Zones yet',
            body:
                'Long-press any map inside a Live Room to create a circular geofence.',
          )
        else
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              children: [
                for (var i = 0; i < _zones.length; i++)
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: BoxDecoration(
                      border: i < _zones.length - 1
                          ? const Border(
                              bottom: BorderSide(color: AppColors.border))
                          : null,
                    ),
                    child: Row(
                      children: [
                        const IsoArt(asset: AppIso.safezone, size: 36),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _zones[i].name,
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.ink,
                                ),
                              ),
                              Text(
                                '${_zones[i].radiusMeters.round()} m radius',
                                style: tabularStyle(
                                  const TextStyle(
                                    fontSize: 11.5,
                                    color: AppColors.inkSubtle,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Switch(
                          value: _enabledZones.contains(_zones[i].id),
                          activeThumbColor: Colors.white,
                          activeTrackColor: AppColors.green,
                          onChanged: (on) {
                            HapticFeedback.selectionClick();
                            setState(() {
                              on
                                  ? _enabledZones.add(_zones[i].id)
                                  : _enabledZones.remove(_zones[i].id);
                            });
                          },
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}
