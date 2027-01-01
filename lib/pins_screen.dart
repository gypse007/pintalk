import 'package:flutter/material.dart';

import 'digipin_ui.dart';
import 'geofence.dart';
import 'theme.dart';
import 'ui/tactile.dart';

/// Phase 4: Dedicated Pins tab — offline DIGIPIN vault + Safe Zones overview.
/// Includes explicit empty, loading, and error states.
class PinsScreen extends StatefulWidget {
  const PinsScreen({super.key});

  @override
  State<PinsScreen> createState() => _PinsScreenState();
}

class _PinsScreenState extends State<PinsScreen> {
  final GeofenceStore _store = GeofenceStore('global');
  bool _loading = true;
  String? _error;
  List<SafeZone> _zones = const [];

  @override
  void initState() {
    super.initState();
    _load();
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

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'Pins',
                style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800),
              ),
            ),
            TactilePress(
              onTap: () => showDigipinLookupSheet(context),
              child: Container(
                height: 40,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: AppColors.greenSoft,
                  borderRadius: BorderRadius.circular(AppRadii.pill),
                  border: Border.all(color: AppColors.greenBorder),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.search_rounded, size: 17, color: AppColors.green),
                    SizedBox(width: 6),
                    Text(
                      'Decode',
                      style: TextStyle(
                        color: AppColors.onGreenSoft,
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.surfaceLowest,
            borderRadius: BorderRadius.circular(AppRadii.lg),
            border: Border.all(color: AppColors.surfaceHigh),
          ),
          child: Row(
            children: [
              const IsoArt(asset: AppIso.digipin, size: 68),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Offline DIGIPIN Vault',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Decode any 10-character India Post pin to ~4 m accuracy without signal.',
                      style: TextStyle(fontSize: 12.5, color: AppColors.muted),
                    ),
                    const SizedBox(height: 10),
                    const CopyDigipinButton(code: '422-6J5-CK59', compact: true),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        const Text(
          'SAFE ZONES',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            color: AppColors.muted,
            letterSpacing: 0.6,
          ),
        ),
        const SizedBox(height: 10),
        if (_loading)
          const Column(
            children: [
              LoadingSkeletonCard(),
              SizedBox(height: 10),
              LoadingSkeletonCard(),
            ],
          )
        else if (_error != null)
          ErrorStateCard(
            title: 'Zones unavailable',
            body: _error!,
            onRetry: _load,
          )
        else if (_zones.isEmpty)
          EmptyStateCard(
            isoAsset: AppIso.safezone,
            title: 'No safe zones yet',
            body:
                'Long-press the map inside any live room to drop a Safe Zone. Everyone in the circle gets alerted on enter or exit.',
            actionLabel: 'Decode a DIGIPIN',
            onAction: () => showDigipinLookupSheet(context),
          )
        else
          ..._zones.map(
            (z) => Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.surfaceLowest,
                borderRadius: BorderRadius.circular(AppRadii.md),
                border: Border.all(color: AppColors.surfaceHigh),
              ),
              child: Row(
                children: [
                  const IsoArt(asset: AppIso.safezone, size: 42),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          z.name,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          '${z.radiusMeters.round()} m radius · Active',
                          style: tabularStyle(
                            const TextStyle(
                              fontSize: 12.5,
                              color: AppColors.muted,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete_outline_rounded,
                        color: AppColors.muted),
                    onPressed: () async {
                      await _store.remove(z.id);
                      if (mounted) _load();
                    },
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
