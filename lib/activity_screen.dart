import 'package:flutter/material.dart';

import 'ecosystem.dart';
import 'theme.dart';
import 'ui/tactile.dart';

/// Phase 4: Dedicated Activity / Log tab with Progress, Activities, and Badges
/// sub-tabs, plus explicit empty, loading, and error states.
class ActivityScreen extends StatefulWidget {
  const ActivityScreen({super.key});

  @override
  State<ActivityScreen> createState() => _ActivityScreenState();
}

class _ActivityScreenState extends State<ActivityScreen> {
  int _sub = 0; // 0 Progress, 1 Activities, 2 Badges
  bool _loading = false;
  String? _error;

  Future<void> _refresh() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    await Future<void>.delayed(const Duration(milliseconds: 220));
    if (!mounted) return;
    setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final eco = Ecosystem.current.value;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'Log',
                style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800),
              ),
            ),
            IconButton(
              onPressed: _refresh,
              tooltip: 'Refresh log',
              icon: const Icon(Icons.refresh_rounded),
            ),
          ],
        ),
        const SizedBox(height: 10),
        LiquidSegmentBar(
          labels: const ['Progress', 'Activities', 'Badges'],
          selected: _sub,
          onSelected: (i) => setState(() => _sub = i),
        ),
        const SizedBox(height: 16),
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
            title: 'Could not load log',
            body: _error!,
            onRetry: _refresh,
          )
        else if (_sub == 0)
          _progressView(eco)
        else if (_sub == 1)
          EmptyStateCard(
            isoAsset: eco == Ecosystem.ride
                ? AppIso.cycle
                : eco == Ecosystem.ops
                    ? AppIso.ops
                    : AppIso.core,
            title: 'No recent events yet',
            body:
                'Ops check-ins, SOS alerts, ride summaries, and meetup arrivals will appear here automatically.',
          )
        else
          _badgesView(),
      ],
    );
  }

  Widget _progressView(Ecosystem? eco) {
    final iso = switch (eco) {
      Ecosystem.ops => AppIso.ops,
      Ecosystem.ride => AppIso.moto,
      null => AppIso.core,
    };
    final label = eco?.title ?? 'Core';
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.surfaceLowest,
            borderRadius: BorderRadius.circular(AppRadii.lg),
            border: Border.all(color: AppColors.surfaceHigh),
          ),
          child: Row(
            children: [
              IsoArt(asset: iso, size: 64),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Active lens: $label',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Real-time voice, offline DIGIPIN, and live distance stay active in every lens.',
                      style: TextStyle(fontSize: 12.5, color: AppColors.muted),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(child: _statTile('Mode', label)),
            const SizedBox(width: 10),
            Expanded(child: _statTile('Privacy', 'User-controlled')),
          ],
        ),
      ],
    );
  }

  Widget _statTile(String label, String value) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.surfaceLowest,
          borderRadius: BorderRadius.circular(AppRadii.md),
          border: Border.all(color: AppColors.surfaceHigh),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label.toUpperCase(),
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: AppColors.muted,
                letterSpacing: 0.4,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              value,
              style: tabularStyle(
                const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
      );

  Widget _badgesView() {
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 10,
      crossAxisSpacing: 10,
      childAspectRatio: 1.05,
      children: const [
        _BadgeCard(AppIso.core, 'First Check-In', 'Share a live room'),
        _BadgeCard(AppIso.digipin, 'Pin Finder', 'Decode 1 offline DIGIPIN'),
        _BadgeCard(AppIso.safezone, 'Zone Guardian', 'Set up a safe zone'),
        _BadgeCard(AppIso.trek, 'Trail Ready', 'Complete a group meetup'),
      ],
    );
  }
}

class _BadgeCard extends StatelessWidget {
  const _BadgeCard(this.asset, this.title, this.sub);

  final String asset;
  final String title;
  final String sub;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surfaceLowest,
        borderRadius: BorderRadius.circular(AppRadii.md),
        border: Border.all(color: AppColors.surfaceHigh),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          IsoArt(asset: asset, size: 54),
          const SizedBox(height: 8),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 2),
          Text(
            sub,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 11.5, color: AppColors.muted),
          ),
        ],
      ),
    );
  }
}
