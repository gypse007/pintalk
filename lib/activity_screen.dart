import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'story_share_screen.dart';
import 'theme.dart';
import 'ui/tactile.dart';

/// Screen 5: Strava-inspired editorial Activity & Log screen.
/// Sub-tabs: Progress (weekly curve + floating teal stat pill) | Activities | Badges.
class ActivityScreen extends StatefulWidget {
  const ActivityScreen({super.key});

  @override
  State<ActivityScreen> createState() => _ActivityScreenState();
}

class _ActivityScreenState extends State<ActivityScreen> {
  int _mode = 1; // 0 Progress, 1 Activities, 2 Badges
  int _filter = 0; // 0 All, 1 Rides, 2 Ops, 3 Meet
  final Set<int> _liked = <int>{0};

  static const _items = <_ActItem>[
    _ActItem(
      type: 'ride',
      iso: AppIso.moto,
      user: 'Nikhil · @gypse',
      time: 'Today · 07:42 AM',
      title: 'Dawn Highway Convoy',
      kpis: [('Dist', '38.2 km'), ('Avg', '64 km/h'), ('Gap', '140 m'), ('Calls', '6')],
      curve: [22, 48, 62, 58, 74, 81, 68, 72, 55, 64],
      kudos: 8,
    ),
    _ActItem(
      type: 'ops',
      iso: AppIso.ops,
      user: 'Field Team · Gate B',
      time: 'Yesterday · 06:15 PM',
      title: 'Evening Crowd Shift',
      kpis: [('Zones', '4'), ('Logs', '11'), ('SOS', '0'), ('Time', '2h 10m')],
      curve: [18, 30, 52, 68, 64, 49, 36, 28, 22, 16],
      kudos: 5,
    ),
    _ActItem(
      type: 'core',
      iso: AppIso.trek,
      user: 'Weekend Circle',
      time: 'Sun · 05:50 AM',
      title: 'Ridge Trail Meetup',
      kpis: [('Dist', '6.4 km'), ('Elev', '184 m'), ('Pins', '3'), ('Crumbs', '14')],
      curve: [10, 18, 26, 39, 54, 62, 70, 66, 48, 30],
      kudos: 12,
    ),
  ];

