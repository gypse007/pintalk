import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'digipin.dart';
import 'ride.dart';
import 'theme.dart';
import 'ui/tactile.dart';

/// A way of using the app. The core voice + live-pin app stays the same;
/// each ecosystem layers its own quick calls and field tools.
enum Ecosystem {
  ops(
    'Operations',
    'Field & crowd teams',
    Icons.support_agent,
    ['On site', 'Crowd building', 'Medical needed', 'Need backup', 'All clear'],
  ),
  ride(
    'Ride',
    'Cyclists & bikers',
    Icons.two_wheeler,
    ['Stopping', 'Slow down', 'Regroup', 'Need help'],
  );

  const Ecosystem(this.title, this.who, this.icon, this.calls);

  final String title;
  final String who;
  final IconData icon;
  final List<String> calls;

  static const _key = 'ecosystem';
  static const _roleKey = 'ops_role';
  static const _zoneKey = 'ops_zone';
  static const _crowdKey = 'ops_crowd';

  static final ValueNotifier<Ecosystem?> current = ValueNotifier(null);
  static final ValueNotifier<OpsRole> opsRole = ValueNotifier(OpsRole.volunteer);
  static final ValueNotifier<String> opsZone = ValueNotifier('Entry Gate');
  static final ValueNotifier<CrowdLevel> opsCrowd =
      ValueNotifier(CrowdLevel.low);

  static bool get isOps => current.value == Ecosystem.ops;

  static Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    current.value = values.asNameMap()[prefs.getString(_key)];
    opsRole.value =
        OpsRole.values.asNameMap()[prefs.getString(_roleKey)] ?? OpsRole.volunteer;
    final savedZone = prefs.getString(_zoneKey);
    if (savedZone != null && savedZone.trim().isNotEmpty) {
      opsZone.value = savedZone.trim();
    }
    opsCrowd.value =
        CrowdLevel.values.asNameMap()[prefs.getString(_crowdKey)] ??
            CrowdLevel.low;
  }

  static Future<void> choose(Ecosystem? e) async {
    current.value = e;
    final prefs = await SharedPreferences.getInstance();
    e == null ? await prefs.remove(_key) : await prefs.setString(_key, e.name);
  }

  static Future<void> setRole(OpsRole role) async {
    opsRole.value = role;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_roleKey, role.name);
  }

  static Future<void> setCheckIn({
    required String zone,
    required CrowdLevel crowd,
  }) async {
    final cleanZone = zone.trim().isEmpty ? 'Sector' : zone.trim();
    opsZone.value = cleanZone;
    opsCrowd.value = crowd;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_zoneKey, cleanZone);
    await prefs.setString(_crowdKey, crowd.name);
  }
}

/// Field roles for Operations (Pushkaralu / mass-gathering & event teams).
enum OpsRole {
  lead('Lead', 'Command', Icons.verified_user_outlined),
  ghat('Ghat', 'Queue & dip', Icons.water_outlined),
  medical('Medical', 'First aid', Icons.medical_services_outlined),
  traffic('Traffic', 'Parking & flow', Icons.traffic_outlined),
  volunteer('Volunteer', 'Support', Icons.badge_outlined);

  const OpsRole(this.label, this.hint, this.icon);

  final String label;
  final String hint;
  final IconData icon;

  static OpsRole fromName(String? name) =>
      values.asNameMap()[name] ?? OpsRole.volunteer;
}

/// Crowd density level reported at a zone/ghat.
enum CrowdLevel {
  low('Low', 'Flowing', AppColors.greenSoft, AppColors.green),
  medium('Med', 'Building', AppColors.amberSoft, AppColors.amberInk),
  high('High', 'Hold entry', Color(0xFFFDE4DB), AppColors.orangeDark);

  const CrowdLevel(this.label, this.hint, this.bg, this.fg);

  final String label;
  final String hint;
  final Color bg;
  final Color fg;

  static CrowdLevel fromName(String? name) =>
      values.asNameMap()[name] ?? CrowdLevel.low;
}

