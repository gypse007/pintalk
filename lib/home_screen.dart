import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'activity_screen.dart';
import 'auth_screens.dart';
import 'backend.dart';
import 'call_session.dart';
import 'design_demo_screen.dart';
import 'ecosystem.dart';
import 'new_circle_screen.dart';
import 'onboarding_screen.dart';
import 'pins_screen.dart';
import 'privacy.dart';
import 'privacy_screen.dart';
import 'push.dart';
import 'ride.dart';
import 'setup_screen.dart';
import 'story_share_screen.dart';
import 'talk_screen.dart';
import 'theme.dart';
import 'ui/tactile.dart';

/// PinTalk main hub: Circles, Live launcher, Pins & Zones, Activity Log, and Me.
/// Matches the 7-screen HTML studio design system faithfully.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.profile});

  final Map<String, dynamic> profile;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  Map<String, dynamic> get profile => widget.profile;
  StreamSubscription<MissedCallNotice>? _missedSub;

  int _tab = 0; // 0 All, 1 People, 2 Groups
  int _nav = 0; // 0 Circles, 1 Live, 2 Pins, 3 Log, 4 Me
  bool _searching = false;
  String? _holdingId;
  int _accIdx = 1; // 0 Precise, 1 Balanced, 2 Saver
  final TextEditingController _query = TextEditingController();
  List<Friend> _pickable = <Friend>[];
  _Row? _firstRoom;
  final Stream<QuerySnapshot<Map<String, dynamic>>> _connStream =
      Backend.myConnections();
  final Stream<QuerySnapshot<Map<String, dynamic>>> _circleStream =
      Backend.myCircles();

  @override
  void initState() {
    super.initState();
    _missedSub = Push.missed.listen((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _missedSub?.cancel();
    _query.dispose();
    super.dispose();
  }

  LensSpec get _activeLens => LensSpec.fromKey(LensPickGrid.currentLensKey());

  Future<void> _openLensSheet() async {
    HapticFeedback.selectionClick();
    final cur = LensPickGrid.currentLensKey();
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.cream,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 14),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceHighest,
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
              const Text(
                'Choose PinTalk Lens',
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.4,
                  color: AppColors.ink,
                ),
              ),
              const SizedBox(height: 3),
              const Text(
                'Same voice & live pins — tailored controls for how you move.',
                style: TextStyle(fontSize: 12.5, color: AppColors.muted),
              ),
              const SizedBox(height: 14),
              for (final lens in LensSpec.all)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: TactilePress(
                    onTap: () async {
                      await LensPickGrid.applyLens(lens);
                      if (ctx.mounted) Navigator.of(ctx).pop();
                      if (mounted) setState(() {});
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        color: lens.key == cur
                            ? AppColors.greenSoft
                            : Colors.white,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          width: lens.key == cur ? 1.8 : 1,
                          color: lens.key == cur
                              ? AppColors.green
                              : AppColors.border,
                        ),
                      ),
                      child: Row(
                        children: [
                          IsoArt(asset: lens.isoAsset, size: 42),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Text(
                                      lens.label,
                                      style: const TextStyle(
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w800,
                                        color: AppColors.ink,
                                      ),
                                    ),
                                    if (lens.key == cur) ...[
                                      const SizedBox(width: 6),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 7, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: AppColors.green,
                                          borderRadius:
                                              BorderRadius.circular(99),
                                        ),
                                        child: const Text(
                                          'Active',
                                          style: TextStyle(
                                            fontSize: 9.5,
                                            fontWeight: FontWeight.w700,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                                Text(
                                  lens.heroSub,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    color: AppColors.muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Icon(
                            lens.key == cur
                                ? Icons.radio_button_checked_rounded
                                : Icons.radio_button_off_rounded,
                            color: lens.key == cur
                                ? AppColors.green
                                : AppColors.border,
                            size: 20,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _addPerson() async {
    final controller = TextEditingController();
    String? problem;
    var busy = false;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: const Text('Add a person'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Type their PinTalk username. They get a request and must '
                'accept before you can talk.',
                style: TextStyle(height: 1.4),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: controller,
                autofocus: true,
                autocorrect: false,
                decoration: const InputDecoration(
                  labelText: 'Username',
                  prefixText: '@',
                ),
              ),
              if (problem != null) ...[
                const SizedBox(height: 10),
                Text(problem!,
                    style: const TextStyle(color: AppColors.orangeDark)),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: AppColors.green),
              onPressed: busy
                  ? null
                  : () async {
                      setState(() {
                        busy = true;
                        problem = null;
                      });
                      final result = await Backend.sendRequest(controller.text);
                      if (result == null) {
                        if (ctx.mounted) Navigator.of(ctx).pop();
                      } else {
                        setState(() {
                          busy = false;
                          problem = result;
                        });
                      }
                    },
              child: const Text('Send request'),
            ),
          ],
        ),
      ),
    );
    controller.dispose();
  }

  void _talkGroup(String roomId, String name) {
    Push.clearMissedFor(roomId);
    TalkScreen.open(Navigator.of(context), connectionId: roomId, label: name);
  }

  void _openLiveTab() {
    if (CallSessionHub.hosted.value != null) {
      CallSessionHub.restore();
      return;
    }
    if (_firstRoom != null) {
      final r = _firstRoom!;
      if (r.circleDocId != null) {
        _talkGroup(r.id, r.name);
      } else {
        _talk(context, r.id, r.name);
      }
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Add a person or circle first to open a Live Room.'),
      ),
    );
  }

  Future<void> _newCircle(List<Friend> friends) async {
    final made = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => NewCircleScreen(friends: friends),
      ),
    );
    if (made == true && mounted) {
      setState(() => _tab = 2);
    }
  }

  void _addMenu(List<Friend> friends) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.cream,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 38,
                height: 4,
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: AppColors.surfaceHighest,
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
              ListTile(
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16)),
                leading: const CircleAvatar(
                  backgroundColor: AppColors.greenSoft,
                  child: Icon(Icons.person_add_alt_1, color: AppColors.green),
                ),
                title: const Text('Add person',
                    style: TextStyle(fontWeight: FontWeight.w700)),
                subtitle: const Text('Send a request by @username'),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _addPerson();
                },
              ),
              const SizedBox(height: 6),
              ListTile(
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16)),
                leading: const CircleAvatar(
                  backgroundColor: AppColors.sosTint,
                  child: Icon(Icons.groups_2_outlined, color: AppColors.orange),
                ),
                title: const Text('New circle',
                    style: TextStyle(fontWeight: FontWeight.w700)),
                subtitle: const Text('Talk to several friends in one room'),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _newCircle(friends);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Long-press Circle Quick Actions Sheet (exact HTML studio long-press actions).
  Future<void> _showQuickSheet(_Row r, {bool isGroup = false}) async {
    HapticFeedback.heavyImpact();
    final lens = _activeLens;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.cream,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 38,
                height: 4,
                margin: const EdgeInsets.only(bottom: 14),
                decoration: BoxDecoration(
                  color: AppColors.surfaceHighest,
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
              Row(
                children: [
                  _squircleAvatar(r.name, isGroup: isGroup, live: r.missed != null),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          r.name,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: AppColors.ink,
                          ),
                        ),
                        Text(
                          isGroup
                              ? '${r.members?.length ?? 0} members · Quick Actions'
                              : (r.username.isEmpty
                                  ? 'Quick Actions'
                                  : '@${r.username} · Quick Actions'),
                          style: const TextStyle(
                              fontSize: 12, color: AppColors.inkSubtle),
                        ),
                      ],
                    ),
                  ),
                  IsoArt(asset: lens.isoAsset, size: 38),
                ],
              ),
              const SizedBox(height: 16),
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: 2.35,
                children: [
                  _quickActionTile(
                    icon: Icons.mic_rounded,
                    label: 'Instant Talk',
                    color: AppColors.green,
                    bg: AppColors.greenSoft,
                    onTap: () {
                      Navigator.of(ctx).pop();
                      isGroup
                          ? _talkGroup(r.id, r.name)
                          : _talk(context, r.id, r.name);
                    },
                  ),
                  _quickActionTile(
                    icon: Icons.notifications_active_outlined,
                    label: 'Buzz Nudge',
                    color: AppColors.orange,
                    bg: AppColors.sosTint,
                    onTap: () {
                      Navigator.of(ctx).pop();
                      _nudge(context, r.id, r.name);
                    },
                  ),
                  _quickActionTile(
                    icon: Icons.tag_rounded,
                    label: 'Copy DIGIPIN',
                    color: AppColors.greenDark,
                    bg: AppColors.surfaceLow,
                    onTap: () {
                      Navigator.of(ctx).pop();
                      Clipboard.setData(
                          const ClipboardData(text: '495-64P-L3L4'));
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('DIGIPIN copied for offline sharing.'),
                        ),
                      );
                    },
                  ),
                  _quickActionTile(
                    icon: Icons.layers_outlined,
                    label: 'Switch Lens',
                    color: AppColors.ink,
                    bg: AppColors.sand,
                    onTap: () {
                      Navigator.of(ctx).pop();
                      _openLensSheet();
                    },
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (isGroup)
                TextButton.icon(
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    _leaveCircle(r);
                  },
                  icon: const Icon(Icons.logout_rounded,
                      size: 16, color: AppColors.orangeDark),
                  label: const Text('Leave circle',
                      style: TextStyle(color: AppColors.orangeDark)),
                )
              else
                TextButton.icon(
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    _confirmRemove(
                        context, r.id, 'Remove ${r.name}?', 'Remove');
                  },
                  icon: const Icon(Icons.person_remove_outlined,
                      size: 16, color: AppColors.orangeDark),
                  label: const Text('Remove person',
                      style: TextStyle(color: AppColors.orangeDark)),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _quickActionTile({
    required IconData icon,
    required String label,
    required Color color,
    required Color bg,
    required VoidCallback onTap,
  }) {
    return TactilePress(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border.withValues(alpha: 0.7)),
        ),
        child: Row(
          children: [
            Icon(icon, size: 19, color: color),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: color == AppColors.ink ? AppColors.ink : color,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _leaveCircle(_Row r) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Leave ${r.name}?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.orange),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Leave'),
          ),
        ],
      ),
    );
    if (yes == true) await Backend.leaveCircle(r.circleDocId!, r.members!);
  }

  void _talk(BuildContext context, String id, String name) {
    Push.clearMissedFor(id);
    TalkScreen.open(Navigator.of(context), connectionId: id, label: name);
  }

  Future<void> _nudge(BuildContext context, String id, String name) async {
    final messenger = ScaffoldMessenger.of(context);
    final result = await Backend.ring(id, 'nudge');
    final sent = result['sent'];
    final reason = '${result['reason']}';
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          sent is int && sent > 0
              ? 'Nudge sent to $name.'
              : reason == 'throttled'
                  ? 'You nudged $name a moment ago. Try again soon.'
                  : '$name has not opened PinTalk on a phone yet.',
        ),
      ),
    );
  }

  Future<void> _confirmRemove(
    BuildContext context,
    String id,
    String title,
    String action,
  ) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.orange),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(action),
          ),
        ],
      ),
    );
    if (yes == true) await Backend.remove(id);
  }

  Map<String, dynamic>? _myMissed(Map<String, dynamic> d, String me) {
    final all = d['missed'];
    if (all is! Map) return null;
    final note = all[me];
    if (note is! Map) return null;
    final at = note['at'];
    if (at is! num) return null;
    if (DateTime.now().millisecondsSinceEpoch - at.toInt() > 24 * 3600 * 1000) {
      return null;
    }
    return Map<String, dynamic>.from(note);
  }

  String _clock(num ms) {
    final t = DateTime.fromMillisecondsSinceEpoch(ms.toInt());
    final now = DateTime.now();
    final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
    final m = t.minute.toString().padLeft(2, '0');
    final time = '$h:$m ${t.hour >= 12 ? 'PM' : 'AM'}';
    final sameDay =
        t.year == now.year && t.month == now.month && t.day == now.day;
    return sameDay ? time : 'Yesterday $time';
  }

  String? _missedLine(_Row r, {bool group = false}) {
    final n = r.missed;
    if (n == null) return null;
    final when = _clock(n['at'] as num);
    final isNudge = n['kind'] == 'nudge';
    if (group) {
      final who = '${n['name'] ?? 'Someone'}';
      return isNudge
          ? '$who wants to talk · $when'
          : 'Missed call from $who · $when';
    }
    return isNudge ? 'Wants to talk · $when' : 'Missed call · $when';
  }

  Color _tint(String name) {
    final n = name.codeUnits.fold<int>(0, (a, b) => a + b);
    return <Color>[
      AppColors.avatarIndigo,
      AppColors.green,
      AppColors.callBar,
    ][n % 3];
  }

  String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return '?';
    if (parts.length == 1) {
      return parts.first
          .substring(0, parts.first.length.clamp(1, 2))
          .toUpperCase();
    }
    return (parts.first[0] + parts.last[0]).toUpperCase();
  }

  /// Squircle r=16 avatar with optional live green dot (`.circle-avatar`).
  Widget _squircleAvatar(String name, {bool isGroup = false, bool live = false}) {
    final bg = isGroup ? AppColors.green : _tint(name);
    return SizedBox(
      width: 48,
      height: 48,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: 46,
            height: 46,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(16),
            ),
            child: isGroup
                ? const Icon(Icons.groups_2_outlined,
                    color: Colors.white, size: 22)
                : Text(
                    _initials(name),
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 14,
                    ),
                  ),
          ),
          if (live)
            Positioned(
              right: 0,
              bottom: 0,
              child: Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                  color: AppColors.liveGreen,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _ecoTag(LensSpec lens) => Container(
        margin: const EdgeInsets.only(left: 5),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(
          color: lens.tagBg,
          borderRadius: BorderRadius.circular(99),
        ),
        child: Text(
          lens.shortLabel,
          style: TextStyle(
            fontSize: 9.5,
            fontWeight: FontWeight.w700,
            color: lens.tagFg,
          ),
        ),
      );

  Widget _rowMic(VoidCallback onTap) => TactilePress(
        onTap: onTap,
        child: Container(
          width: 40,
          height: 40,
          decoration: const BoxDecoration(
            color: AppColors.greenSoft,
            shape: BoxShape.circle,
          ),
          child: const Icon(Icons.mic_rounded,
              color: AppColors.greenDark, size: 19),
        ),
      );

  Widget _sharingBanner(int roomsOn) {
    final paused = Privacy.paused;
    final on = Privacy.master && !paused;
    return TactilePress(
      onTap: _openPrivacy,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: on ? AppColors.green : Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: on ? null : Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: on
                    ? Colors.white.withValues(alpha: 0.16)
                    : AppColors.surfaceLow,
                shape: BoxShape.circle,
              ),
              child: Icon(
                on ? Icons.location_on_rounded : Icons.location_off_outlined,
                color: on ? Colors.white : AppColors.inkSubtle,
                size: 16,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    paused
                        ? 'Sharing paused'
                        : (on ? 'Sharing Location' : 'Location sharing off'),
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: on ? Colors.white : AppColors.ink,
                    ),
                  ),
                  Text(
                    on
                        ? 'Visible only to $roomsOn ${roomsOn == 1 ? 'chat or circle' : 'chats & circles'}'
                        : 'No one can see your location right now',
                    style: TextStyle(
                      fontSize: 10.5,
                      color: on
                          ? Colors.white.withValues(alpha: 0.8)
                          : AppColors.inkSubtle,
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
              decoration: BoxDecoration(
                color: on
                    ? Colors.white.withValues(alpha: 0.14)
                    : AppColors.sand,
                borderRadius: BorderRadius.circular(99),
                border: Border.all(
                  color: on
                      ? Colors.white.withValues(alpha: 0.36)
                      : AppColors.border,
                ),
              ),
              child: Text(
                'Manage',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: on ? Colors.white : AppColors.ink,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openPrivacy() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const PrivacyScreen()),
    );
    if (mounted) setState(() {});
  }

  Widget _lensPillButton(LensSpec lens) => TactilePress(
        onTap: _openLensSheet,
        child: Container(
          padding: const EdgeInsets.fromLTRB(5, 4, 9, 4),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(99),
            border: Border.all(color: AppColors.border),
            boxShadow: const [
              BoxShadow(
                color: Color(0x0F151B18),
                blurRadius: 8,
                offset: Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IsoArt(asset: lens.isoAsset, size: 22),
              const SizedBox(width: 5),
              Text(
                lens.shortLabel,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppColors.ink,
                ),
              ),
              const SizedBox(width: 2),
              const Icon(Icons.keyboard_arrow_down_rounded,
                  size: 15, color: AppColors.inkSubtle),
            ],
          ),
        ),
      );

  Widget _liveNowRail(List<_Row> rooms, LensSpec lens) {
    final items = rooms.isNotEmpty
        ? rooms.take(6).toList()
        : <_Row>[
            _Row('_demo_core', 'Core', ''),
            _Row('_demo_ops', 'Ops', ''),
            _Row('_demo_cycle', 'Cycle', ''),
            _Row('_demo_moto', 'Moto', ''),
          ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(2, 10, 2, 6),
          child: Text(
            'LIVE NOW · TAP TO REJOIN',
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.7,
              color: AppColors.inkSubtle,
            ),
          ),
        ),
        SizedBox(
          height: 72,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: items.length,
            separatorBuilder: (_, __) => const SizedBox(width: 10),
            itemBuilder: (context, i) {
              final r = items[i];
              final isPlaceholder = r.id.startsWith('_demo_');
              final iconAsset = switch (i % 4) {
                0 => lens.isoAsset,
                1 => AppIso.ops,
                2 => AppIso.cycle,
                _ => AppIso.moto,
              };
              return GestureDetector(
                onTap: () {
                  HapticFeedback.selectionClick();
                  if (isPlaceholder) {
                    _openLensSheet();
                  } else if (r.circleDocId != null) {
                    _talkGroup(r.id, r.name);
                  } else {
                    _talk(context, r.id, r.name);
                  }
                },
                child: SizedBox(
                  width: 58,
                  child: Column(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        padding: const EdgeInsets.all(2),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(16),
                          gradient: const LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [AppColors.liveGreen, AppColors.green],
                          ),
                        ),
                        child: Container(
                          decoration: BoxDecoration(
                            color: AppColors.callBar,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Center(
                            child: IsoArt(asset: iconAsset, size: 30),
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        r.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: AppColors.muted,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _moneyFeatureCard(LensSpec lens) {
    return TactilePress(
      onTap: () {
        Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const StoryShareScreen()),
        );
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF19201D), Color(0xFF24352F)],
          ),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    lens.proTag.toUpperCase(),
                    style: const TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.8,
                      color: AppColors.mint,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    lens.proTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    lens.proSub,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 10.5,
                      color: AppColors.navInactive,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(
                color: AppColors.cream,
                borderRadius: BorderRadius.circular(99),
              ),
              child: const Text(
                'Preview',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.ink,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<HostedCall?>(
      valueListenable: CallSessionHub.hosted,
      builder: (context, call, _) => ValueListenableBuilder<bool>(
        valueListenable: CallSessionHub.minimized,
        builder: (context, isMin, _) => PopScope(
          canPop: call == null || isMin,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop && call != null && !isMin) {
              CallSessionHub.minimize();
            }
          },
          child: Scaffold(
            backgroundColor: AppColors.cream,
            body: Stack(
              children: [
                SafeArea(
                  bottom: false,
                  child: switch (_nav) {
                    0 => _circlesTab(),
                    2 => const PinsScreen(),
                    3 => const ActivityScreen(),
                    _ => _meTab(),
                  },
                ),
                // Docked Mini Call Bar + Floating Dark Charcoal Pill Nav
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: SafeArea(
                    top: false,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ValueListenableBuilder<CallSessionInfo?>(
                          valueListenable: CallSessionHub.active,
                          builder: (context, info, _) {
                            if (info == null) return const SizedBox.shrink();
                            return MiniCallBar(info: info);
                          },
                        ),
                        FloatingPillNav(
                          selected: _nav,
                          onSelect: (i) {
                            if (i == 1) {
                              _openLiveTab();
                            } else {
                              setState(() => _nav = i);
                            }
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _circlesTab() {
    final me = Backend.uid;
    return ValueListenableBuilder<Ecosystem?>(
      valueListenable: Ecosystem.current,
      builder: (context, _, __) => ValueListenableBuilder<RideKind>(
        valueListenable: RideKind.current,
        builder: (context, __, ___) {
          final lens = _activeLens;
          return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: _connStream,
            builder: (context, snap) {
              if (snap.hasError) {
                return Padding(
                  padding: const EdgeInsets.all(20),
                  child: ErrorStateCard(
                    title: 'Could not load circles',
                    body: '${snap.error}',
                  ),
                );
              }
              if (!snap.hasData) {
                return ListView(
                  padding: const EdgeInsets.fromLTRB(18, 16, 18, 120),
                  children: const [
                    LoadingSkeletonCard(height: 112),
                    SizedBox(height: 12),
                    LoadingSkeletonCard(height: 68),
                    SizedBox(height: 12),
                    LoadingSkeletonCard(height: 76),
                  ],
                );
              }

              final incoming = <_Row>[];
              final outgoing = <_Row>[];
              final friends = <_Row>[];
              final pickable = <Friend>[];
              for (final doc in snap.data!.docs) {
                final d = doc.data();
                final members = List<String>.from(d['members'] as List);
                final other =
                    members.firstWhere((m) => m != me, orElse: () => '');
                final names =
                    Map<String, dynamic>.from(d['names'] as Map? ?? {});
                final users =
                    Map<String, dynamic>.from(d['usernames'] as Map? ?? {});
                final row = _Row(
                  doc.id,
                  (names[other] as String?) ?? 'Friend',
                  (users[other] as String?) ?? '',
                  missed: _myMissed(d, me),
                );
                if (d['status'] == 'accepted') {
                  friends.add(row);
                  pickable.add(Friend(other, row.name, row.username));
                } else if (d['requestedBy'] == me) {
                  outgoing.add(row);
                } else {
                  incoming.add(row);
                }
              }
              _pickable = pickable;

              return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                stream: _circleStream,
                builder: (context, circSnap) {
                  final groups = <_Row>[];
                  for (final doc in circSnap.data?.docs ?? const []) {
                    final d = doc.data();
                    groups.add(_Row(
                      Backend.circleRoomId(doc.id),
                      (d['name'] as String?) ?? 'Circle',
                      '',
                      circleDocId: doc.id,
                      members: List<String>.from(d['members'] as List),
                      missed: _myMissed(d, me),
                    ));
                  }
                  groups.sort((a, b) =>
                      a.name.toLowerCase().compareTo(b.name.toLowerCase()));

                  final allRooms = <_Row>[...groups, ...friends];
                  _firstRoom = allRooms.isNotEmpty ? allRooms.first : null;

                  final q = _query.text.trim().toLowerCase();
                  bool hit(_Row r) =>
                      q.isEmpty ||
                      r.name.toLowerCase().contains(q) ||
                      r.username.toLowerCase().contains(q);
                  final fIn = incoming.where(hit).toList();
                  final fOut = outgoing.where(hit).toList();
                  final fFriends = friends.where(hit).toList();
                  final fGroups = groups.where(hit).toList();

                  final showPeople = _tab != 2;
                  final showGroups = _tab != 1;
                  final visibleRows = <_Row>[
                    if (showGroups) ...fGroups,
                    if (showPeople) ...fFriends,
                  ];
                  final roomsOn =
                      friends.where((r) => Privacy.roomOn(r.id)).length +
                          groups.where((r) => Privacy.roomOn(r.id)).length;

                  return ListView(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 118),
                    children: [
                      // Header: Circles + Lens Pill + Teal + button
                      Row(
                        children: [
                          Expanded(
                            child: _searching
                                ? TextField(
                                    controller: _query,
                                    autofocus: true,
                                    onChanged: (_) => setState(() {}),
                                    decoration: const InputDecoration(
                                      hintText: 'Search people & circles',
                                      border: InputBorder.none,
                                      filled: false,
                                      contentPadding: EdgeInsets.zero,
                                    ),
                                    style: const TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  )
                                : const Text(
                                    'Circles',
                                    style: TextStyle(
                                      fontSize: 27,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: -0.8,
                                      color: AppColors.ink,
                                    ),
                                  ),
                          ),
                          if (!_searching) ...[
                            _lensPillButton(lens),
                            const SizedBox(width: 6),
                          ],
                          TactilePress(
                            onTap: () => setState(() {
                              _searching = !_searching;
                              if (!_searching) _query.clear();
                            }),
                            child: Container(
                              width: 34,
                              height: 34,
                              decoration: const BoxDecoration(
                                color: AppColors.sand,
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                _searching ? Icons.close : Icons.search_rounded,
                                size: 18,
                                color: AppColors.ink,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          TactilePress(
                            onTap: () => _addMenu(_pickable),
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

                      // Missed call alert banner
                      ValueListenableBuilder<MissedCallNotice?>(
                        valueListenable: Push.latestMissed,
                        builder: (context, notice, _) {
                          if (notice == null) return const SizedBox.shrink();
                          return Padding(
                            padding: const EdgeInsets.only(top: 10),
                            child: StampToast(
                              label:
                                  'Missed call from ${notice.callerName} · Tap to call back',
                              icon: Icons.phone_missed_rounded,
                              background: AppColors.sosTint,
                              foreground: AppColors.orangeDark,
                              onTap: () => _talk(
                                context,
                                notice.connectionId,
                                notice.callerName,
                              ),
                            ),
                          );
                        },
                      ),

                      const SizedBox(height: 12),

                      // Gradient Hero Ecosystem Card
                      EcoHeroCard(
                        kicker: lens.kicker,
                        title: lens.heroTitle,
                        subtitle: lens.heroSub,
                        ctaLabel: 'Open Live Room',
                        isoAsset: lens.isoAsset,
                        gradient: lens.heroGradient,
                        onTap: _openLiveTab,
                      ),

                      const SizedBox(height: 10),

                      // Compact Teal Sharing Location Banner
                      _sharingBanner(roomsOn),

                      // Live Now Horizontal Pulse Rail
                      _liveNowRail(allRooms, lens),

                      // Dark Charcoal Ecosystem Money Feature Card
                      _moneyFeatureCard(lens),

                      const SizedBox(height: 12),

                      // Segmented control: All | People | Groups
                      LiquidSegmentBar(
                        labels: const ['All', 'People', 'Groups'],
                        selected: _tab,
                        onSelected: (i) => setState(() => _tab = i),
                        activeTextColor: AppColors.ink,
                      ),

                      const SizedBox(height: 10),

                      // Incoming requests
                      if (showPeople && fIn.isNotEmpty) ...[
                        const Padding(
                          padding: EdgeInsets.fromLTRB(4, 2, 4, 6),
                          child: Text(
                            'REQUESTS FOR YOU',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.7,
                              color: AppColors.inkSubtle,
                            ),
                          ),
                        ),
                        Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: Column(
                            children: [
                              for (final r in fIn)
                                Padding(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 10),
                                  child: Column(
                                    children: [
                                      Row(
                                        children: [
                                          _squircleAvatar(r.name),
                                          const SizedBox(width: 10),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  r.name,
                                                  style: const TextStyle(
                                                    fontSize: 14.5,
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                                ),
                                                Text(
                                                  r.username.isEmpty
                                                      ? 'wants to connect'
                                                      : '@${r.username} wants to connect',
                                                  style: const TextStyle(
                                                    fontSize: 12,
                                                    color: AppColors.inkSubtle,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 8),
                                      Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.end,
                                        children: [
                                          OutlinedButton(
                                            onPressed: () =>
                                                Backend.remove(r.id),
                                            child: const Text('Decline'),
                                          ),
                                          const SizedBox(width: 8),
                                          FilledButton(
                                            onPressed: () =>
                                                Backend.accept(r.id),
                                            child: const Text('Accept'),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],

                      // Circle Rows inside single crisp white card with LONG-PRESS quick actions
                      if (visibleRows.isNotEmpty)
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: Column(
                            children: [
                              for (var i = 0; i < visibleRows.length; i++)
                                _circleCardRow(
                                  visibleRows[i],
                                  lens: lens,
                                  isGroup: visibleRows[i].circleDocId != null,
                                  showDivider: i < visibleRows.length - 1,
                                ),
                            ],
                          ),
                        )
                      else if (fIn.isEmpty && fOut.isEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: EmptyStateCard(
                            isoAsset: lens.isoAsset,
                            title: 'Start your first circle',
                            body:
                                'Tap + to add a friend by @username or create a group room. Your handle is @${profile['username']}.',
                            actionLabel: 'Add person',
                            onAction: _addPerson,
                          ),
                        ),

                      // Outgoing pending requests
                      if (showPeople && fOut.isNotEmpty) ...[
                        const Padding(
                          padding: EdgeInsets.fromLTRB(4, 14, 4, 6),
                          child: Text(
                            'PENDING SENT',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.7,
                              color: AppColors.inkSubtle,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: Column(
                            children: [
                              for (final r in fOut)
                                Padding(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 10),
                                  child: Row(
                                    children: [
                                      _squircleAvatar(r.name),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              r.name,
                                              style: const TextStyle(
                                                fontSize: 14.5,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                            const Text(
                                              'Request sent',
                                              style: TextStyle(
                                                fontSize: 12,
                                                color: AppColors.inkSubtle,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      TextButton(
                                        onPressed: () => _confirmRemove(
                                          context,
                                          r.id,
                                          'Cancel request to ${r.name}?',
                                          'Cancel',
                                        ),
                                        child: const Text('Cancel'),
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  );
                },
              );
            },
          );
        },
      ),
    );
  }

  Widget _circleCardRow(
    _Row r, {
    required LensSpec lens,
    required bool isGroup,
    required bool showDivider,
  }) {
    final missed = _missedLine(r, group: isGroup);
    final sub = missed ??
        (isGroup
            ? '${r.members?.length ?? 0} members'
            : (r.username.isEmpty ? 'Tap to talk · Hold for actions' : '@${r.username}'));
    final isHolding = _holdingId == r.id;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _holdingId = r.id),
      onTapUp: (_) => setState(() => _holdingId = null),
      onTapCancel: () => setState(() => _holdingId = null),
      onTap: () => isGroup
          ? _talkGroup(r.id, r.name)
          : _talk(context, r.id, r.name),
      onLongPress: () {
        setState(() => _holdingId = null);
        _showQuickSheet(r, isGroup: isGroup);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 4),
        decoration: BoxDecoration(
          color: isHolding ? AppColors.greenSoft : Colors.transparent,
          borderRadius: isHolding ? BorderRadius.circular(14) : null,
          border: showDivider
              ? const Border(bottom: BorderSide(color: AppColors.border))
              : null,
        ),
        child: Row(
          children: [
            _squircleAvatar(r.name, isGroup: isGroup, live: r.missed != null),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          r.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.ink,
                          ),
                        ),
                      ),
                      _ecoTag(lens),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    sub,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      color: missed != null
                          ? AppColors.orangeDark
                          : AppColors.inkSubtle,
                      fontWeight:
                          missed != null ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            _rowMic(() => isGroup
                ? _talkGroup(r.id, r.name)
                : _talk(context, r.id, r.name)),
          ],
        ),
      ),
    );
  }

  Widget _meTab() {
    final name = '${profile['displayName'] ?? 'PinTalk User'}';
    final handle = '@${profile['username'] ?? ''}';
    final lens = _activeLens;
    final accDesc = const [
      'Best GPS fix every 1–2s. Uses more battery while moving.',
      'Updates about every 5 seconds while moving, less often when stopped.',
      'Low power mode every 20–30s. Best for multi-day treks.',
    ][_accIdx];

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 118),
      children: [
        // Header
        Row(
          children: [
            const Expanded(
              child: Text(
                'Me',
                style: TextStyle(
                  fontSize: 27,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.8,
                  color: AppColors.ink,
                ),
              ),
            ),
            _lensPillButton(lens),
          ],
        ),
        const SizedBox(height: 12),

        // Profile Card
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            children: [
              _squircleAvatar(name),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: AppColors.ink,
                      ),
                    ),
                    Text(
                      handle,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.inkSubtle,
                      ),
                    ),
                  ],
                ),
              ),
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 36),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                ),
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (ctx) => OnboardingScreen(
                        onFinished: () => Navigator.of(ctx).pop(),
                      ),
                    ),
                  );
                },
                child: const Text('Replay intro',
                    style: TextStyle(fontSize: 11.5)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Embedded Location Sharing Card (exact HTML Screen 6 structure)
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                decoration: BoxDecoration(
                  color: AppColors.green,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  children: [
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Sharing live location',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                          Text(
                            'Per-circle toggles & auto-stop timer',
                            style: TextStyle(
                              fontSize: 10.5,
                              color: Colors.white70,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Switch(
                      value: Privacy.master && !Privacy.paused,
                      activeThumbColor: Colors.white,
                      activeTrackColor: Colors.white.withValues(alpha: 0.35),
                      onChanged: (_) => _openPrivacy(),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'ACCURACY AND BATTERY',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.5,
                  color: AppColors.inkSubtle,
                ),
              ),
              const SizedBox(height: 6),
              LiquidSegmentBar(
                labels: const ['Precise', 'Balanced', 'Saver'],
                selected: _accIdx,
                onSelected: (i) => setState(() => _accIdx = i),
                height: 38,
                activeTextColor: AppColors.ink,
              ),
              const SizedBox(height: 6),
              Text(
                accDesc,
                style: const TextStyle(
                  fontSize: 11.5,
                  height: 1.4,
                  color: AppColors.muted,
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: _openPrivacy,
                  icon: const Icon(Icons.tune_rounded, size: 16),
                  label: const Text('Manage per-circle privacy'),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Dark Charcoal PinTalk Pass Card
        TactilePress(
          onTap: () {
            Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const StoryShareScreen()),
            );
          },
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF19201D), Color(0xFF24352F)],
              ),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              children: [
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'PINTALK PASS',
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.8,
                          color: AppColors.mint,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        '9:16 Story Share Studio',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'Export route cards · location hidden by default',
                        style: TextStyle(
                          fontSize: 11,
                          color: AppColors.navInactive,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  decoration: BoxDecoration(
                    color: AppColors.cream,
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: const Text(
                    'Open',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AppColors.ink,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // Health & Battery 3D Card (exact HTML `.health-card`)
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            children: [
              Row(
                children: [
                  const IsoArt(asset: AppIso.battery, size: 54),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Health & Battery',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: AppColors.ink,
                          ),
                        ),
                        Text(
                          'Keep background voice alive on Android',
                          style: TextStyle(
                              fontSize: 11.5, color: AppColors.inkSubtle),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              _diagRow('Background voice service', 'Ready', ok: true),
              _diagRow('LiveKit Opus audio', 'Connected', ok: true),
              _diagRow('Offline DIGIPIN engine', 'Cached', ok: true),
              _diagRow('Battery optimization', 'Check OEM', ok: false),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 40),
                      ),
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const DesignDemoScreen(),
                          ),
                        );
                      },
                      child: const Text('UI Demo',
                          style: TextStyle(fontSize: 12)),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 40),
                      ),
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const SetupScreen(),
                          ),
                        );
                      },
                      child: const Text('Test Mode',
                          style: TextStyle(fontSize: 12)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        Center(
          child: TextButton.icon(
            onPressed: Backend.signOut,
            icon: const Icon(Icons.logout_rounded,
                size: 18, color: AppColors.orangeDark),
            label: const Text(
              'Sign out',
              style: TextStyle(
                color: AppColors.orangeDark,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _diagRow(String label, String status, {required bool ok}) => Container(
        padding: const EdgeInsets.symmetric(vertical: 7),
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: AppColors.border)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              label,
              style: const TextStyle(fontSize: 12, color: AppColors.ink),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: ok ? AppColors.greenSoft : AppColors.amberSoft,
                borderRadius: BorderRadius.circular(99),
              ),
              child: Text(
                status,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: ok ? AppColors.greenDark : AppColors.amberInk,
                ),
              ),
            ),
          ],
        ),
      );
}

class _Row {
  _Row(this.id, this.name, this.username,
      {this.circleDocId, this.members, this.missed});

  final Map<String, dynamic>? missed;
  final String id;
  final String name;
  final String username;
  final String? circleDocId;
  final List<String>? members;
}
