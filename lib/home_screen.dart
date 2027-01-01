import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'activity_screen.dart';
import 'backend.dart';
import 'call_session.dart';
import 'design_demo_screen.dart';
import 'ecosystem.dart';
import 'new_circle_screen.dart';
import 'onboarding_screen.dart';
import 'pins_screen.dart';
import 'privacy.dart';
import 'privacy_screen.dart';
import 'setup_screen.dart';
import 'story_share_screen.dart';
import 'push.dart';
import 'talk_screen.dart';
import 'theme.dart';
import 'ui/tactile.dart';

/// Your people: accepted connections to talk with, and waiting requests.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.profile});

  final Map<String, dynamic> profile;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  Map<String, dynamic> get profile => widget.profile;
  StreamSubscription<MissedCallNotice>? _missedSub;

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

  int _tab = 0; // 0 All, 1 People, 2 Groups
  int _nav = 0; // 0 Circles, 1 Me
  bool _searching = false;
  final TextEditingController _query = TextEditingController();
  List<Friend> _pickable = <Friend>[];
  final Stream<QuerySnapshot<Map<String, dynamic>>> _connStream = Backend.myConnections();
  final Stream<QuerySnapshot<Map<String, dynamic>>> _circleStream = Backend.myCircles();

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
                Text(problem!, style: const TextStyle(color: AppColors.orangeDark)),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: AppColors.orange),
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
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.person_add_alt_1, color: AppColors.orange),
              title: const Text('Add person'),
              subtitle: const Text('Send a request by username'),
              onTap: () {
                Navigator.of(ctx).pop();
                _addPerson();
              },
            ),
            ListTile(
              leading: const Icon(Icons.groups_2_outlined, color: AppColors.green),
              title: const Text('New circle'),
              subtitle: const Text('Talk to several friends in one room'),
              onTap: () {
                Navigator.of(ctx).pop();
                _newCircle(friends);
              },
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

  /// The unanswered call or nudge waiting for me on this room, if recent.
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
    final sameDay = t.year == now.year && t.month == now.month && t.day == now.day;
    return sameDay ? time : 'Yesterday $time';
  }

  /// "Missed call · 10:31" or "Wants to talk · 10:31"; null when nothing is missed.
  String? _missedLine(_Row r, {bool group = false}) {
    final n = r.missed;
    if (n == null) return null;
    final when = _clock(n['at'] as num);
    final isNudge = n['kind'] == 'nudge';
    if (group) {
      final who = '${n['name'] ?? 'Someone'}';
      return isNudge ? '$who wants to talk \u00b7 $when' : 'Missed call from $who \u00b7 $when';
    }
    return isNudge ? 'Wants to talk \u00b7 $when' : 'Missed call \u00b7 $when';
  }

  static const _line = AppColors.surfaceHigh;

  Color _tint(String name) {
    final n = name.codeUnits.fold<int>(0, (a, b) => a + b);
    return <Color>[AppColors.green, AppColors.avatarIndigo, AppColors.callBar][n % 3];
  }

  Widget _chip(String text) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: _line,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          text,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: AppColors.muted,
          ),
        ),
      );

  Widget _personAvatar(String name) => Container(
        width: 48,
        height: 48,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: _tint(name), shape: BoxShape.circle),
        child: Text(
          _initials(name),
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w700,
            fontSize: 16,
          ),
        ),
      );

  Widget _groupAvatar(String name) => Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          color: _tint(name),
          borderRadius: BorderRadius.circular(16),
        ),
        child: const Icon(Icons.groups_2_outlined, color: Colors.white, size: 26),
      );

  String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return '?';
    if (parts.length == 1) {
      return parts.first.substring(0, parts.first.length.clamp(1, 2)).toUpperCase();
    }
    return (parts.first[0] + parts.last[0]).toUpperCase();
  }

  Widget _rowTile({
    required Widget avatar,
    required String title,
    required String subtitle,
    Color subtitleColor = AppColors.muted,
    bool subtitleBold = false,
    Widget? trailing,
    VoidCallback? onTap,
    Widget? below,
  }) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: _line)),
        ),
        child: Column(
          children: [
            Row(
              children: [
                avatar,
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                      ),
                      if (subtitle.isNotEmpty)
                        Text(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14,
                            color: subtitleColor,
                            fontWeight: subtitleBold ? FontWeight.w600 : FontWeight.w400,
                          ),
                        ),
                    ],
                  ),
                ),
                if (trailing != null) ...[const SizedBox(width: 8), trailing],
              ],
            ),
            if (below != null) below,
          ],
        ),
      ),
    );
  }

  Widget _talkButton(VoidCallback onTap) => Material(
        color: AppColors.sand,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: const SizedBox(
            width: 44,
            height: 44,
            child: Icon(Icons.mic, color: AppColors.orange, size: 22),
          ),
        ),
      );

  Widget _heading(String text) => Padding(
        padding: const EdgeInsets.fromLTRB(0, 16, 0, 2),
        child: Text(
          text,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: AppColors.muted,
          ),
        ),
      );

  /// Forest Teal Sharing Location hero card (matches reference image 6).
  Widget _sharingCard(int roomsOn) {
    final paused = Privacy.paused;
    final on = Privacy.master && !paused;
    final title = paused
        ? 'Sharing paused'
        : (on ? 'Sharing Location' : 'Location sharing off');
    final sub = on
        ? 'Visible only to $roomsOn ${roomsOn == 1 ? 'chat or circle' : 'chats & circles'}'
        : 'No one can see your location right now';
    return InkWell(
      onTap: _openPrivacy,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        margin: const EdgeInsets.only(top: 12),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: on ? AppColors.green : AppColors.surfaceLow,
          borderRadius: BorderRadius.circular(18),
          border: on ? null : Border.all(color: AppColors.surfaceHigh),
        ),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: on ? Colors.white.withValues(alpha: 0.16) : AppColors.surfaceHigh,
                shape: BoxShape.circle,
              ),
              child: Icon(
                on ? Icons.location_on : Icons.location_off_outlined,
                color: on ? Colors.white : AppColors.muted,
                size: 20,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: on ? Colors.white : AppColors.ink,
                    ),
                  ),
                  Text(
                    sub,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: on ? Colors.white.withValues(alpha: 0.85) : AppColors.muted,
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: on ? Colors.white.withValues(alpha: 0.18) : Colors.white,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: on ? Colors.white.withValues(alpha: 0.35) : AppColors.surfaceHigh,
                ),
              ),
              child: Text(
                'Manage',
                style: TextStyle(
                  fontSize: 12,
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
      body: SafeArea(
        child: switch (_nav) {
          0 => _circlesTab(),
          1 => const PinsScreen(),
          2 => const ActivityScreen(),
          _ => _meTab(),
        },
      ),
      floatingActionButton: _nav == 0
          ? FloatingActionButton(
              backgroundColor: AppColors.orange,
              foregroundColor: Colors.white,
              elevation: 2,
              shape: const CircleBorder(),
              tooltip: 'Add',
              onPressed: () => _addMenu(_pickable),
              child: const Icon(Icons.add, size: 26),
            )
          : null,
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ValueListenableBuilder<CallSessionInfo?>(
            valueListenable: CallSessionHub.active,
            builder: (context, info, _) {
              if (info == null) return const SizedBox.shrink();
              return MiniCallBar(info: info);
            },
          ),
          Container(
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(top: BorderSide(color: _line)),
            ),
            child: SafeArea(
              top: false,
              child: SizedBox(
                height: 64,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _navItem(0, Icons.groups_rounded, 'Circles'),
                    _navItem(1, Icons.push_pin_rounded, 'Pins'),
                    _navItem(2, Icons.assignment_outlined, 'Log'),
                    _navItem(3, Icons.person_outline, 'Me'),
                  ],
                ),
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

  Widget _navItem(int i, IconData icon, String label) {
    final on = _nav == i;
    final color = on ? AppColors.orange : AppColors.muted;
    return InkWell(
      onTap: () => setState(() => _nav = i),
      child: SizedBox(
        width: 76,
        height: 64,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: color, size: 23),
            const SizedBox(height: 3),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                color: color,
                fontWeight: on ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _meTab() {
    final name = '${profile['displayName'] ?? ''}';
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      children: [
        const Text('Me',
            style: TextStyle(fontSize: 28, fontWeight: FontWeight.w700)),
        const SizedBox(height: 20),
        Row(
          children: [
            _personAvatar(name),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(name,
                      style: const TextStyle(
                          fontSize: 18, fontWeight: FontWeight.w700)),
                  Text('@${profile['username']}',
                      style: const TextStyle(color: AppColors.muted)),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.surfaceLowest,
            borderRadius: BorderRadius.circular(AppRadii.lg),
            border: Border.all(color: AppColors.surfaceHigh),
          ),
          child: Row(
            children: [
              const IsoArt(asset: AppIso.battery, size: 52),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Health & Battery',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const Text(
                      'Keep background calls alive on Android',
                      style: TextStyle(fontSize: 12.5, color: AppColors.muted),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        _meTile(Icons.location_on_outlined, 'Location sharing',
            'Who sees you, accuracy, pause', _openPrivacy),
        _meTile(Icons.auto_stories_outlined, 'Story Share',
            '9:16 card · location hidden by default', () {
          Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const StoryShareScreen()),
          );
        }),
        _meTile(Icons.palette_outlined, 'Design system & motion',
            'Tokens, 3D icons, states & haptics demo', () {
          Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const DesignDemoScreen()),
          );
        }),
        _meTile(Icons.auto_awesome_outlined, 'Replay intro',
            'View the 5-step quick tour', () {
          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (ctx) => OnboardingScreen(
                onFinished: () => Navigator.of(ctx).pop(),
              ),
            ),
          );
        }),
        _meTile(Icons.science_outlined, 'Manual test mode',
            'Connect with a hand-made token', () {
          Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const SetupScreen()),
          );
        }),
        _meTile(Icons.logout, 'Sign out', '', Backend.signOut),
      ],
    );
  }

  Widget _meTile(IconData icon, String title, String sub, VoidCallback onTap) =>
      InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: _line)),
          ),
          child: Row(
            children: [
              Icon(icon, color: AppColors.green),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: const TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w600)),
                    if (sub.isNotEmpty)
                      Text(sub,
                          style: const TextStyle(
                              fontSize: 13, color: AppColors.muted)),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: AppColors.muted),
            ],
          ),
        ),
      );

  Widget _circlesTab() {
    final me = Backend.uid;
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _connStream,
      builder: (context, snap) {
        if (snap.hasError) {
          return Center(child: Text('Could not load: ${snap.error}'));
        }
        if (!snap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final incoming = <_Row>[];
        final outgoing = <_Row>[];
        final friends = <_Row>[];
        final pickable = <Friend>[];
        for (final doc in snap.data!.docs) {
          final d = doc.data();
          final members = List<String>.from(d['members'] as List);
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
                members: List<String>.from(d['members'] as List),
                missed: _myMissed(d, me),
              ));
            }
            groups.sort(
                (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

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
            final nothing = incoming.isEmpty &&
                outgoing.isEmpty &&
                friends.isEmpty &&
                groups.isEmpty;
            final roomsOn = friends.where((r) => Privacy.roomOn(r.id)).length +
                groups.where((r) => Privacy.roomOn(r.id)).length;

            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 120),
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
                                hintText: 'Search people and circles',
                                border: InputBorder.none,
                              ),
                              style: const TextStyle(fontSize: 18),
                            )
                          : const Text(
                              'Circles',
                              style: TextStyle(
                                fontSize: 28,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                    ),
                    if (!_searching) ...[
                      const EcosystemPicker(),
                      const SizedBox(width: 8),
                    ],
                    Material(
                      color: AppColors.sand,
                      shape: const CircleBorder(),
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: () => setState(() {
                          _searching = !_searching;
                          if (!_searching) _query.clear();
                        }),
                        child: SizedBox(
                          width: 40,
                          height: 40,
                          child: Icon(
                            _searching ? Icons.close : Icons.search,
                            size: 20,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                ValueListenableBuilder<MissedCallNotice?>(
                  valueListenable: Push.latestMissed,
                  builder: (context, notice, _) {
                    if (notice == null) return const SizedBox.shrink();
                    return Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: StampToast(
                        label: 'Missed call from ${notice.callerName} · Tap to call back',
                        icon: Icons.phone_missed_rounded,
                        background: const Color(0xFFFDE4DB),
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
                ValueListenableBuilder<Ecosystem?>(
                  valueListenable: Ecosystem.current,
                  builder: (context, eco, _) {
                    final (kicker, title, sub, asset) = switch (eco) {
                      Ecosystem.ops => (
                          'OPERATIONS LENS',
                          'Field & Crowd Teams',
                          'Zone check-ins, SOS alerts & incident log',
                          AppIso.ops,
                        ),
                      Ecosystem.ride => (
                          'RIDE LENS',
                          'Cyclists & Bikers',
                          'Hands-free voice, regroup & ride summary',
                          AppIso.moto,
                        ),
                      null => (
                          'CORE LENS',
                          'Voice & Live Pins',
                          'Instant PTT, offline DIGIPIN & safe zones',
                          AppIso.core,
                        ),
                    };
                    return AnimatedSwitcher(
                      duration: AppMotion.adapt(context, AppMotion.normal),
                      child: Container(
                        key: ValueKey(kicker),
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceLowest,
                          borderRadius: BorderRadius.circular(AppRadii.lg),
                          border: Border.all(color: AppColors.greenBorder),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    kicker,
                                    style: const TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.green,
                                      letterSpacing: 0.7,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    title,
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.ink,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    sub,
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      color: AppColors.muted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            IsoArt(asset: asset, size: 68, float: true),
                          ],
                        ),
                      ),
                    );
                  },
                ),
                LiquidSegmentBar(
                  labels: const ['All', 'People', 'Groups'],
                  selected: _tab,
                  onSelected: (i) => setState(() => _tab = i),
                ),
                _sharingCard(roomsOn),
                const SizedBox(height: 8),
                if (nothing)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 48),
                    child: Text(
                      'No one yet.\n\nTap the + button and add a friend by '
                      'username.\n\nYour username is @${profile['username']}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 16,
                        height: 1.4,
                        color: AppColors.muted,
                      ),
                    ),
                  ),
                if (showPeople && fIn.isNotEmpty) _heading('Requests for you'),
                if (showPeople)
                  for (final r in fIn)
                    _rowTile(
                      avatar: _personAvatar(r.name),
                      title: r.name,
                      subtitle: r.username.isEmpty
                          ? 'wants to connect'
                          : '@${r.username} wants to connect',
                      below: Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            OutlinedButton(
                              onPressed: () => Backend.remove(r.id),
                              child: const Text('Decline'),
                            ),
                            const SizedBox(width: 8),
                            FilledButton(
                              style: FilledButton.styleFrom(
                                backgroundColor: AppColors.green,
                              ),
                              onPressed: () => Backend.accept(r.id),
                              child: const Text('Accept'),
                            ),
                          ],
                        ),
                      ),
                    ),
                if (showGroups)
                  for (final r in fGroups)
                    _rowTile(
                      avatar: _groupAvatar(r.name),
                      title: r.name,
                      subtitle: _missedLine(r, group: true) ??
                          '${r.members!.length} members',
                      subtitleColor: r.missed != null
                          ? AppColors.orangeDark
                          : AppColors.muted,
                      subtitleBold: r.missed != null,
                      onTap: () => _talkGroup(r.id, r.name),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _talkButton(() => _talkGroup(r.id, r.name)),
                          PopupMenuButton<String>(
                            tooltip: 'More',
                            icon: const Icon(Icons.more_vert, color: AppColors.muted),
                            onSelected: (v) {
                              if (v == 'leave') _leaveCircle(r);
                            },
                            itemBuilder: (_) => const [
                              PopupMenuItem(
                                value: 'leave',
                                child: Text('Leave circle'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                if (_tab == 2 && groups.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(24),
                    child: Text(
                      'No circles yet.\n\nTap the + button, then "New circle", '
                      'to talk to several friends in one room.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.muted, height: 1.4),
                    ),
                  ),
                if (showPeople)
                  for (final r in fFriends)
                    _rowTile(
                      avatar: _personAvatar(r.name),
                      title: r.name,
                      subtitle: _missedLine(r) ??
                          (r.username.isEmpty ? '' : '@${r.username}'),
                      subtitleColor: r.missed != null
                          ? AppColors.orangeDark
                          : AppColors.muted,
                      subtitleBold: r.missed != null,
                      onTap: () => _talk(context, r.id, r.name),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _talkButton(() => _talk(context, r.id, r.name)),
                          PopupMenuButton<String>(
                            tooltip: 'More',
                            icon: const Icon(Icons.more_vert, color: AppColors.muted),
                            onSelected: (v) {
                              if (v == 'nudge') _nudge(context, r.id, r.name);
                              if (v == 'remove') {
                                _confirmRemove(
                                  context,
                                  r.id,
                                  'Remove ${r.name}?',
                                  'Remove',
                                );
                              }
                            },
                            itemBuilder: (_) => const [
                              PopupMenuItem(
                                value: 'nudge',
                                child: Text('Send a quiet nudge'),
                              ),
                              PopupMenuItem(value: 'remove', child: Text('Remove')),
                            ],
                          ),
                        ],
                      ),
                    ),
                if (showPeople)
                  for (final r in fOut)
                    _rowTile(
                      avatar: _personAvatar(r.name),
                      title: r.name,
                      subtitle: 'Request sent',
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _chip('Pending'),
                          TextButton(
                            onPressed: () => _confirmRemove(
                              context,
                              r.id,
                              'Cancel the request to ${r.name}?',
                              'Cancel request',
                            ),
                            child: const Text('Cancel'),
                          ),
                        ],
                      ),
                    ),
              ],
            );
          },
        );
      },
    );
  }
}

class _Row {
  _Row(this.id, this.name, this.username,
      {this.circleDocId, this.members, this.missed});

  /// Last call or nudge you have not answered yet: {by, name, at, kind}.
  final Map<String, dynamic>? missed;

  final String id;
  final String name;
  final String username;
  final String? circleDocId;
  final List<String>? members;
}