  void _exportCsv() {
    HapticFeedback.selectionClick();
    final buf = StringBuffer('Title,Type,User,Time\n');
    for (final item in _items) {
      buf.writeln('${item.title},${item.type},${item.user},${item.time}');
    }
    Clipboard.setData(ClipboardData(text: buf.toString()));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Activity CSV copied to clipboard.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final filterKey = const ['all', 'ride', 'ops', 'core'][_filter];
    final filtered = [
      for (var i = 0; i < _items.length; i++)
        if (filterKey == 'all' || _items[i].type == filterKey) (i, _items[i]),
    ];

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 118),
      children: [
        // Header
        Row(
          children: [
            const Expanded(
              child: Text(
                'Activity',
                style: TextStyle(
                  fontSize: 27,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.8,
                  color: AppColors.ink,
                ),
              ),
            ),
            TactilePress(
              onTap: _exportCsv,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(99),
                  border: Border.all(color: AppColors.border),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.download_rounded,
                        size: 14, color: AppColors.ink),
                    SizedBox(width: 4),
                    Text(
                      'CSV',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: AppColors.ink,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // Sub-tabs: Progress | Activities | Badges
        LiquidSegmentBar(
          labels: const ['Progress', 'Activities', 'Badges'],
          selected: _mode,
          onSelected: (i) => setState(() => _mode = i),
          activeTextColor: AppColors.ink,
        ),
        const SizedBox(height: 12),

        if (_mode == 0) _progressView(),
        if (_mode == 2) _badgesView(),
        if (_mode == 1) ...[
          LiquidSegmentBar(
            labels: const ['All', 'Rides', 'Ops', 'Meet'],
            selected: _filter,
            onSelected: (i) => setState(() => _filter = i),
            height: 36,
            activeTextColor: AppColors.ink,
          ),
          const SizedBox(height: 12),
          for (final entry in filtered) _stravaCard(entry.$1, entry.$2),
        ],
      ],
    );
  }

  Widget _progressView() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'THIS WEEK',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.7,
                        color: AppColors.inkSubtle,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'PinTalk Activity Curve',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.4,
                        color: AppColors.ink,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.greenSoft,
                  borderRadius: BorderRadius.circular(99),
                ),
                child: const Text(
                  '4-Day Streak',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.greenDark,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Floating Forest Teal 3-stat pill
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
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
            child: Row(
              children: [
                _pillStat('Distance', '44.6 km'),
                _pillStat('Elev / Load', '184 m'),
                _pillStat('Completed', '4 rooms'),
              ],
            ),
          ),
          const SizedBox(height: 14),
          const SmoothAreaChart(
            values: [8, 16, 12, 24, 30, 26, 44],
            height: 145,
          ),
        ],
      ),
    );
  }

  Widget _pillStat(String label, String val) => Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 9.5,
                fontWeight: FontWeight.w600,
                color: Colors.white.withValues(alpha: 0.78),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              val,
              style: tabularStyle(
                const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ),
      );

  Widget _badgesView() {
    const badges = <(String, String, bool)>[
      ('4-Day Streak', '2 rides + 1 shift + 1 meetup logged.', true),
      ('Zero-Signal', '3 DIGIPINs cached for offline access.', false),
      ('Clean Convoy', '38.2 km completed with 0 unresolved hazards.', false),
      ('Fast Ops', 'Gate B shift closed in under 4 min.', false),
    ];
    return Column(
      children: [
        for (final b in badges)
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: b.$3 ? AppColors.callBar : Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: b.$3 ? AppColors.callBar : AppColors.border,
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: b.$3 ? const Color(0xFFF59E0B) : AppColors.green,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        b.$1,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: b.$3 ? Colors.white : AppColors.ink,
                        ),
                      ),
                      Text(
                        b.$2,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: b.$3
                              ? AppColors.navInactive
                              : AppColors.inkSubtle,
                        ),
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

  Widget _stravaCard(int idx, _ActItem item) {
    final liked = _liked.contains(idx);
    final lineColor = item.type == 'ops'
        ? AppColors.callBar
        : (item.type == 'ride' ? AppColors.orange : AppColors.green);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.border),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A151B18),
            blurRadius: 16,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: AppColors.greenSoft,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Center(child: IsoArt(asset: item.iso, size: 24)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.user,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.ink,
                      ),
                    ),
                    Text(
                      item.time,
                      style: const TextStyle(
                        fontSize: 10.5,
                        color: AppColors.inkSubtle,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            item.title,
            style: const TextStyle(
              fontSize: 16.5,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.3,
              color: AppColors.ink,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              for (final k in item.kpis)
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        k.$1,
                        style: const TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.inkSubtle,
                        ),
                      ),
                      Text(
                        k.$2,
                        style: tabularStyle(
                          const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: AppColors.ink,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          // Warm cream rounded chart box
          Container(
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [AppColors.cream, Color(0xFFF4F1E8)],
              ),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.border),
            ),
            child: SmoothAreaChart(
              values: item.curve,
              lineColor: lineColor,
              height: 84,
            ),
          ),
          const SizedBox(height: 10),
          // Footer: kudos stack + actions
          Container(
            padding: const EdgeInsets.only(top: 8),
            decoration: const BoxDecoration(
              border: Border(top: BorderSide(color: Color(0xFFF0ECE2))),
            ),
            child: Row(
              children: [
                _kudosDots(),
                const SizedBox(width: 6),
                Text(
                  '${item.kudos + (liked ? 1 : 0)} kudos',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppColors.muted,
                  ),
                ),
                const Spacer(),
                TactilePress(
                  onTap: () {
                    HapticFeedback.selectionClick();
                    setState(() {
                      liked ? _liked.remove(idx) : _liked.add(idx);
                    });
                  },
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: liked ? AppColors.green : AppColors.cream,
                      borderRadius: BorderRadius.circular(99),
                      border: Border.all(
                        color: liked ? AppColors.green : AppColors.border,
                      ),
                    ),
                    child: Text(
                      liked ? 'Liked' : 'Kudos',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: liked ? Colors.white : AppColors.muted,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                TactilePress(
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => StoryShareScreen(initialIndex: idx),
                      ),
                    );
                  },
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: AppColors.cream,
                      borderRadius: BorderRadius.circular(99),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: const Text(
                      'Share',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.muted,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _kudosDots() {
    const colors = [
      AppColors.avatarIndigo,
      AppColors.green,
      AppColors.orange,
    ];
    const letters = ['R', 'P', 'K'];
    return SizedBox(
      width: 48,
      height: 20,
      child: Stack(
        children: [
          for (var i = 0; i < 3; i++)
            Positioned(
              left: i * 13.0,
              child: Container(
                width: 20,
                height: 20,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: colors[i],
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2),
                ),
                child: Text(
                  letters[i],
                  style: const TextStyle(
                    fontSize: 8,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ActItem {
  const _ActItem({
    required this.type,
    required this.iso,
    required this.user,
    required this.time,
    required this.title,
    required this.kpis,
    required this.curve,
    required this.kudos,
  });

  final String type;
  final String iso;
  final String user;
  final String time;
  final String title;
  final List<(String, String)> kpis;
  final List<double> curve;
  final int kudos;
}