/// Preset Pushkaralu / event sectors; users can also type a custom zone.
const List<String> kDefaultOpsZones = <String>[
  'Ghat 1',
  'Ghat 2',
  'Entry Gate',
  'Parking Hub',
  'Medical Tent',
  'Help Desk',
];

enum IncidentKind { call, checkin, sos, lost }

enum IncidentStatus { open, acked, resolved }

/// A single timestamped entry in the Operations live incident & call log.
class OpsIncident {
  OpsIncident({
    required this.id,
    required this.kind,
    required this.message,
    required this.byId,
    required this.byName,
    required this.role,
    required this.zone,
    required this.atMs,
    this.crowd,
    this.lat,
    this.lng,
    String? digipin,
    this.status = IncidentStatus.open,
    this.pendingSync = false,
    this.updatedBy,
    this.updatedAtMs,
  }) : digipin = digipin ??
            ((lat != null && lng != null) ? Digipin.encode(lat, lng) : null);

  final String id;
  final IncidentKind kind;
  final String message;
  final String byId;
  final String byName;
  final OpsRole role;
  final String zone;
  final int atMs;
  final CrowdLevel? crowd;
  final double? lat;
  final double? lng;
  final String? digipin;
  final IncidentStatus status;
  final bool pendingSync;
  final String? updatedBy;
  final int? updatedAtMs;

  bool get isSos => kind == IncidentKind.sos;
  bool get isLost => kind == IncidentKind.lost;
  bool get isOpen => status != IncidentStatus.resolved;

  OpsIncident copyWith({
    IncidentStatus? status,
    bool? pendingSync,
    String? updatedBy,
    int? updatedAtMs,
  }) {
    return OpsIncident(
      id: id,
      kind: kind,
      message: message,
      byId: byId,
      byName: byName,
      role: role,
      zone: zone,
      atMs: atMs,
      crowd: crowd,
      lat: lat,
      lng: lng,
      digipin: digipin,
      status: status ?? this.status,
      pendingSync: pendingSync ?? this.pendingSync,
      updatedBy: updatedBy ?? this.updatedBy,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
    );
  }

  /// Compact SMS fallback text with offline DIGIPIN for zero-data situations.
  String smsText() {
    final tag = isSos
        ? 'SOS'
        : isLost
            ? 'LOST'
            : kind.name.toUpperCase();
    final pin = digipin != null ? ' | DIGIPIN: $digipin' : '';
    final c = crowd != null ? ' | Crowd: ${crowd!.label}' : '';
    return '$tag | $byName (${role.label}) | $zone$c$pin | $message';
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'kind': kind.name,
        'msg': message,
        'byId': byId,
        'by': byName,
        'role': role.name,
        'zone': zone,
        'at': atMs,
        if (crowd != null) 'crowd': crowd!.name,
        if (lat != null) 'lat': lat,
        if (lng != null) 'lng': lng,
        if (digipin != null) 'pin': digipin,
        'status': status.name,
        if (pendingSync) 'pending': true,
        if (updatedBy != null) 'uBy': updatedBy,
        if (updatedAtMs != null) 'uAt': updatedAtMs,
      };

  static OpsIncident? fromJson(Map<String, dynamic> map) {
    final id = map['id'];
    final msg = map['msg'];
    final at = map['at'];
    if (id is! String || msg is! String || at is! num) return null;
    final kind =
        IncidentKind.values.asNameMap()[map['kind']] ?? IncidentKind.call;
    final status =
        IncidentStatus.values.asNameMap()[map['status']] ?? IncidentStatus.open;
    return OpsIncident(
      id: id,
      kind: kind,
      message: msg,
      byId: map['byId'] is String ? map['byId'] as String : '',
      byName: map['by'] is String ? map['by'] as String : 'Team',
      role: OpsRole.fromName(map['role'] is String ? map['role'] as String : null),
      zone: map['zone'] is String && (map['zone'] as String).isNotEmpty
          ? map['zone'] as String
          : 'Sector',
      atMs: at.toInt(),
      crowd: map['crowd'] is String
          ? CrowdLevel.fromName(map['crowd'] as String)
          : null,
      lat: map['lat'] is num ? (map['lat'] as num).toDouble() : null,
      lng: map['lng'] is num ? (map['lng'] as num).toDouble() : null,
      digipin: map['pin'] is String ? map['pin'] as String : null,
      status: status,
      pendingSync: map['pending'] == true,
      updatedBy: map['uBy'] is String ? map['uBy'] as String : null,
      updatedAtMs: map['uAt'] is num ? (map['uAt'] as num).toInt() : null,
    );
  }

