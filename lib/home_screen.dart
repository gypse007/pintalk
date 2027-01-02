import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'activity_screen.dart';
import 'auth_screens.dart';
import 'backend.dart';
import 'call_session.dart';
import 'ecosystem.dart';
import 'new_circle_screen.dart';
import 'onboarding_screen.dart';
import 'permissions_screen.dart';
import 'pins_screen.dart';
import 'privacy.dart';
import 'privacy_screen.dart';
import 'push.dart';
import 'ride.dart';
import 'story_share_screen.dart';
import 'talk_screen.dart';
import 'theme.dart';
import 'ui/tactile.dart';

/// PinTalk shell with 8pt grid, 4 font sizes, layered glass, and ambient light.
/// Uses IndexedStack + broadcast Firestore streams so Circles NEVER fails to load.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.profile});

  final Map<String, dynamic> profile;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  Map<String, dynamic> get profile => widget.profile;
  StreamSubscription<MissedCallNotice>? _missedSub;

  int _tab = 0; // Circles filter: 0 All, 1 People, 2 Groups
  int _nav = 0; // 0 Home, 1 Circles, 2 Live, 3 Pins, 4 Me
  bool _searching = false;
  String? _holdingId;
  int _accIdx = 1; // 0 Precise, 1 Balanced, 2 Saver
  final TextEditingController _query = TextEditingController();
  List<Friend> _pickable = <Friend>[];
  _Row? _firstRoom;

  // Broadcast streams prevent "Stream has already been listened to" across tabs.
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _connStream =
      Backend.myConnections().asBroadcastStream();
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _circleStream =
      Backend.myCircles().asBroadcastStream();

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

  String get _firstName {
    final full = '${profile['displayName'] ?? ''}'.trim();
    if (full.isEmpty) return 'there';
    return full.split(RegExp(r'\s+')).first;
  }

  void _openActivityPage() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          backgroundColor: AppColors.cream,
          appBar: AppBar(
            title: const Text(
              'Activity & Log',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: AppType.title,
              ),
            ),
          ),
          body: const SafeArea(child: ActivityScreen()),
        ),
      ),
    );
  }

  Future<void> _openPermissions() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (ctx) => PermissionsSetupScreen(
          onFinished: () => Navigator.of(ctx).pop(),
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

  Future<void> _addPerson() async {
    final controller = TextEditingController();
    String? problem;
    var busy = false;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: const Text(
            'Add a person',
            style: TextStyle(fontSize: AppType.title, fontWeight: FontWeight.w800),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Type their PinTalk username. They get a request and must accept before you can talk.',
                style: TextStyle(fontSize: AppType.body, height: 1.4),
              ),
              const SizedBox(height: AppGrid.s2),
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
                const SizedBox(height: AppGrid.s1),
                Text(
                  problem!,
                  style: const TextStyle(
                    fontSize: AppType.caption,
                    color: AppColors.orangeDark,
                  ),
                ),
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

  void _talk(BuildContext context, String id, String name) {
    Push.clearMissedFor(id);
    TalkScreen.open(Navigator.of(context), connectionId: id, label: name);
  }

  void _openLiveTab() {
    if (CallSessionHub.hosted.value != null) {
      CallSessionHub.resume();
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
        content: Text('Add a person or crew first to open a Live Room.'),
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
      setState(() {
        _nav = 1;
        _tab = 2;
      });
    }
  }

  void _addMenu(List<Friend> friends) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.cream,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppGrid.s2),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: AppGrid.s2),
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
                title: const Text(
                  'Add person',
                  style: TextStyle(
                    fontSize: AppType.title,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                subtitle: const Text(
                  'Send a request by @username',
                  style: TextStyle(fontSize: AppType.caption),
                ),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _addPerson();
                },
              ),
              const SizedBox(height: AppGrid.s1),
              ListTile(
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16)),
                leading: const CircleAvatar(
                  backgroundColor: AppColors.sosTint,
                  child: Icon(Icons.groups_2_outlined, color: AppColors.orange),
                ),
                title: const Text(
                  'New crew',
                  style: TextStyle(
                    fontSize: AppType.title,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                subtitle: const Text(
                  'Talk to several friends in one room',
                  style: TextStyle(fontSize: AppType.caption),
                ),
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

  Future<void> _showQuickSheet(_Row r, {bool isGroup = false}) async {
    HapticFeedback.heavyImpact();
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.cream,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppGrid.s2),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: AppGrid.s2),
                decoration: BoxDecoration(
                  color: AppColors.surfaceHighest,
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
              Row(
                children: [
                  _squircleAvatar(r.name,
                      isGroup: isGroup, live: r.missed != null),
                  const SizedBox(width: AppGrid.s2),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          r.name,
                          style: const TextStyle(
                            fontSize: AppType.title,
                            fontWeight: FontWeight.w800,
                            color: AppColors.ink,
                          ),
                        ),
                        Text(
                          isGroup
                              ? '${r.members?.length ?? 0} members'
                              : (r.username.isEmpty
                                  ? 'Circle member'
                                  : '@${r.username}'),
                          style: const TextStyle(
                            fontSize: AppType.caption,
                            color: AppColors.inkSubtle,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppGrid.s2),
              Row(
                children: [
                  Expanded(
                    child: _quickActionTile(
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
                  ),
                  const SizedBox(width: AppGrid.s1),
                  Expanded(
                    child: _quickActionTile(
                      icon: Icons.notifications_active_outlined,
                      label: 'Buzz Nudge',
                      color: AppColors.orange,
                      bg: AppColors.sosTint,
                      onTap: () {
                        Navigator.of(ctx).pop();
                        _nudge(context, r.id, r.name);
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppGrid.s1),
              if (isGroup)
                TextButton.icon(
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    _leaveCircle(r);
                  },
                  icon: const Icon(Icons.logout_rounded,
                      size: 16, color: AppColors.orangeDark),
                  label: const Text(
                    'Leave crew',
                    style: TextStyle(
                      fontSize: AppType.body,
                      color: AppColors.orangeDark,
                    ),
                  ),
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
                  label: const Text(
                    'Remove person',
                    style: TextStyle(
                      fontSize: AppType.body,
                      color: AppColors.orangeDark,
                    ),
                  ),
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
  }) =>
      TactilePress(
        onTap: onTap,
        child: Container(
          height: 52,
          padding: const EdgeInsets.symmetric(horizontal: AppGrid.s2),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 18, color: color),
              const SizedBox(width: AppGrid.s1),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: AppType.body,
                    fontWeight: FontWeight.w800,
                    color: color,
                  ),
                ),
              ),
            ],
          ),
        ),
      );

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

  Widget _squircleAvatar(String name, {bool isGroup = false, bool live = false}) {
    final bg = isGroup ? AppColors.green : _tint(name);
    return SizedBox(
      width: 48,
      height: 48,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: 48,
            height: 48,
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
                      fontSize: AppType.body,
                    ),
                  ),
          ),
          if (live)
            Positioned(
              right: -2,
              bottom: -2,
              child: Container(
                width: 14,
                height: 14,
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

  @override
  Widget build(BuildContext context) {
    final lens = _activeLens;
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
            body: AmbientBackdrop(
              glowColor: lens.heroGradient.first,
              child: Stack(
                children: [
                  SafeArea(
                    bottom: false,
                    // IndexedStack keeps every tab alive (fixes Circles stream error!)
                    child: IndexedStack(
                      index: _nav == 2 ? 0 : (_nav > 2 ? _nav - 1 : _nav),
                      children: [
                        _homeTab(),
                        _circlesTab(),
                        const PinsScreen(),
                        _meTab(),
                      ],
                    ),
                  ),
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
                              if (i == 2) {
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
      ),
    );
  }

  /// TAB 0 — HOME: Ambient light, layered glass, upgraded Mode Selector Deck,
  /// zero OSM iD editor, zero Distance Calibrator.
  Widget _homeTab() {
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
              final friends = <_Row>[];
              final pickable = <Friend>[];
              for (final doc in snap.data?.docs ?? const []) {
                final d = doc.data();
                final members = List<String>.from(d['members'] as List? ?? []);
                final other =
                    members.firstWhere((m) => m != me, orElse: () => '');
                final names =
                    Map<String, dynamic>.from(d['names'] as Map? ?? {});
                final users =
                    Map<String, dynamic>.from(d['usernames'] as Map? ?? {});
                if (d['status'] == 'accepted') {
                  final row = _Row(
                    doc.id,
                    (names[other] as String?) ?? 'Friend',
                    (users[other] as String?) ?? '',
                    missed: _myMissed(d, me),
                  );
                  friends.add(row);
                  pickable.add(Friend(other, row.name, row.username));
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
                      members: List<String>.from(d['members'] as List? ?? []),
                      missed: _myMissed(d, me),
                    ));
                  }
                  final allRooms = <_Row>[...groups, ...friends];
                  _firstRoom = allRooms.isNotEmpty ? allRooms.first : null;

                  return ListView(
                    padding: const EdgeInsets.fromLTRB(
                      AppGrid.s2,
                      AppGrid.s2,
                      AppGrid.s2,
                      128,
                    ),
                    children: [
                      // Clean greeting
                      Text(
                        'Hi $_firstName',
                        style: const TextStyle(
                          fontSize: AppType.display,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.6,
                          color: AppColors.ink,
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Pick how you move — voice & live pins adapt.',
                        style: TextStyle(
                          fontSize: AppType.body,
                          color: AppColors.muted,
                        ),
                      ),

                      // Missed call toast
                      ValueListenableBuilder<MissedCallNotice?>(
                        valueListenable: Push.latestMissed,
                        builder: (context, notice, _) {
                          if (notice == null) return const SizedBox.shrink();
                          return Padding(
                            padding: const EdgeInsets.only(top: AppGrid.s2),
                            child: StampToast(
                              label:
                                  'Missed call from ${notice.callerName} · Call back',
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

                      const SizedBox(height: AppGrid.s2),

                      // Hero Active Lens Card
                      EcoHeroCard(
                        kicker: lens.kicker,
                        title: lens.heroTitle,
                        subtitle: lens.heroSub,
                        ctaLabel: 'Open Live Room',
                        isoAsset: lens.isoAsset,
                        gradient: lens.heroGradient,
                        onTap: _openLiveTab,
                      ),

                      const SizedBox(height: AppGrid.s3),

                      // UPGRADED Interactive Glass Mode Selector Deck
                      const Text(
                        'CHOOSE YOUR MODE',
                        style: TextStyle(
                          fontSize: AppType.caption,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.7,
                          color: AppColors.inkSubtle,
                        ),
                      ),
                      const SizedBox(height: AppGrid.s1),
                      SizedBox(
                        height: 112,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: LensSpec.all.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(width: AppGrid.s1),
                          itemBuilder: (_, i) {
                            final item = LensSpec.all[i];
                            final active = item.key == lens.key;
                            return TactilePress(
                              onTap: () async {
                                await LensPickGrid.applyLens(item);
                                if (mounted) setState(() {});
                              },
                              child: GlassCard(
                                radius: 20,
                                padding: const EdgeInsets.all(12),
                                tint: active
                                    ? AppColors.greenSoft
                                        .withValues(alpha: 0.92)
                                    : Colors.white.withValues(alpha: 0.78),
                                borderColor: active
                                    ? AppColors.green
                                    : Colors.white.withValues(alpha: 0.9),
                                child: SizedBox(
                                  width: 104,
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          IsoArt(
                                            asset: item.isoAsset,
                                            size: 40,
                                          ),
                                          if (active)
                                            Container(
                                              width: 10,
                                              height: 10,
                                              decoration: const BoxDecoration(
                                                color: AppColors.green,
                                                shape: BoxShape.circle,
                                              ),
                                            ),
                                        ],
                                      ),
                                      Text(
                                        item.shortLabel,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: AppType.body,
                                          fontWeight: FontWeight.w800,
                                          color: active
                                              ? AppColors.greenDark
                                              : AppColors.ink,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),

                      const SizedBox(height: AppGrid.s3),

                      // Clean 2x2 Quick Actions (zero OSM iD, zero Calibrator)
                      const Text(
                        'QUICK ACTIONS',
                        style: TextStyle(
                          fontSize: AppType.caption,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.7,
                          color: AppColors.inkSubtle,
                        ),
                      ),
                      const SizedBox(height: AppGrid.s1),
                      GridView.count(
                        crossAxisCount: 2,
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        mainAxisSpacing: AppGrid.s1,
                        crossAxisSpacing: AppGrid.s1,
                        childAspectRatio: 1.55,
                        children: [
                          _homeActionTile(
                            icon: Icons.mic_rounded,
                            title: 'Live Room',
                            subtitle: allRooms.isEmpty
                                ? 'Add a crew'
                                : '${allRooms.length} ready',
                            accent: AppColors.green,
                            bg: AppColors.greenSoft,
                            onTap: _openLiveTab,
                          ),
                          _homeActionTile(
                            icon: Icons.radar_rounded,
                            title: 'Safe Zones',
                            subtitle: 'Create & alerts',
                            accent: AppColors.orange,
                            bg: AppColors.sosTint,
                            onTap: () => setState(() => _nav = 3),
                          ),
                          _homeActionTile(
                            icon: Icons.auto_stories_outlined,
                            title: 'Story Share',
                            subtitle: 'Real map cards',
                            accent: AppColors.callBar,
                            bg: AppColors.sand,
                            onTap: () {
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => const StoryShareScreen(),
                                ),
                              );
                            },
                          ),
                          _homeActionTile(
                            icon: Icons.show_chart_rounded,
                            title: 'Activity',
                            subtitle: 'Trips & logs',
                            accent: AppColors.avatarIndigo,
                            bg: const Color(0xFFEAEFF8),
                            onTap: _openActivityPage,
                          ),
                        ],
                      ),

                      const SizedBox(height: AppGrid.s3),

                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'YOUR CIRCLES',
                            style: TextStyle(
                              fontSize: AppType.caption,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.7,
                              color: AppColors.inkSubtle,
                            ),
                          ),
                          GestureDetector(
                            onTap: () => setState(() => _nav = 1),
                            child: const Text(
                              'See all →',
                              style: TextStyle(
                                fontSize: AppType.caption,
                                fontWeight: FontWeight.w800,
                                color: AppColors.greenDark,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppGrid.s1),
                      if (allRooms.isEmpty)
                        GlassCard(
                          child: Column(
                            children: [
                              IsoArt(asset: lens.isoAsset, size: 64),
                              const SizedBox(height: AppGrid.s1),
                              const Text(
                                'No crews yet',
                                style: TextStyle(
                                  fontSize: AppType.title,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.ink,
                                ),
                              ),
                              const SizedBox(height: 4),
                              const Text(
                                'Open Crew to add friends or start a group.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: AppType.body,
                                  color: AppColors.muted,
                                ),
                              ),
                            ],
                          ),
                        )
                      else
                        SizedBox(
                          height: 80,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: allRooms.take(6).length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(width: AppGrid.s1),
                            itemBuilder: (_, i) {
                              final r = allRooms[i];
                              return TactilePress(
                                onTap: () => r.circleDocId != null
                                    ? _talkGroup(r.id, r.name)
                                    : _talk(context, r.id, r.name),
                                child: GlassCard(
                                  radius: 20,
                                  padding: const EdgeInsets.all(12),
                                  child: SizedBox(
                                    width: 148,
                                    child: Row(
                                      children: [
                                        _squircleAvatar(
                                          r.name,
                                          isGroup: r.circleDocId != null,
                                          live: r.missed != null,
                                        ),
                                        const SizedBox(width: AppGrid.s1),
                                        Expanded(
                                          child: Column(
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                r.name,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  fontSize: AppType.body,
                                                  fontWeight: FontWeight.w800,
                                                  color: AppColors.ink,
                                                ),
                                              ),
                                              const Text(
                                                'Tap to talk',
                                                style: TextStyle(
                                                  fontSize: AppType.caption,
                                                  color: AppColors.greenDark,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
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

  Widget _homeActionTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color accent,
    required Color bg,
    required VoidCallback onTap,
  }) =>
      TactilePress(
        onTap: onTap,
        child: GlassCard(
          radius: 20,
          padding: const EdgeInsets.all(AppGrid.s2),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, size: 19, color: accent),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: AppType.title,
                      fontWeight: FontWeight.w800,
                      color: AppColors.ink,
                    ),
                  ),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: AppType.caption,
                      color: AppColors.inkSubtle,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      );

  /// TAB 1 — Fixed & ultra-clean CIRCLES directory.
  Widget _circlesTab() {
    final me = Backend.uid;
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _connStream,
      builder: (context, snap) {
        if (snap.hasError) {
          return Padding(
            padding: const EdgeInsets.all(AppGrid.s2),
            child: ErrorStateCard(
              title: 'Could not load circles',
              body: '${snap.error}',
              onRetry: () => setState(() {}),
            ),
          );
        }
        if (!snap.hasData) {
          return ListView(
            padding: const EdgeInsets.fromLTRB(AppGrid.s2, AppGrid.s2, AppGrid.s2, 128),
            children: const [
              LoadingSkeletonCard(height: 76),
              SizedBox(height: AppGrid.s1),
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
          final members = List<String>.from(d['members'] as List? ?? []);
          final other = members.firstWhere((m) => m != me, orElse: () => '');
          final names = Map<String, dynamic>.from(d['names'] as Map? ?? {});
          final users = Map<String, dynamic>.from(d['usernames'] as Map? ?? {});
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
                members: List<String>.from(d['members'] as List? ?? []),
                missed: _myMissed(d, me),
              ));
            }
            groups.sort(
                (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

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
                                fontSize: AppType.title,
                                fontWeight: FontWeight.w600,
                              ),
                            )
                          : const Text(
                              'Crew',
                              style: TextStyle(
                                fontSize: AppType.display,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.6,
                                color: AppColors.ink,
                              ),
                            ),
                    ),
                    TactilePress(
                      onTap: () => setState(() {
                        _searching = !_searching;
                        if (!_searching) _query.clear();
                      }),
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: const BoxDecoration(
                          color: AppColors.sand,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          _searching ? Icons.close : Icons.search_rounded,
                          size: 20,
                          color: AppColors.ink,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppGrid.s1),
                    TactilePress(
                      onTap: () => _addMenu(_pickable),
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: const BoxDecoration(
                          color: AppColors.green,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.add_rounded,
                            size: 22, color: Colors.white),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppGrid.s2),
                LiquidSegmentBar(
                  labels: const ['All', 'People', 'Groups'],
                  selected: _tab,
                  onSelected: (i) => setState(() => _tab = i),
                  activeTextColor: AppColors.ink,
                ),
                const SizedBox(height: AppGrid.s2),
                if (showPeople && fIn.isNotEmpty) ...[
                  const Text(
                    'REQUESTS FOR YOU',
                    style: TextStyle(
                      fontSize: AppType.caption,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.7,
                      color: AppColors.inkSubtle,
                    ),
                  ),
                  const SizedBox(height: AppGrid.s1),
                  GlassCard(
                    padding: const EdgeInsets.all(AppGrid.s2),
                    child: Column(
                      children: [
                        for (final r in fIn)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: Column(
                              children: [
                                Row(
                                  children: [
                                    _squircleAvatar(r.name),
                                    const SizedBox(width: AppGrid.s2),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            r.name,
                                            style: const TextStyle(
                                              fontSize: AppType.title,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                          Text(
                                            r.username.isEmpty
                                                ? 'wants to connect'
                                                : '@${r.username} wants to connect',
                                            style: const TextStyle(
                                              fontSize: AppType.caption,
                                              color: AppColors.inkSubtle,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: AppGrid.s1),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.end,
                                  children: [
                                    OutlinedButton(
                                      onPressed: () => Backend.remove(r.id),
                                      child: const Text('Decline'),
                                    ),
                                    const SizedBox(width: AppGrid.s1),
                                    FilledButton(
                                      onPressed: () => Backend.accept(r.id),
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
                  const SizedBox(height: AppGrid.s2),
                ],
                if (visibleRows.isNotEmpty)
                  GlassCard(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppGrid.s2,
                      vertical: 4,
                    ),
                    child: Column(
                      children: [
                        for (var i = 0; i < visibleRows.length; i++)
                          _circleCardRow(
                            visibleRows[i],
                            isGroup: visibleRows[i].circleDocId != null,
                            showDivider: i < visibleRows.length - 1,
                          ),
                      ],
                    ),
                  )
                else if (fIn.isEmpty && fOut.isEmpty)
                  EmptyStateCard(
                    isoAsset: _activeLens.isoAsset,
                    title: 'Start your first crew',
                    body:
                        'Tap + to add a friend by @username or create a group room. Your handle is @${profile['username']}.',
                    actionLabel: 'Add person',
                    onAction: _addPerson,
                  ),
                if (showPeople && fOut.isNotEmpty) ...[
                  const SizedBox(height: AppGrid.s2),
                  const Text(
                    'PENDING SENT',
                    style: TextStyle(
                      fontSize: AppType.caption,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.7,
                      color: AppColors.inkSubtle,
                    ),
                  ),
                  const SizedBox(height: AppGrid.s1),
                  GlassCard(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppGrid.s2,
                      vertical: 4,
                    ),
                    child: Column(
                      children: [
                        for (final r in fOut)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            child: Row(
                              children: [
                                _squircleAvatar(r.name),
                                const SizedBox(width: AppGrid.s2),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        r.name,
                                        style: const TextStyle(
                                          fontSize: AppType.title,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      const Text(
                                        'Request sent',
                                        style: TextStyle(
                                          fontSize: AppType.caption,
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
  }

  Widget _circleCardRow(
    _Row r, {
    required bool isGroup,
    required bool showDivider,
  }) {
    final missed = _missedLine(r, group: isGroup);
    final sub = missed ??
        (isGroup
            ? '${r.members?.length ?? 0} members'
            : (r.username.isEmpty ? 'Tap to talk' : '@${r.username}'));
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
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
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
            const SizedBox(width: AppGrid.s2),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    r.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: AppType.title,
                      fontWeight: FontWeight.w700,
                      color: AppColors.ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    sub,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: AppType.caption,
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
            const SizedBox(width: AppGrid.s1),
            TactilePress(
              onTap: () => isGroup
                  ? _talkGroup(r.id, r.name)
                  : _talk(context, r.id, r.name),
              child: Container(
                width: 44,
                height: 44,
                decoration: const BoxDecoration(
                  color: AppColors.greenSoft,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.mic_rounded,
                    color: AppColors.greenDark, size: 20),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// TAB 4 — ME / PROFILE (single clean home for settings & permissions).
  Widget _meTab() {
    final name = '${profile['displayName'] ?? 'PinTalk User'}';
    final handle = '@${profile['username'] ?? ''}';
    final accDesc = const [
      'Best GPS fix every 1–2s. Uses more battery while moving.',
      'Updates about every 5 seconds while moving, less often when stopped.',
      'Low power mode every 20–30s. Best for multi-day treks.',
    ][_accIdx];

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppGrid.s2,
        AppGrid.s2,
        AppGrid.s2,
        128,
      ),
      children: [
        const Text(
          'Me',
          style: TextStyle(
            fontSize: AppType.display,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.6,
            color: AppColors.ink,
          ),
        ),
        const SizedBox(height: AppGrid.s2),
        GlassCard(
          child: Row(
            children: [
              _squircleAvatar(name),
              const SizedBox(width: AppGrid.s2),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: const TextStyle(
                        fontSize: AppType.title,
                        fontWeight: FontWeight.w800,
                        color: AppColors.ink,
                      ),
                    ),
                    Text(
                      handle,
                      style: const TextStyle(
                        fontSize: AppType.caption,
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
                child: const Text(
                  'Replay intro',
                  style: TextStyle(fontSize: AppType.caption),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppGrid.s2),
        GlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Builder(
                builder: (_) {
                  final sharingOn = Privacy.master && !Privacy.paused;
                  return AnimatedContainer(
                    duration: AppMotion.adapt(context, AppMotion.fast),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: sharingOn ? AppColors.green : AppColors.sand,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: sharingOn
                            ? AppColors.greenDark
                            : AppColors.border,
                      ),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                sharingOn
                                    ? 'Sharing live location'
                                    : 'Location sharing off',
                                style: TextStyle(
                                  fontSize: AppType.body,
                                  fontWeight: FontWeight.w700,
                                  color: sharingOn
                                      ? Colors.white
                                      : AppColors.ink,
                                ),
                              ),
                              Text(
                                sharingOn
                                    ? 'Visible to selected crew members'
                                    : 'Paused · no one sees your live pin',
                                style: TextStyle(
                                  fontSize: AppType.caption,
                                  color: sharingOn
                                      ? Colors.white70
                                      : AppColors.muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Switch(
                          value: sharingOn,
                          activeThumbColor: Colors.white,
                          activeTrackColor:
                              Colors.white.withValues(alpha: 0.35),
                          inactiveThumbColor: AppColors.muted,
                          inactiveTrackColor: AppColors.surfaceHighest,
                          onChanged: (_) => _openPrivacy(),
                        ),
                      ],
                    ),
                  );
                },
              ),
              const SizedBox(height: AppGrid.s2),
              LiquidSegmentBar(
                labels: const ['Precise', 'Balanced', 'Saver'],
                selected: _accIdx,
                onSelected: (i) => setState(() => _accIdx = i),
                height: 40,
                activeTextColor: AppColors.ink,
              ),
              const SizedBox(height: AppGrid.s1),
              Text(
                accDesc,
                style: const TextStyle(
                  fontSize: AppType.caption,
                  height: 1.4,
                  color: AppColors.muted,
                ),
              ),
              const SizedBox(height: AppGrid.s1),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: _openPrivacy,
                  icon: const Icon(Icons.tune_rounded, size: 16),
                  label: const Text('Manage per-crew privacy'),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppGrid.s2),
        GlassCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              _meLinkTile(
                icon: Icons.verified_user_outlined,
                title: 'Permissions & Quick Setup',
                subtitle: 'Mic, location, alerts, optional island & battery',
                onTap: _openPermissions,
              ),
              _meLinkTile(
                icon: Icons.show_chart_rounded,
                title: 'Activity & Log',
                subtitle: 'Completed sessions, rides, ops & story cards',
                onTap: _openActivityPage,
              ),
              _meLinkTile(
                icon: Icons.auto_stories_outlined,
                title: 'Story Share Studio',
                subtitle: 'Real map cards · location hidden by default',
                showDivider: false,
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const StoryShareScreen(),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: AppGrid.s2),
        Center(
          child: TextButton.icon(
            onPressed: Backend.signOut,
            icon: const Icon(Icons.logout_rounded,
                size: 18, color: AppColors.orangeDark),
            label: const Text(
              'Sign out',
              style: TextStyle(
                fontSize: AppType.body,
                color: AppColors.orangeDark,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _meLinkTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    bool showDivider = true,
  }) =>
      InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppGrid.s2,
            vertical: 14,
          ),
          decoration: BoxDecoration(
            border: showDivider
                ? const Border(bottom: BorderSide(color: AppColors.border))
                : null,
          ),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: AppColors.greenSoft,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, size: 18, color: AppColors.greenDark),
              ),
              const SizedBox(width: AppGrid.s2),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: AppType.body,
                        fontWeight: FontWeight.w700,
                        color: AppColors.ink,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontSize: AppType.caption,
                        color: AppColors.inkSubtle,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded,
                  color: AppColors.inkSubtle),
            ],
          ),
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
