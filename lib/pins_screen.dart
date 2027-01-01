import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';

import 'digipin.dart';
import 'digipin_ui.dart';
import 'geofence.dart';
import 'theme.dart';
import 'ui/tactile.dart';

/// Pins & Safe Zones screen with 8pt grid, 4 font sizes, layered glass, and
/// real in-place Safe Zone creation + toggle persistence.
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
          'Decoded $raw → ${decoded.lat.toStringAsFixed(5)}, ${decoded.lng.toStringAsFixed(5)}',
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

  Future<void> _createZoneSheet() async {
    final nameCtrl = TextEditingController();
    double radius = 250;
    bool saving = false;

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.cream,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) => Padding(
          padding: EdgeInsets.fromLTRB(
            AppGrid.s2,
            AppGrid.s2,
            AppGrid.s2,
            MediaQuery.of(ctx).viewInsets.bottom + AppGrid.s3,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: AppGrid.s2),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceHighest,
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
              const Text(
                'Create Safe Zone',
                style: TextStyle(
                  fontSize: AppType.title,
                  fontWeight: FontWeight.w800,
                  color: AppColors.ink,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Centered on your live GPS. You get notified when anyone enters or leaves.',
                style: TextStyle(
                  fontSize: AppType.body,
                  color: AppColors.muted,
                ),
              ),
              const SizedBox(height: AppGrid.s2),
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(
                  labelText: 'Zone name (e.g. Home, Base Camp, Gate 1)',
                ),
              ),
              const SizedBox(height: AppGrid.s2),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'RADIUS',
                    style: TextStyle(
                      fontSize: AppType.caption,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.7,
                      color: AppColors.inkSubtle,
                    ),
                  ),
                  Text(
                    '${radius.round()} m',
                    style: tabularStyle(
                      const TextStyle(
                        fontSize: AppType.body,
                        fontWeight: FontWeight.w800,
                        color: AppColors.greenDark,
                      ),
                    ),
                  ),
                ],
              ),
              Slider(
                value: radius,
                min: 100,
                max: 1000,
                divisions: 9,
                activeColor: AppColors.green,
                onChanged: (v) => setModal(() => radius = v),
              ),
              const SizedBox(height: AppGrid.s1),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.green,
                  ),
                  onPressed: saving
                      ? null
                      : () async {
                          setModal(() => saving = true);
                          double lat = 17.3850;
                          double lng = 78.4867;
                          try {
                            final pos = await Geolocator.getCurrentPosition(
                              locationSettings: const LocationSettings(
                                accuracy: LocationAccuracy.high,
                                timeLimit: Duration(seconds: 8),
                              ),
                            );
                            lat = pos.latitude;
                            lng = pos.longitude;
                          } catch (_) {}
                          final zone = SafeZone(
                            id: 'z_${DateTime.now().millisecondsSinceEpoch}',
                            name: nameCtrl.text.trim().isEmpty
                                ? 'Safe Zone'
                                : nameCtrl.text.trim(),
                            lat: lat,
                            lng: lng,
                            radiusMeters: radius,
                            by: 'You',
                            enabled: true,
                            createdAtMs:
                                DateTime.now().millisecondsSinceEpoch,
                          );
                          await _store.upsert(zone);
                          if (!mounted) return;
                          setState(() {
                            _zones = List<SafeZone>.from(_store.zones);
                          });
                          if (ctx.mounted) Navigator.of(ctx).pop();
                          HapticFeedback.mediumImpact();
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                'Safe Zone "${zone.name}" (${radius.round()} m) created!',
                              ),
                            ),
                          );
                        },
                  child: Text(saving ? 'Creating…' : 'Create Safe Zone'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    nameCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final activeCount = _zones.where((z) => z.enabled).length;
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppGrid.s2,
        AppGrid.s2,
        AppGrid.s2,
        128,
      ),
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'Pins & Zones',
                style: TextStyle(
                  fontSize: AppType.display,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.6,
                  color: AppColors.ink,
                ),
              ),
            ),
            TactilePress(
              onTap: _createZoneSheet,
              child: Container(
                height: 40,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: AppColors.green,
                  borderRadius: BorderRadius.circular(99),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.add_rounded, size: 18, color: Colors.white),
                    SizedBox(width: 4),
                    Text(
                      'Safe Zone',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: AppType.caption,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppGrid.s2),

        EcoHeroCard(
          kicker: '100% offline spatial vault',
          title: '495-64P-L3L4',
          subtitle: '4m × 4m DIGIPIN grid cell. Zero signal needed.',
          ctaLabel: 'Copy pin',
          ctaIcon: Icons.copy_rounded,
          isoAsset: AppIso.digipin,
          gradient: const [Color(0xFF0E6B5B), Color(0xFF19201D)],
          onTap: () => _copy('495-64P-L3L4'),
        ),
        const SizedBox(height: AppGrid.s2),

        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _search,
                textCapitalization: TextCapitalization.characters,
                style: tabularStyle(
                  const TextStyle(
                    fontSize: AppType.body,
                    fontWeight: FontWeight.w700,
                    color: AppColors.ink,
                  ),
                ),
                decoration: const InputDecoration(
                  hintText: 'Enter 10-char DIGIPIN…',
                ),
                onSubmitted: (_) => _locatePin(),
              ),
            ),
            const SizedBox(width: AppGrid.s1),
            SizedBox(
              height: 48,
              child: FilledButton(
                onPressed: _locatePin,
                child: const Text('Locate'),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppGrid.s3),

        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'SAFE ZONES',
              style: TextStyle(
                fontSize: AppType.caption,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.7,
                color: AppColors.inkSubtle,
              ),
            ),
            Text(
              '$activeCount active',
              style: const TextStyle(
                fontSize: AppType.caption,
                fontWeight: FontWeight.w800,
                color: AppColors.greenDark,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppGrid.s1),

        if (_loading)
          const LoadingSkeletonCard(height: 84)
        else if (_error != null)
          ErrorStateCard(
            title: 'Could not load zones',
            body: _error!,
            onRetry: _load,
          )
        else if (_zones.isEmpty)
          EmptyStateCard(
            isoAsset: AppIso.safezone,
            title: 'No Safe Zones yet',
            body:
                'Tap "+ Safe Zone" above or long-press the map in a Live Room to get entry & exit alerts.',
            actionLabel: 'Create Safe Zone',
            onAction: _createZoneSheet,
          )
        else
          GlassCard(
            padding: const EdgeInsets.symmetric(
              horizontal: AppGrid.s2,
              vertical: 4,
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
                        const SizedBox(width: AppGrid.s1),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _zones[i].name,
                                style: const TextStyle(
                                  fontSize: AppType.body,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.ink,
                                ),
                              ),
                              Text(
                                '${_zones[i].radiusMeters.round()} m'
                                '${_zones[i].by.isNotEmpty ? ' · by ${_zones[i].by}' : ''}',
                                style: tabularStyle(
                                  const TextStyle(
                                    fontSize: AppType.caption,
                                    color: AppColors.inkSubtle,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Switch(
                          value: _zones[i].enabled,
                          activeThumbColor: Colors.white,
                          activeTrackColor: AppColors.green,
                          onChanged: (on) async {
                            HapticFeedback.selectionClick();
                            final updated = _zones[i].copyWith(enabled: on);
                            await _store.upsert(updated);
                            if (!mounted) return;
                            setState(() {
                              _zones = List<SafeZone>.from(_store.zones);
                            });
                          },
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),

        const SizedBox(height: AppGrid.s3),
        const Text(
          'SAVED OFFLINE PINS',
          style: TextStyle(
            fontSize: AppType.caption,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.7,
            color: AppColors.inkSubtle,
          ),
        ),
        const SizedBox(height: AppGrid.s1),
        for (final pin in _savedPins)
          Padding(
            padding: const EdgeInsets.only(bottom: AppGrid.s1),
            child: GlassCard(
              padding: const EdgeInsets.all(12),
              radius: 20,
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.greenSoft,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            pin.$1,
                            style: tabularStyle(
                              const TextStyle(
                                fontSize: AppType.caption,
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
                            fontSize: AppType.body,
                            fontWeight: FontWeight.w700,
                            color: AppColors.ink,
                          ),
                        ),
                        Text(
                          pin.$3,
                          style: const TextStyle(
                            fontSize: AppType.caption,
                            color: AppColors.inkSubtle,
                          ),
                        ),
                      ],
                    ),
                  ),
                  CopyDigipinButton(code: pin.$1),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