  String formattedTime() {
    final dt = DateTime.fromMillisecondsSinceEpoch(atMs);
    final h = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    final m = dt.minute.toString().padLeft(2, '0');
    final ap = dt.hour >= 12 ? 'PM' : 'AM';
    return '$h:$m $ap';
  }
}

/// Manages the live incident list for a single room, persisted locally.
class OpsLogStore {
  OpsLogStore(this.roomKey);

  final String roomKey;
  static const int _maxEntries = 100;
  final List<OpsIncident> entries = <OpsIncident>[];

  String get _prefsKey => 'ops_log_$roomKey';

  int get openCount => entries.where((e) => e.isOpen).length;
  int get openSosCount => entries.where((e) => e.isSos && e.isOpen).length;
  int get pendingCount => entries.where((e) => e.pendingSync).length;

  /// Latest reported crowd level per zone, for the Live Zone Status Board.
  Map<String, CrowdLevel> zoneSummary() {
    final map = <String, CrowdLevel>{};
    // Entries are sorted newest-first, so the first hit per zone wins.
    for (final e in entries) {
      if (e.crowd != null && !map.containsKey(e.zone)) {
        map[e.zone] = e.crowd!;
      }
    }
    return map;
  }

  List<OpsIncident> pendingEntries() =>
      entries.where((e) => e.pendingSync).toList();

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_prefsKey);
    if (raw == null || raw.isEmpty) return;
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      entries
        ..clear()
        ..addAll(
          list
              .whereType<Map<String, dynamic>>()
              .map(OpsIncident.fromJson)
              .whereType<OpsIncident>(),
        );
      _sort();
    } catch (_) {
      // Ignore corrupt cache.
    }
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = jsonEncode(entries.map((e) => e.toJson()).toList());
    await prefs.setString(_prefsKey, raw);
  }

  void _sort() {
    entries.sort((a, b) => b.atMs.compareTo(a.atMs));
    if (entries.length > _maxEntries) {
      entries.removeRange(_maxEntries, entries.length);
    }
  }

  Future<void> upsert(OpsIncident incident) async {
    final idx = entries.indexWhere((e) => e.id == incident.id);
    if (idx >= 0) {
      entries[idx] = incident;
    } else {
      entries.add(incident);
    }
    _sort();
    await _save();
  }

  Future<OpsIncident?> updateStatus(
    String id,
    IncidentStatus status,
    String byName,
  ) async {
    final idx = entries.indexWhere((e) => e.id == id);
    if (idx < 0) return null;
    final next = entries[idx].copyWith(
      status: status,
      updatedBy: byName,
      updatedAtMs: DateTime.now().millisecondsSinceEpoch,
    );
    entries[idx] = next;
    _sort();
    await _save();
    return next;
  }

  Future<void> clearResolved() async {
    entries.removeWhere((e) => e.status == IncidentStatus.resolved);
    await _save();
  }

  /// Exportable plain-text/CSV-friendly log for debriefs & reporting.
  String exportText() {
    if (entries.isEmpty) return 'No incidents recorded.';
    final buf = StringBuffer(
      'Time,Kind,Status,Delivery,Role,Zone,Crowd,DIGIPIN,By,Message,Coords\n',
    );
    for (final e in entries) {
      final coords = (e.lat != null && e.lng != null)
          ? '${e.lat!.toStringAsFixed(5)},${e.lng!.toStringAsFixed(5)}'
          : '';
      buf.writeln(
        '${e.formattedTime()},${e.kind.name.toUpperCase()},'
        '${e.status.name.toUpperCase()},${e.pendingSync ? 'QUEUED' : 'SENT'},'
        '${e.role.label},"${e.zone}",${e.crowd?.label ?? ''},'
        '"${e.digipin ?? ''}","${e.byName}","${e.message}","$coords"',
      );
    }
    return buf.toString();
  }
}

/// Tactile mode picker shown on HomeScreen. Tapping the active card returns to Core.
class EcosystemPicker extends StatelessWidget {
  const EcosystemPicker({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Ecosystem?>(
      valueListenable: Ecosystem.current,
      builder: (context, chosen, _) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Text(
                  'MODE',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.9,
                    color: AppColors.muted,
                  ),
                ),
                const Spacer(),
                if (chosen != null)
                  TactilePress(
                    onTap: () => Ecosystem.choose(null),
                    child: const Text(
                      'Back to Core',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppColors.green,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                for (var i = 0; i < Ecosystem.values.length; i++) ...[
                  if (i > 0) const SizedBox(width: 8),
                  Expanded(
                    child: EcoCard(
                      title: Ecosystem.values[i].title,
                      subtitle: Ecosystem.values[i].who,
                      icon: Ecosystem.values[i].icon,
                      badge: 'FULL',
                      selected: Ecosystem.values[i] == chosen,
                      onTap: () => Ecosystem.choose(
                        Ecosystem.values[i] == chosen
                            ? null
                            : Ecosystem.values[i],
                      ),
                    ),
                  ),
                ],
              ],
            ),
            if (chosen == Ecosystem.ops) ...[
              const SizedBox(height: 8),
              ValueListenableBuilder<OpsRole>(
                valueListenable: Ecosystem.opsRole,
                builder: (context, role, _) =>
                    ValueListenableBuilder<String>(
                  valueListenable: Ecosystem.opsZone,
                  builder: (context, zone, _) =>
                      ValueListenableBuilder<CrowdLevel>(
                    valueListenable: Ecosystem.opsCrowd,
                    builder: (context, crowd, _) => TactilePress(
                      onTap: () => showOpsCheckInSheet(
                        context,
                        onBroadcast: (_, __, ___) {},
                        broadcastLabel: 'Save role & zone',
                      ),
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 9,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: const Color(0xFFECE9E1)),
                        ),
                        child: Row(
                          children: [
                            Icon(role.icon, size: 17, color: AppColors.green),
                            const SizedBox(width: 7),
                            Text(
                              role.label,
                              style: const TextStyle(
                                color: AppColors.ink,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const Text(
                              ' · ',
                              style: TextStyle(color: AppColors.muted),
                            ),
                            Expanded(
                              child: Text(
                                zone,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: AppColors.muted,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: crowd.bg,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                'Crowd: ${crowd.label}',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: crowd.fg,
                                ),
                              ),
                            ),
                            const SizedBox(width: 4),
                            const Icon(
                              Icons.tune_rounded,
                              size: 16,
                              color: AppColors.muted,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
            if (chosen == Ecosystem.ride) ...[
              const SizedBox(height: 8),
              ValueListenableBuilder<RideKind>(
                valueListenable: RideKind.current,
                builder: (context, kind, _) => TactilePress(
                  onTap: () => showRideKindSheet(context),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 9,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0xFFECE9E1)),
                    ),
                    child: Row(
                      children: [
                        Icon(kind.icon, size: 17, color: AppColors.green),
                        const SizedBox(width: 7),
                        Text(
                          kind.label,
                          style: const TextStyle(
                            color: AppColors.ink,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const Text(
                          ' · ',
                          style: TextStyle(color: AppColors.muted),
                        ),
                        Expanded(
                          child: Text(
                            kind.hint,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppColors.muted,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const Icon(
                          Icons.tune_rounded,
                          size: 16,
                          color: AppColors.muted,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Tactile one-tap messages for the chosen ecosystem, shown inside a room.
class QuickCalls extends StatelessWidget {
  const QuickCalls({super.key, required this.onSend});

  final ValueChanged<String> onSend;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Ecosystem?>(
      valueListenable: Ecosystem.current,
      builder: (context, e, _) {
        if (e == null) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: SizedBox(
            height: 36,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: e.calls.length,
              separatorBuilder: (_, __) => const SizedBox(width: 7),
              itemBuilder: (context, i) {
                final call = e.calls[i];
                final urgent = call.toLowerCase().contains('medical') ||
                    call.toLowerCase().contains('backup') ||
                    call.toLowerCase().contains('help');
                return TactilePress(
                  onTap: () => onSend(call),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: urgent
                          ? const Color(0xFFFDE4DB)
                          : AppColors.amberSoft,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: (urgent
                                ? AppColors.orangeDark
                                : AppColors.amberInk)
                            .withValues(alpha: 0.2),
                      ),
                    ),
                    child: Center(
                      child: Text(
                        call,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: urgent
                              ? AppColors.orangeDark
                              : AppColors.amberInk,
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }
}

/// Compact Operations control strip shown inside TalkScreen when Ops mode is active.
class OpsControlStrip extends StatelessWidget {
  const OpsControlStrip({
    super.key,
    required this.role,
    required this.zone,
    required this.crowd,
    required this.openCount,
    required this.hasSos,
    required this.onOpenCheckIn,
    required this.onOpenLog,
    required this.onSos,
  });

  final OpsRole role;
  final String zone;
  final CrowdLevel crowd;
  final int openCount;
  final bool hasSos;
  final VoidCallback onOpenCheckIn;
  final VoidCallback onOpenLog;
  final VoidCallback onSos;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Expanded(
            child: TactilePress(
              onTap: onOpenCheckIn,
              child: Container(
                height: 36,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  color: crowd.bg,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: crowd.fg.withValues(alpha: 0.25)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(role.icon, size: 15, color: crowd.fg),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        '${role.label} · $zone',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: crowd.fg,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 6),
          TactilePress(
            onTap: onOpenLog,
            child: Container(
              height: 36,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                color: hasSos ? const Color(0xFFFDE4DB) : AppColors.sand,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: hasSos
                      ? AppColors.orange.withValues(alpha: 0.5)
                      : const Color(0xFFE3DED2),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (openCount > 0) ...[
                    PulseOrb(
                      color: hasSos ? AppColors.orange : AppColors.green,
                      size: 6,
                    ),
                    const SizedBox(width: 2),
                  ] else
                    const Icon(
                      Icons.assignment_outlined,
                      size: 15,
                      color: AppColors.ink,
                    ),
                  const SizedBox(width: 4),
                  Text(
                    openCount > 0 ? 'Log ($openCount)' : 'Log',
                    style: TextStyle(
                      color: hasSos ? AppColors.orangeDark : AppColors.ink,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 6),
          HoldSosButton(onTrigger: onSos),
        ],
      ),
    );
  }
}

/// Interactive bottom sheet to set your Role, Zone/Ghat, and Crowd density.
Future<void> showOpsCheckInSheet(
  BuildContext context, {
  required void Function(OpsRole role, String zone, CrowdLevel crowd) onBroadcast,
  String broadcastLabel = 'Broadcast check-in',
}) async {
  var selectedRole = Ecosystem.opsRole.value;
  var selectedCrowd = Ecosystem.opsCrowd.value;
  final zoneCtrl = TextEditingController(text: Ecosystem.opsZone.value);

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.cream,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setSheet) => Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          14,
          20,
          MediaQuery.of(ctx).viewInsets.bottom +
              MediaQuery.of(ctx).padding.bottom +
              20,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFD6D0C4),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'Sector Check-In',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: AppColors.ink,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Set your role, current ghat or sector, and crowd flow.',
                style: TextStyle(fontSize: 13, color: AppColors.muted),
              ),
              const SizedBox(height: 16),
              const Text(
                'YOUR ROLE',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.8,
                  color: AppColors.muted,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final r in OpsRole.values)
                    TactilePress(
                      onTap: () => setSheet(() => selectedRole = r),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 160),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: r == selectedRole
                              ? AppColors.green
                              : AppColors.sand,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              r.icon,
                              size: 16,
                              color: r == selectedRole
                                  ? Colors.white
                                  : AppColors.green,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              r.label,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                                color: r == selectedRole
                                    ? Colors.white
                                    : AppColors.ink,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              const Text(
                'ZONE / GHAT',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.8,
                  color: AppColors.muted,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final z in kDefaultOpsZones)
                    TactilePress(
                      onTap: () => setSheet(() => zoneCtrl.text = z),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: zoneCtrl.text.trim() == z
                              ? AppColors.greenSoft
                              : Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: zoneCtrl.text.trim() == z
                                ? AppColors.green
                                : const Color(0xFFECE9E1),
                          ),
                        ),
                        child: Text(
                          z,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: zoneCtrl.text.trim() == z
                                ? AppColors.green
                                : AppColors.ink,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: zoneCtrl,
                decoration: InputDecoration(
                  hintText: 'Or type custom sector / gate',
                  filled: true,
                  fillColor: Colors.white,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(color: Color(0xFFECE9E1)),
                  ),
                ),
                onChanged: (_) => setSheet(() {}),
              ),
              const SizedBox(height: 16),
              const Text(
                'CROWD LEVEL',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.8,
                  color: AppColors.muted,
                ),
              ),
              const SizedBox(height: 8),
              LiquidSegmentBar(
                labels: [for (final c in CrowdLevel.values) '${c.label} · ${c.hint}'],
                selected: CrowdLevel.values.indexOf(selectedCrowd),
                onSelected: (i) =>
                    setSheet(() => selectedCrowd = CrowdLevel.values[i]),
                activeColor: selectedCrowd.bg,
                activeTextColor: selectedCrowd.fg,
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.green,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  onPressed: () async {
                    final z = zoneCtrl.text.trim().isEmpty
                        ? 'Sector'
                        : zoneCtrl.text.trim();
                    await Ecosystem.setRole(selectedRole);
                    await Ecosystem.setCheckIn(zone: z, crowd: selectedCrowd);
                    onBroadcast(selectedRole, z, selectedCrowd);
                    if (ctx.mounted) Navigator.of(ctx).pop();
                  },
                  child: Text(
                    broadcastLabel,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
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
  zoneCtrl.dispose();
}

/// Interactive bottom sheet to broadcast a Lost Person card with offline DIGIPIN.
Future<void> showLostPersonSheet(
  BuildContext context, {
  required String defaultZone,
  required void Function(String nameAge, String clothing, String zone) onSend,
}) async {
  final nameCtrl = TextEditingController();
  final clothCtrl = TextEditingController();
  final zoneCtrl = TextEditingController(text: defaultZone);

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.cream,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (ctx) => Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        14,
        20,
        MediaQuery.of(ctx).viewInsets.bottom +
            MediaQuery.of(ctx).padding.bottom +
            20,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFD6D0C4),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              'Lost Person Alert',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: AppColors.orangeDark,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Sends to every volunteer with your current DIGIPIN. Closes for everyone when marked Found.',
              style: TextStyle(fontSize: 13, color: AppColors.muted),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: nameCtrl,
              decoration: InputDecoration(
                labelText: 'Name & approximate age',
                hintText: 'e.g. Boy, ~7 yrs (or Lakshmi, 68)',
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: clothCtrl,
              decoration: InputDecoration(
                labelText: 'Clothing / identifying details',
                hintText: 'e.g. Yellow shirt, blue cap, spectacles',
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: zoneCtrl,
              decoration: InputDecoration(
                labelText: 'Last seen zone / ghat',
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                icon: const Icon(Icons.campaign_rounded),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.orange,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                onPressed: () {
                  final n = nameCtrl.text.trim().isEmpty
                      ? 'Missing person'
                      : nameCtrl.text.trim();
                  final c = clothCtrl.text.trim();
                  final z = zoneCtrl.text.trim().isEmpty
                      ? defaultZone
                      : zoneCtrl.text.trim();
                  onSend(n, c, z);
                  Navigator.of(ctx).pop();
                },
                label: const Text(
                  'Alert All Volunteers',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
  nameCtrl.dispose();
  clothCtrl.dispose();
  zoneCtrl.dispose();
}

/// Interactive live incident log sheet with Zone Status Board, Lost Person,
/// filtering, Ack/Resolve/Found, SMS fallback, and CSV export.
Future<void> showOpsIncidentSheet(
  BuildContext context, {
  required OpsLogStore store,
  required ValueChanged<OpsIncident> onAck,
  required ValueChanged<OpsIncident> onResolve,
  required VoidCallback onClearResolved,
  VoidCallback? onNewLostPerson,
}) async {
  var filter = 0; // 0 All, 1 Open, 2 SOS/Lost
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.cream,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setSheet) {
        final zones = store.zoneSummary();
        final items = store.entries.where((e) {
          if (filter == 1) return e.isOpen;
          if (filter == 2) return e.isSos || e.isLost;
          return true;
        }).toList();

        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.68,
          minChildSize: 0.4,
          maxChildSize: 0.92,
          builder: (ctx, scroll) => Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
                child: Column(
                  children: [
                    Container(
                      width: 38,
                      height: 4,
                      decoration: BoxDecoration(
                        color: const Color(0xFFD6D0C4),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Live Incident Log',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                              color: AppColors.ink,
                            ),
                          ),
                        ),
                        if (onNewLostPerson != null)
                          TextButton.icon(
                            onPressed: () {
                              Navigator.of(ctx).pop();
                              onNewLostPerson();
                            },
                            icon: const Icon(Icons.person_search_rounded, size: 16),
                            label: const Text('Lost', style: TextStyle(fontWeight: FontWeight.w800)),
                            style: TextButton.styleFrom(
                              foregroundColor: AppColors.orangeDark,
                              visualDensity: VisualDensity.compact,
                            ),
                          ),
                        IconButton(
                          tooltip: 'Copy CSV log',
                          icon: const Icon(Icons.copy_all_rounded,
                              color: AppColors.green),
                          onPressed: () {
                            Clipboard.setData(
                              ClipboardData(text: store.exportText()),
                            );
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Incident log copied as CSV.'),
                              ),
                            );
                          },
                        ),
                        if (store.entries.any(
                            (e) => e.status == IncidentStatus.resolved))
                          IconButton(
                            tooltip: 'Clear resolved',
                            icon: const Icon(Icons.cleaning_services_outlined,
                                color: AppColors.muted),
                            onPressed: () {
                              onClearResolved();
                              setSheet(() {});
                            },
                          ),
                      ],
                    ),
                    if (zones.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      SizedBox(
                        height: 28,
                        child: ListView(
                          scrollDirection: Axis.horizontal,
                          children: [
                            for (final entry in zones.entries)
                              Container(
                                margin: const EdgeInsets.only(right: 6),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: entry.value.bg,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: entry.value.fg.withValues(alpha: 0.25),
                                  ),
                                ),
                                child: Text(
                                  '${entry.key} · ${entry.value.label}',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    color: entry.value.fg,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    LiquidSegmentBar(
                      labels: [
                        'All (${store.entries.length})',
                        'Open (${store.openCount})',
                        'SOS/Lost (${store.entries.where((e) => e.isSos || e.isLost).length})',
                      ],
                      selected: filter,
                      onSelected: (i) => setSheet(() => filter = i),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: items.isEmpty
                    ? const Center(
                        child: Text(
                          'No entries yet.\nQuick calls, check-ins, and SOS appear here.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: AppColors.muted,
                            fontSize: 13.5,
                            height: 1.5,
                          ),
                        ),
                      )
                    : ListView.separated(
                        controller: scroll,
                        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                        itemCount: items.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemBuilder: (context, i) {
                          final e = items[i];
                          final bg = e.isSos && e.isOpen
                              ? const Color(0xFFFDE4DB)
                              : e.status == IncidentStatus.resolved
                                  ? AppColors.sand
                                  : Colors.white;
                          final accent = e.isSos
                              ? AppColors.orangeDark
                              : e.status == IncidentStatus.resolved
                                  ? AppColors.muted
                                  : AppColors.green;
                          return Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: bg,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: accent.withValues(
                                  alpha: e.isSos && e.isOpen ? 0.45 : 0.16,
                                ),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Icon(
                                      e.isSos
                                          ? Icons.emergency_rounded
                                          : e.kind == IncidentKind.checkin
                                              ? Icons.location_on_outlined
                                              : Icons.campaign_outlined,
                                      size: 16,
                                      color: accent,
                                    ),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        '${e.byName} · ${e.role.label} · ${e.zone}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w800,
                                          color: AppColors.ink,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      e.formattedTime(),
                                      style: const TextStyle(
                                        fontSize: 11,
                                        color: AppColors.muted,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 5),
                                Text(
                                  e.message,
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: e.isSos
                                        ? AppColors.orangeDark
                                        : AppColors.ink,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: accent.withValues(alpha: 0.12),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        e.pendingSync
                                            ? 'QUEUED'
                                            : e.status == IncidentStatus.open
                                                ? 'OPEN'
                                                : e.status == IncidentStatus.acked
                                                    ? 'ACK · ${e.updatedBy ?? ''}'
                                                    : e.isLost
                                                        ? 'FOUND'
                                                        : 'RESOLVED',
                                        style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w900,
                                          color: e.pendingSync
                                              ? AppColors.amberInk
                                              : accent,
                                        ),
                                      ),
                                    ),
                                    if (e.digipin != null) ...[
                                      const SizedBox(width: 6),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 7,
                                          vertical: 3,
                                        ),
                                        decoration: BoxDecoration(
                                          color: AppColors.sand,
                                          borderRadius:
                                              BorderRadius.circular(8),
                                        ),
                                        child: Text(
                                          e.digipin!,
                                          style: const TextStyle(
                                            fontSize: 9.5,
                                            fontWeight: FontWeight.w800,
                                            color: AppColors.ink,
                                          ),
                                        ),
                                      ),
                                    ],
                                    if (e.crowd != null) ...[
                                      const SizedBox(width: 6),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 3,
                                        ),
                                        decoration: BoxDecoration(
                                          color: e.crowd!.bg,
                                          borderRadius:
                                              BorderRadius.circular(8),
                                        ),
                                        child: Text(
                                          'Crowd: ${e.crowd!.label}',
                                          style: TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.w800,
                                            color: e.crowd!.fg,
                                          ),
                                        ),
                                      ),
                                    ],
                                    const Spacer(),
                                    IconButton(
                                      tooltip: 'Copy SMS fallback',
                                      visualDensity: VisualDensity.compact,
                                      icon: const Icon(
                                        Icons.sms_outlined,
                                        size: 16,
                                        color: AppColors.muted,
                                      ),
                                      onPressed: () {
                                        Clipboard.setData(
                                          ClipboardData(text: e.smsText()),
                                        );
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(
                                          const SnackBar(
                                            content: Text(
                                              'SMS alert text with DIGIPIN copied.',
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                                    if (e.status == IncidentStatus.open)
                                      TextButton(
                                        onPressed: () {
                                          onAck(e);
                                          setSheet(() {});
                                        },
                                        style: TextButton.styleFrom(
                                          visualDensity: VisualDensity.compact,
                                          foregroundColor: AppColors.green,
                                        ),
                                        child: const Text(
                                          'Ack',
                                          style: TextStyle(
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ),
                                    if (e.status != IncidentStatus.resolved)
                                      TextButton(
                                        onPressed: () {
                                          onResolve(e);
                                          setSheet(() {});
                                        },
                                        style: TextButton.styleFrom(
                                          visualDensity: VisualDensity.compact,
                                          foregroundColor: AppColors.orangeDark,
                                        ),
                                        child: Text(
                                          e.isLost ? 'Found' : 'Resolve',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        );
      },
    ),
  );
}
