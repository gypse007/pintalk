import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart' hide ConnectionState;
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:livekit_client/livekit_client.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'call_session.dart';
import 'digipin.dart';
import 'digipin_ui.dart';
import 'ecosystem.dart';
import 'in_app_routing.dart';
import 'backend.dart';
import 'geofence.dart';
import 'meetup.dart';
import 'privacy.dart';
import 'privacy_screen.dart';
import 'push.dart';
import 'ride.dart';
import 'theme.dart';
import 'ui/tactile.dart';

/// One shared position (mine or my partner's).
class Fix {
  Fix(this.lat, this.lng, this.accuracy, this.at);

  final double lat;
  final double lng;
  final double accuracy;
  final DateTime at;

  LatLng get point => LatLng(lat, lng);
}

/// The main screen: map + hold-to-talk + live distance, all in one place.
class TalkScreen extends StatefulWidget {
  const TalkScreen({
    super.key,
    this.url = '',
    this.token = '',
    this.tokenProvider,
    this.partnerLabel,
    this.connectionId,
    this.ringOnStart = false,
    this.openedFrom = 'tap',
    this.hostedInBackground = false,
  });

  /// True when mounted inside the persistent root CallHost so pressing Back
  /// minimizes the call into the background instead of popping/disconnecting.
  final bool hostedInBackground;

  /// Rooms that already have a screen open, so a second one is never stacked
  /// (two screens with the same user kick each other off the server).
  static final Set<String> _openRooms = <String>{};

  /// The newest screen. Only it may drive the mic service and the island, so
  /// a screen that is closing cannot switch them off under a newer one.
  static Object? _owner;

  /// Opens a room. When [connectionId] is provided, mounts inside [CallSessionHub]
  /// so pressing Back keeps the call alive in the background.
  static void open(
    NavigatorState nav, {
    required String connectionId,
    String? label,
    String from = 'tap',
  }) {
    Push.clearMissedFor(connectionId);
    CallSessionHub.open(
      connectionId: connectionId,
      label: label,
      from: from,
    );
  }

  /// How the room was opened, for the log: tap, accept or notification.
  final String openedFrom;

  /// The connection this call belongs to (used to ring the other person).
  final String? connectionId;

  /// True when you start the call: the other person's phone rings.
  final bool ringOnStart;

  /// Fixed address and token (manual test mode).
  final String url;
  final String token;

  /// When set, a fresh token is requested from the server on every connect.
  final Future<RoomAccess> Function()? tokenProvider;
  final String? partnerLabel;

  @override
  State<TalkScreen> createState() => _TalkScreenState();
}

class _TalkScreenState extends State<TalkScreen> with WidgetsBindingObserver {
  static const MethodChannel _native = MethodChannel('pintalk/native');
  late Room _room;
  EventsListener<RoomEvent>? _events;
  StreamSubscription<Position>? _posSub;
  Timer? _beat;
  Timer? _tick;
  Timer? _watchdog;
  final MapController _map = MapController();

  Fix? _me;
  MeetPoint? _meet;
  bool _islandOn = false;
  String _islandAlert = '';
  DateTime? _islandAlertAt;
  String? _pendingOpen;
  List<Map<String, Object>> _people = <Map<String, Object>>[];
  List<Map<String, Object>> _circles = <Map<String, Object>>[];
  final List<StreamSubscription<Object?>> _roomSubs =
      <StreamSubscription<Object?>>[];
  final ArrivalTracker _nearPerson = ArrivalTracker();
  final ArrivalTracker _nearMeet = ArrivalTracker(near: 60, far: 120);
  late final OpsLogStore _opsLog;
  late final GeofenceStore _geofences;
  final GeofenceEngine _geoEngine = GeofenceEngine();
  final RideTracker _ride = RideTracker();
  final Set<String> _mutedIds = <String>{};
  String? _soloId;
  bool _sheetExpanded = false;
  ({String id, String label, LatLng point})? _navTarget;
  InAppRoute? _activeRoute;
  bool _routing = false;
  RouteMode _routeMode = RouteMode.driving;
  List<LatLng> _navWaypoints = const [];
  OpsIncident? _latestOpsBanner;
  DateTime? _latestOpsBannerAt;
  final Map<String, Fix> _others = <String, Fix>{};
  String _status = 'Starting...';
  String? _connError;
  String? _locError;
  bool _talking = false;
  bool _mapReady = false;
  bool _fitDone = false;
  bool _follow = true;
  DateTime? _ringStartedAt;
  bool _answered = false;
  String? _declinedText;
  StreamSubscription<String>? _declineSub;
  late bool _shareLoc;
  late final bool _isGroup;
  String _groupName = '';
  int _groupTotal = 0;
  DateTime? _shareStartedAt;
  bool _handsFree = false;
  DateTime _lastVoiceAt = DateTime.now();
  DateTime _downAt = DateTime.now();
  bool _wasTalking = false;
  bool _micService = false;
  String _brand = '';
  String? _lastFitError;
  bool _sharingLocation = false;
  bool _leaving = false;
  bool _cockpitOpen = false;
  bool _sosOverlayOpen = false;
  bool _connecting = false;
  bool _connectedOnce = false;
  bool _giveUp = false;

  int _fixCount = 0;
  int _sentCount = 0;
  int _sendFails = 0;
  int _reconnects = 0;
  int _streamRestarts = 0;
  DateTime? _lastFixAt;
  DateTime? _lastSentAt;
  AppLifecycleState _life = AppLifecycleState.resumed;
  final List<String> _log = <String>[];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final rid = widget.connectionId;
    if (rid != null) TalkScreen._openRooms.add(rid);
    _isGroup = rid != null && Backend.isCircleRoom(rid);
    _groupName = widget.partnerLabel ?? 'Circle';
    _opsLog = OpsLogStore(rid ?? 'manual');
    _opsLog.load().then((_) {
      if (mounted) _refresh();
    });
    _geofences = GeofenceStore(rid ?? 'manual');
    _geofences.load().then((_) {
      if (mounted) _refresh();
    });
    _shareLoc = Privacy.canShare(rid);
    if (_isGroup) _loadGroup(rid!);
    _wireRoom();
    TalkScreen._owner = this;
    _native.setMethodCallHandler((call) async {
      if (call.method == 'toggleTalk' && !_handsFree) await _talk(!_talking);
      if (call.method == 'island') await _onIsland(call.arguments as Map);
      return null;
    });
    if (rid != null) _startIsland();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      _voiceWatch();
      _syncCallHub();
      _refresh();
      _pushIsland();
    });
    _watchdog = Timer.periodic(const Duration(seconds: 10), (_) => _watch());
    _declineSub = Push.declined.listen((id) {
      if (id == widget.connectionId) {
        _declinedText = '${widget.partnerLabel ?? 'Your friend'} declined';
        _ringStartedAt = null;
        _refresh();
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  Future<void> _loadGroup(String roomId) async {
    try {
      final snap = await FirebaseFirestore.instance
          .collection('circles')
          .doc(roomId.substring(2))
          .get();
      final d = snap.data();
      if (d != null) {
        _groupName = (d['name'] as String?) ?? _groupName;
        _groupTotal = (d['members'] as List).length;
        _refresh();
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _leaving = true;
    final openId = widget.connectionId;
    if (openId != null) {
      TalkScreen._openRooms.remove(openId);
      CallSessionHub.clearIfMatches(openId);
    }
    _declineSub?.cancel();
    final id = widget.connectionId;
    if (id != null && _ringStartedAt != null && !_answered) {
      // You hung up before they answered: stop their phone ringing.
      Backend.ring(id, 'cancel');
    }
    WidgetsBinding.instance.removeObserver(this);
    _tick?.cancel();
    _beat?.cancel();
    _watchdog?.cancel();
    _posSub?.cancel();
    _events?.dispose();
    _room.removeListener(_refresh);
    _disposeRoom(_room);
    for (final s in _roomSubs) {
      s.cancel();
    }
    if (identical(TalkScreen._owner, this)) {
      TalkScreen._owner = null;
      _native.setMethodCallHandler(null);
      _native.invokeMethod<void>('islandHide').catchError((Object _) {});
      _native.invokeMethod<void>('stopMic').catchError((Object _) {});
    }
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _life = state;
    _note('App is ${state.name}');
    if (state == AppLifecycleState.resumed) {
      _sendFix();
      _watch();
      _autoFit();
      _openPending();
    }
    _pushIsland();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  void _syncCallHub() {
    final rid = widget.connectionId;
    if (rid == null || _leaving) return;
    String? speaker;
    for (final p in _room.remoteParticipants.values) {
      if (p.isSpeaking) {
        speaker = p.name.isNotEmpty ? p.name : p.identity;
        break;
      }
    }
    final nextLabel = _isGroup ? _groupName : (widget.partnerLabel ?? 'Room');
    final nextSolo = _soloId == null ? null : _nameOf(_soloId!);
    final prev = CallSessionHub.active.value;
    if (prev != null &&
        prev.connectionId == rid &&
        prev.label == nextLabel &&
        prev.isGroup == _isGroup &&
        prev.talking == _talking &&
        prev.mutedCount == _mutedIds.length &&
        prev.speakerName == speaker &&
        prev.soloName == nextSolo) {
      return;
    }
    CallSessionHub.active.value = CallSessionInfo(
      connectionId: rid,
      label: nextLabel,
      isGroup: _isGroup,
      talking: _talking,
      mutedCount: _mutedIds.length,
      speakerName: speaker,
      soloName: nextSolo,
      onResume: CallSessionHub.resume,
      onToggleTalk: () {
        if (!_handsFree) _talk(!_talking);
      },
      onEnd: () => CallSessionHub.endCurrent(),
    );
  }

  void _toggleMuteMember(String identity) {
    if (_soloId == identity) _soloId = null;
    if (_mutedIds.contains(identity)) {
      _mutedIds.remove(identity);
    } else {
      _mutedIds.add(identity);
    }
    _applyAudioMix();
    _syncCallHub();
    _refresh();
  }

  void _toggleSoloMember(String identity) {
    _soloId = _soloId == identity ? null : identity;
    if (_soloId != null) {
      _mutedIds.remove(_soloId);
    }
    _applyAudioMix();
    _syncCallHub();
    _refresh();
  }

  void _clearSolo() {
    _soloId = null;
    _applyAudioMix();
    _syncCallHub();
    _refresh();
  }

  void _applyAudioMix() {
    for (final p in _room.remoteParticipants.values) {
      final muted = _soloId != null
          ? p.identity != _soloId
          : _mutedIds.contains(p.identity);
      for (final pub in p.audioTrackPublications) {
        try {
          if (muted) {
            pub.unsubscribe();
          } else {
            pub.subscribe();
          }
        } catch (_) {
          // Fallback: ignore if track state is transitioning.
        }
      }
    }
  }

  String _two(int n) => n.toString().padLeft(2, '0');

  void _note(String message) {
    final t = DateTime.now();
    _log.add('${_two(t.hour)}:${_two(t.minute)}:${_two(t.second)}  $message');
    if (_log.length > 120) _log.removeAt(0);
  }

  Future<void> _disposeRoom(Room room) async {
    try {
      await room.disconnect();
    } catch (_) {}
    try {
      await room.dispose();
    } catch (_) {}
  }

  // ---------------------------------------------------------------- start

  String _waitingText() {
    final who = _isGroup ? 'the circle' : (widget.partnerLabel ?? 'your friend');
    if (_declinedText != null) return _declinedText!;
    final started = _ringStartedAt;
    if (started == null) return _isGroup ? 'no one else is here yet' : '$who is not in the room';
    final secs = DateTime.now().difference(started).inSeconds;
    return secs < 30 ? 'Ringing $who...' : '$who did not answer';
  }

  Future<void> _start() async {
    _note('Opened by ${widget.openedFrom}');
    // 1. Connect voice FIRST so talking works immediately without being
    //    blocked by location disclosure or Android settings screens.
    try {
      if (!await Permission.microphone.isGranted) {
        await Permission.microphone.request();
      }
    } catch (e) {
      _note('Mic permission error: $e');
    }
    _syncCallHub();
    await _connect();
    await _startMic();
    if (widget.ringOnStart &&
        widget.connectionId != null &&
        _room.connectionState == ConnectionState.connected) {
      await _ring();
    }

    // 2. Then handle location disclosure, permissions & GPS stream.
    final prefs = await SharedPreferences.getInstance();
    var agreed = prefs.getBool('loc_disclosure_ok') ?? false;
    if (!agreed && mounted) {
      try {
        agreed = await _showDisclosure();
        if (agreed) await prefs.setBool('loc_disclosure_ok', true);
      } catch (e) {
        _note('Disclosure skipped due to UI error: $e');
      }
    }
    var locationOk = false;
    if (agreed) {
      try {
        locationOk = await _askPermissions(prefs);
      } catch (e) {
        _note('Permission prompt error: $e');
      }
      if (locationOk && _shareLoc) {
        await _startLocation();
      }
      try {
        await _askBackgroundRun(prefs);
      } catch (e) {
        _note('Background prompt error: $e');
      }
    } else if (!locationOk) {
      _status = _room.connectionState == ConnectionState.connected
          ? 'Connected. Location sharing is off.'
          : _status;
      _refresh();
    }
  }

  /// Rings the other person (or the circle). Never rings someone who is
  /// already in the room. Pressing again while it rings hangs up.
  Future<void> _ring() async {
    final id = widget.connectionId;
    if (id == null) return;
    if (_ringStartedAt != null && !_answered) {
      _note('Ring cancelled');
      _ringStartedAt = null;
      Backend.ring(id, 'cancel');
      _refresh();
      return;
    }
    if (_room.connectionState != ConnectionState.connected) {
      _snack('Not connected yet. Try again in a moment.');
      return;
    }
    if (!_isGroup && _room.remoteParticipants.isNotEmpty) {
      _note('Not ringing: already in the room');
      return;
    }
    _declinedText = null;
    _answered = false;
    _ringStartedAt = DateTime.now();
    _note('Ringing');
    _refresh();
    final result = await Backend.ring(id, 'call');
    _note('Ring result: $result');
    if (result['sent'] == 0) {
      _ringStartedAt = null;
      final reason = '${result['reason']}';
      _snack(reason == 'throttled'
          ? 'You rang a moment ago. Wait a few seconds.'
          : (reason == 'no-device'
              ? '${widget.partnerLabel ?? 'They'} cannot be rung yet: the app is not set up on their phone.'
              : 'Could not ring. Try again.'));
      _refresh();
    }
  }

  void _snack(String text) {
    if (!mounted) return;
    _flash(text);
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(text)));
  }

  /// Starts the microphone service so you can talk with the screen off.
  Future<void> _startMic() async {
    try {
      _brand =
          ((await _native.invokeMethod<String>('manufacturer')) ?? '').toLowerCase();
    } catch (_) {}
    try {
      await _native.invokeMethod<void>('startMic');
      _micService = true;
      _note('Lock-screen talk is on');
    } catch (e) {
      _note('Lock-screen talk could not start: $e');
    }
  }

  /// Plain-words disclosure shown BEFORE the phone's own permission prompt.
  Future<bool> _showDisclosure() async {
    if (!mounted) return false;
    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: const Text('Use your location to find your person'),
        content: const Text(
          'PinTalk collects your location even when the app is closed or '
          'not in use, so the person in this room can see where you are '
          'while you talk. A notification with a Talk button stays on so you can '
          'speak with the screen off.\n\n'
          'Only people in this room see it. Sharing stops when you leave. '
          'It is not used for ads.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Not now'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.orange),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Continue'),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  Future<bool> _askPermissions(SharedPreferences prefs) async {
    var loc = await Permission.location.status;
    if (!loc.isGranted) loc = await Permission.location.request();
    if (loc.isGranted &&
        !await Permission.locationAlways.isGranted &&
        prefs.getBool('asked_always') != true) {
      // On Android 11+ this opens the phone's settings page:
      // choose "Allow all the time". Asked only once.
      await prefs.setBool('asked_always', true);
      await Permission.locationAlways.request();
    }
    if (!await Permission.microphone.isGranted) {
      await Permission.microphone.request();
    }
    if (!await Permission.notification.isGranted) {
      await Permission.notification.request();
    }
    return loc.isGranted;
  }

  /// Asks the phone to let the app keep running when the screen is off.
  Future<void> _askBackgroundRun(SharedPreferences prefs) async {
    if (!mounted) return;
    if (prefs.getBool('asked_battery') == true) return;
    try {
      if (await Permission.ignoreBatteryOptimizations.isGranted) return;
    } catch (_) {
      return;
    }
    if (!mounted) return;
    await prefs.setBool('asked_battery', true);
    final go = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: const Text('Keep sharing when your screen is off'),
        content: const Text(
          'Next, your phone will ask if PinTalk may run in the background. '
          'Choose Allow. Without it, many phones stop sharing your location '
          'a few minutes after the screen turns off.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Skip'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.orange),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Continue'),
          ),
        ],
      ),
    );
    if (go == true) {
      try {
        await Permission.ignoreBatteryOptimizations.request();
      } catch (_) {}
    }
    try {
      _brand = _brand.isNotEmpty
          ? _brand
          : ((await _native.invokeMethod<String>('manufacturer')) ?? '')
              .toLowerCase();
    } catch (_) {}
    if (go == true && _brand.isNotEmpty && _brand != 'google') {
      await _showBatteryGuide();
    }
  }

  String _brandName() {
    if (_brand.isEmpty) return 'your phone';
    return _brand[0].toUpperCase() + _brand.substring(1);
  }

  String _batterySteps() {
    bool has(List<String> names) => names.any(_brand.contains);
    if (has(['huawei', 'honor'])) {
      return '1. Open Settings > Apps > App launch.\n'
          '2. Find PinTalk and switch OFF "Manage automatically".\n'
          '3. In the box, turn ON Auto-launch, Secondary launch and Run in background.';
    }
    if (has(['xiaomi', 'redmi', 'poco'])) {
      return '1. Open App settings below, then Battery saver > No restrictions.\n'
          '2. Turn ON Autostart for PinTalk (Settings > Apps > Permissions > Autostart).\n'
          '3. In the recent-apps screen, lock PinTalk (pull the card down or tap the lock).';
    }
    if (has(['oppo', 'realme', 'oneplus'])) {
      return '1. Open App settings below, then Battery usage > Allow background activity.\n'
          '2. Turn ON Auto-launch for PinTalk.\n'
          '3. Settings > Battery > turn OFF "Optimize battery use" for PinTalk if you see it.';
    }
    if (has(['vivo', 'iqoo'])) {
      return '1. Settings > Battery > Background power consumption management.\n'
          '2. Find PinTalk and choose "Allow high background power consumption".\n'
          '3. Turn ON Autostart for PinTalk.';
    }
    if (has(['samsung'])) {
      return '1. Open App settings below, then Battery > Unrestricted.\n'
          '2. Settings > Battery > Background usage limits: remove PinTalk from "Sleeping apps" and "Deep sleeping apps".';
    }
    return '1. Open App settings below, then Battery.\n'
        '2. Choose Unrestricted (or "No restrictions").\n'
        '3. If your phone has an Autostart or "Run in background" switch, turn it ON.';
  }

  /// Shows steps for the phone's brand. These phones close apps aggressively.
  Future<void> _showBatteryGuide() async {
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('One more step on ${_brandName()}'),
        content: SingleChildScrollView(
          child: Text(
            'Your phone may close PinTalk when the screen is off. Menu names '
            'vary a little by phone model.\n\n${_batterySteps()}',
            style: const TextStyle(height: 1.4),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => openAppSettings(),
            child: const Text('App settings'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.orange),
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Done'),
          ),
        ],
      ),
    );
  }

  // ----------------------------------------------------------- voice + data

  void _wireRoom() {
    _room = Room(
      roomOptions: RoomOptions(adaptiveStream: true, dynacast: true),
    );
    _room.addListener(_refresh);
    final events = _room.createListener();
    _events = events;
    events
      ..on<DataReceivedEvent>(_onData)
      ..on<ParticipantConnectedEvent>((e) {
        _note('${e.participant.name.isNotEmpty ? e.participant.name : e.participant.identity} joined');
        _answered = true;
        _ringStartedAt = null;
        _declinedText = null;
        _sendFix();
        _sendMeet();
        _refresh();
      })
      ..on<ParticipantDisconnectedEvent>((e) {
        _others.remove(e.participant.identity);
        _note('${e.participant.name.isNotEmpty ? e.participant.name : e.participant.identity} left');
        _refresh();
      })
      ..on<RoomReconnectingEvent>((e) {
        _note('Connection weak, reconnecting');
        _refresh();
      })
      ..on<RoomReconnectedEvent>((e) {
        _note('Reconnected');
        _sendFix();
        _sendMeet();
        _refresh();
      })
      ..on<RoomDisconnectedEvent>((e) {
        _note('Disconnected from the server');
        _status = 'Disconnected';
        _refresh();
      })
      ..on<ActiveSpeakersChangedEvent>((e) => _refresh());
  }

  Future<void> _connect() async {
    if (_connecting || _leaving) return;
    _connecting = true;
    try {
      var url = widget.url;
      var token = widget.token;
      final provider = widget.tokenProvider;
      if (provider != null) {
        final access = await provider();
        url = access.url;
        token = access.token;
      }
      await _room.connect(url, token);
      try {
        await Hardware.instance.setSpeakerphoneOn(true);
      } catch (_) {}
      _status = 'Connected';
      _connError = null;
      _connectedOnce = true;
      _note('Connected to the room');
      _sendFix();
      _sendMeet();
    } catch (e) {
      final text = e.toString();
      var hint = '';
      if (widget.tokenProvider == null && text.toLowerCase().contains('token')) {
        hint = '\n\nThis usually means the API key and secret were copied '
            'wrongly, belong to a different LiveKit project than this server '
            'address, or the token has expired. Go back, check the token '
            'details on the first screen, and make a new token.';
        _giveUp = true;
      }
      _connError = 'Could not connect: $text$hint';
      _status = 'Not connected';
      _note('Connect failed: $text');
    } finally {
      _connecting = false;
    }
    _refresh();
  }

  /// Starts again with a fresh connection after the old one dropped.
  Future<void> _rebuildAndConnect() async {
    final old = _room;
    _events?.dispose();
    old.removeListener(_refresh);
    _wireRoom();
    _disposeRoom(old);
    await _connect();
  }

  void _watch() {
    if (_leaving) return;
    if (!_giveUp &&
        !_connecting &&
        _reconnects < 6 &&
        _room.connectionState == ConnectionState.disconnected &&
        (_connectedOnce || _connError != null)) {
      _reconnects++;
      _note('Lost connection, reconnecting (try $_reconnects)');
      _rebuildAndConnect();
    }
    _autoFit();
    if (_shareLoc && !Privacy.canShare(widget.connectionId)) {
      _note('Sharing stopped by your privacy settings');
      _setShare(false);
    } else if (_shareLoc &&
        Privacy.autoStop &&
        _shareStartedAt != null &&
        DateTime.now().difference(_shareStartedAt!).inHours >= 8) {
      _note('Sharing stopped after 8 hours');
      _setShare(false);
    }
    final last = _lastFixAt;
    if (_sharingLocation &&
        last != null &&
        DateTime.now().difference(last).inSeconds > 60) {
      _streamRestarts++;
      _note('No GPS update for 60 s, restarting location');
      _lastFixAt = DateTime.now();
      _startLocation();
    }
  }

  void _onData(DataReceivedEvent e) {
    if (e.topic == 'meet') {
      _onMeet(e);
      return;
    }
    if (e.topic == 'ops') {
      _onOpsData(e);
      return;
    }
    if (e.topic == 'call') {
      final who = e.participant?.name ?? '';
      final text = utf8.decode(e.data, allowMalformed: true);
      final displayWho = who.isEmpty ? 'Someone' : who;
      _alert('$displayWho: $text');
      if (Ecosystem.isOps) {
        final inc = OpsIncident(
          id: 'call-${DateTime.now().millisecondsSinceEpoch}-${e.participant?.identity ?? 'x'}',
          kind: IncidentKind.call,
          message: text,
          byId: e.participant?.identity ?? '',
          byName: displayWho,
          role: OpsRole.volunteer,
          zone: 'Field',
          atMs: DateTime.now().millisecondsSinceEpoch,
        );
        _recordOpsIncident(inc, showBanner: true);
      }
      return;
    }
    if (e.topic != null && e.topic != 'loc') return;
    try {
      final map = jsonDecode(utf8.decode(e.data)) as Map<String, dynamic>;
      final id = e.participant?.identity ?? 'partner';
      if (map['off'] == true) {
        _others.remove(id);
        _refresh();
        return;
      }
      _others[id] = Fix(
        (map['lat'] as num).toDouble(),
        (map['lng'] as num).toDouble(),
        (map['acc'] as num?)?.toDouble() ?? 0,
        DateTime.now(),
      );
      _autoFit();
      _checkArrivals();
      _refresh();
    } catch (_) {
      // Ignore anything that is not a location message.
    }
  }

  void _onOpsData(DataReceivedEvent e) {
    try {
      final map = jsonDecode(utf8.decode(e.data)) as Map<String, dynamic>;
      final inc = OpsIncident.fromJson(map);
      if (inc == null) return;
      final isStatusUpdate = map['update'] == true;
      _recordOpsIncident(inc, showBanner: !isStatusUpdate);
      if (!isStatusUpdate) {
        _alert(
          '${inc.isSos ? 'SOS · ' : ''}${inc.byName} (${inc.role.label}): ${inc.message}',
        );
      }
    } catch (_) {
      // Ignore malformed ops messages.
    }
  }

  void _recordOpsIncident(OpsIncident inc, {required bool showBanner}) {
    _opsLog.upsert(inc).then((_) {
      if (!mounted) return;
      if (showBanner) {
        _latestOpsBanner = inc;
        _latestOpsBannerAt = DateTime.now();
      }
      _refresh();
    });
  }

  String _myOpsName() {
    final name = _room.localParticipant?.name ?? '';
    return name.trim().isEmpty ? 'Me' : name.trim();
  }

  Future<void> _publishOps(OpsIncident inc, {bool isUpdate = false}) async {
    if (_room.connectionState != ConnectionState.connected) {
      final queued = inc.copyWith(pendingSync: true);
      _recordOpsIncident(queued, showBanner: !isUpdate);
      _snack('Queued offline — will send when signal returns. Tap Log for SMS.');
      return;
    }
    try {
      final sent = inc.copyWith(pendingSync: false);
      final body = sent.toJson();
      if (isUpdate) body['update'] = true;
      await _room.localParticipant?.publishData(
        utf8.encode(jsonEncode(body)),
        reliable: true,
        topic: 'ops',
      );
      _recordOpsIncident(sent, showBanner: !isUpdate);
    } catch (_) {
      final queued = inc.copyWith(pendingSync: true);
      _recordOpsIncident(queued, showBanner: !isUpdate);
      _snack('Signal dropped — queued offline. Tap Log for SMS fallback.');
    }
  }

  Future<void> _flushOpsOutbox() async {
    if (_room.connectionState != ConnectionState.connected) return;
    final pending = _opsLog.pendingEntries();
    if (pending.isEmpty) return;
    for (final item in pending) {
      try {
        final sent = item.copyWith(pendingSync: false);
        await _room.localParticipant?.publishData(
          utf8.encode(jsonEncode(sent.toJson())),
          reliable: true,
          topic: 'ops',
        );
        await _opsLog.upsert(sent);
      } catch (_) {
        break;
      }
    }
    if (mounted) _refresh();
  }

  Future<void> _sendLostPerson(
    String nameAge,
    String clothing,
    String zone,
  ) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final me = _me;
    final desc = clothing.isEmpty ? nameAge : '$nameAge — $clothing';
    final inc = OpsIncident(
      id: 'lost-$now-${_room.localParticipant?.identity ?? 'me'}',
      kind: IncidentKind.lost,
      message: 'LOST PERSON: $desc',
      byId: _room.localParticipant?.identity ?? 'me',
      byName: _myOpsName(),
      role: Ecosystem.opsRole.value,
      zone: zone,
      crowd: Ecosystem.opsCrowd.value,
      lat: me?.lat,
      lng: me?.lng,
      atMs: now,
    );
    await _publishOps(inc);
    _snack('Lost person alert sent${inc.digipin != null ? ' · ${inc.digipin}' : ''}');
  }

  Future<void> _sendOpsCheckIn(
    OpsRole role,
    String zone,
    CrowdLevel crowd,
  ) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final me = _me;
    final inc = OpsIncident(
      id: 'chk-$now-${_room.localParticipant?.identity ?? 'me'}',
      kind: IncidentKind.checkin,
      message: 'Checked in at $zone · Crowd ${crowd.label}',
      byId: _room.localParticipant?.identity ?? 'me',
      byName: _myOpsName(),
      role: role,
      zone: zone,
      crowd: crowd,
      lat: me?.lat,
      lng: me?.lng,
      atMs: now,
    );
    await _publishOps(inc);
    _snack('Check-in broadcast: $zone (${crowd.label})');
  }

  Future<void> _sendOpsSos() async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final me = _me;
    final inc = OpsIncident(
      id: 'sos-$now-${_room.localParticipant?.identity ?? 'me'}',
      kind: IncidentKind.sos,
      message: 'SOS — Immediate assistance needed',
      byId: _room.localParticipant?.identity ?? 'me',
      byName: _myOpsName(),
      role: Ecosystem.opsRole.value,
      zone: Ecosystem.opsZone.value,
      crowd: Ecosystem.opsCrowd.value,
      lat: me?.lat,
      lng: me?.lng,
      atMs: now,
    );
    await _publishOps(inc);
    _snack('SOS sent to team!');
  }

  Future<void> _setIncidentStatus(
    OpsIncident inc,
    IncidentStatus status,
  ) async {
    final next = await _opsLog.updateStatus(inc.id, status, _myOpsName());
    if (next == null) return;
    await _publishOps(next, isUpdate: true);
    _refresh();
  }

  Future<void> _sendCall(String text) async {
    if (_room.connectionState != ConnectionState.connected) {
      _snack('Not connected. "$text" was not sent.');
      return;
    }
    try {
      await _room.localParticipant
          ?.publishData(utf8.encode(text), reliable: true, topic: 'call');
      if (Ecosystem.current.value == Ecosystem.ride) {
        _ride.recordCall();
      }
      if (Ecosystem.isOps) {
        final now = DateTime.now().millisecondsSinceEpoch;
        final me = _me;
        final inc = OpsIncident(
          id: 'call-$now-${_room.localParticipant?.identity ?? 'me'}',
          kind: IncidentKind.call,
          message: text,
          byId: _room.localParticipant?.identity ?? 'me',
          byName: _myOpsName(),
          role: Ecosystem.opsRole.value,
          zone: Ecosystem.opsZone.value,
          crowd: Ecosystem.opsCrowd.value,
          lat: me?.lat,
          lng: me?.lng,
          atMs: now,
        );
        await _publishOps(inc);
      }
      _snack('Sent: $text');
    } catch (e) {
      _snack('"$text" was not sent. Try again.');
    }
  }

  Future<void> _sendFix() async {
    final me = _me;
    if (me == null || !_shareLoc) return;
    if (_room.connectionState != ConnectionState.connected) return;
    final payload = jsonEncode(<String, dynamic>{
      'lat': me.lat,
      'lng': me.lng,
      'acc': me.accuracy,
      'ts': DateTime.now().millisecondsSinceEpoch,
    });
    try {
      await _room.localParticipant?.publishData(
        utf8.encode(payload),
        reliable: false,
        topic: 'loc',
      );
      _sentCount++;
      _lastSentAt = DateTime.now();
    } catch (e) {
      _sendFails++;
      if (_sendFails <= 3) _note('Sending location failed: $e');
    }
  }

  Future<void> _talk(bool on) async {
    if (_talking == on) return;
    if (on) {
      if (_room.connectionState != ConnectionState.connected) {
        _snack('Still connecting… retrying now.');
        if (!_connecting) _rebuildAndConnect();
        return;
      }
      try {
        var mic = await Permission.microphone.status;
        if (!mic.isGranted) mic = await Permission.microphone.request();
        if (!mic.isGranted) {
          _snack('Allow microphone access to talk.');
          return;
        }
      } catch (_) {}
    }
    setState(() => _talking = on);
    try {
      await _room.localParticipant?.setMicrophoneEnabled(on);
    } catch (e) {
      _connError = 'Microphone problem: $e';
    }
    if (_micService) {
      _native.invokeMethod<void>('talking', on).catchError((Object _) {});
    }
    _syncCallHub();
    _refresh();
  }

  // ----------------------------------------------------------------- island

  Future<void> _startIsland() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    _islandOn = prefs.getBool('island_on') ?? false;
    _roomSubs.add(Backend.myConnections().listen((snap) {
      _people = <Map<String, Object>>[
        for (final d in snap.docs)
          if (d.data()['status'] == 'accepted')
            <String, Object>{'id': d.id, 'name': _otherName(d.data())},
      ];
    }, onError: (Object e) => _note('Island list: $e')));
    _roomSubs.add(Backend.myCircles().listen((snap) {
      _circles = <Map<String, Object>>[
        for (final d in snap.docs)
          <String, Object>{
            'id': Backend.circleRoomId(d.id),
            'name': (d.data()['name'] as String?) ?? 'Circle',
          },
      ];
    }, onError: (Object e) => _note('Island list: $e')));
  }

  String _otherName(Map<String, dynamic> connection) {
    final names = (connection['names'] as Map?) ?? const <String, dynamic>{};
    for (final e in names.entries) {
      if (e.key != Backend.uid) return e.value.toString();
    }
    return 'Friend';
  }

  Future<void> _toggleIsland() async {
    final on = !_islandOn;
    if (on) {
      var allowed = false;
      try {
        allowed = await _native.invokeMethod<bool>('islandAllowed') ?? false;
      } catch (_) {}
      if (!allowed) {
        _snack('Allow "Display over other apps" for PinTalk, then turn the island on again.');
        await _native.invokeMethod<void>('islandPermission').catchError((Object _) {});
        return;
      }
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('island_on', on);
    _islandOn = on;
    _snack(on ? 'Island on: it appears when you leave the app' : 'Island off');
    _refresh();
  }

  /// Shown on the island for a few seconds.
  void _flash(String text) {
    _islandAlert = text;
    _islandAlertAt = DateTime.now();
    _pushIsland();
  }

  void _pushIsland() {
    final id = widget.connectionId;
    if (id == null || _leaving || !identical(TalkScreen._owner, this)) return;
    final away = _life == AppLifecycleState.paused ||
        _life == AppLifecycleState.hidden;
    if (!_islandOn || !away) {
      _native.invokeMethod<void>('islandHide').catchError((Object _) {});
      return;
    }
    final me = _me;
    final rooms = <Map<String, Object>>[..._circles, ..._people];
    final name = _isGroup ? _groupName : (widget.partnerLabel ?? 'Friend');
    if (!rooms.any((r) => r['id'] == id)) {
      rooms.insert(0, <String, Object>{'id': id, 'name': name});
    }
    var title = name;
    if (me != null && _others.isNotEmpty) title = '$name \u00b7 ${_nearestText(me)}';
    final meet = _meetPoint;
    final line = _talking
        ? 'You are talking'
        : (_room.remoteParticipants.isNotEmpty
            ? '${_room.remoteParticipants.length} here with you'
            : _waitingText());
    final recent = _islandAlertAt != null &&
        DateTime.now().difference(_islandAlertAt!).inSeconds < 6;
    _native.invokeMethod<void>('islandShow', <String, Object>{
      'rooms': rooms,
      'liveId': id,
      'title': title,
      'line': meet != null && me != null
          ? '$line \u00b7 meet point ${_distanceText(_metres(me.point, meet))}'
          : line,
      'talking': _talking,
      'navigate': meet != null || _others.isNotEmpty,
      'alert': recent ? _islandAlert : '',
    }).catchError((Object _) {});
  }

  Future<void> _onIsland(Map<dynamic, dynamic> event) async {
    final action = event['action'];
    final id = event['id'] as String?;
    final live = id == widget.connectionId;
    switch (action) {
      case 'talkDown':
        if (!live || _handsFree) return;
        _downAt = DateTime.now();
        _wasTalking = _talking;
        await _talk(!_talking);
      case 'talkUp':
        // Same as the big button: a quick tap stays on, a hold stops.
        if (!_handsFree &&
            !_wasTalking &&
            DateTime.now().difference(_downAt).inMilliseconds > 400) {
          await _talk(false);
        }
      case 'talkCancel':
        if (!_handsFree && !_wasTalking) await _talk(false);
      case 'talkToggle':
        if (live && !_handsFree) await _talk(!_talking);
      case 'ring':
        if (live) await _ring();
      case 'nudge':
        if (id != null) await _nudge(id);
      case 'navigate':
        final meet = _meetPoint;
        final me = _me;
        if (meet != null) {
          await _navigateTo(meet);
        } else if (_others.isNotEmpty) {
          final list = _others.values.toList();
          if (me != null) {
            list.sort((a, b) => _metres(me.point, a.point)
                .compareTo(_metres(me.point, b.point)));
          }
          await _navigateTo(list.first.point);
        }
      case 'open':
        _pendingOpen = live ? null : id;
        if (_life == AppLifecycleState.resumed) _openPending();
    }
    _pushIsland();
  }

  Future<void> _nudge(String id) async {
    final result = await Backend.ring(id, 'nudge');
    final sent = (result['sent'] as num?) ?? 0;
    final reason = result['reason'];
    _flash(sent > 0
        ? 'Nudge sent'
        : (reason == 'throttled'
            ? 'Already nudged. Wait 2 minutes.'
            : (reason == 'no-device'
                ? 'Their phone is not set up for nudges'
                : 'Could not nudge')));
  }

  /// Moves to the room picked on the island, once the app is on screen.
  Future<void> _openPending() async {
    final id = _pendingOpen;
    if (id == null || !mounted) return;
    _pendingOpen = null;
    String? label;
    for (final r in <Map<String, Object>>[..._circles, ..._people]) {
      if (r['id'] == id) label = r['name'] as String?;
    }
    CallSessionHub.open(connectionId: id, label: label, from: 'island');
  }

  // ---------------------------------------------------------------- meet up

  LatLng? get _meetPoint {
    final m = _meet;
    return m != null && m.isSet ? LatLng(m.lat!, m.lng!) : null;
  }

  double _metres(LatLng a, LatLng b) => Geolocator.distanceBetween(
      a.latitude, a.longitude, b.latitude, b.longitude);

  Future<void> _sendMeet() async {
    final m = _meet;
    if (m == null || _room.connectionState != ConnectionState.connected) return;
    try {
      await _room.localParticipant?.publishData(
        utf8.encode(jsonEncode(m.toJson())),
        reliable: true,
        topic: 'meet',
      );
    } catch (e) {
      _note('Sending the meet point failed: $e');
    }
  }

  void _onMeet(DataReceivedEvent e) {
    try {
      final m = MeetPoint.fromJson(jsonDecode(utf8.decode(e.data)));
      if (m == null || !m.isNewerThan(_meet)) return;
      final had = _meetPoint;
      _meet = m;
      final moved = had != _meetPoint;
      if (moved) {
        _nearMeet.forget((_) => true);
        final who = m.by.isEmpty ? 'Someone' : m.by;
        _alert(m.isSet
            ? '$who set a meet point'
            : '$who removed the meet point');
        _autoFit();
        _checkArrivals();
      }
      _refresh();
    } catch (_) {}
  }

  /// Sets the meet point, or removes it when [p] is null.
  Future<void> _setMeet(LatLng? p) async {
    final name = _room.localParticipant?.name ?? '';
    _meet = MeetPoint(
      lat: p?.latitude,
      lng: p?.longitude,
      rev: MeetPoint.nextRev(_meet, DateTime.now().millisecondsSinceEpoch),
      by: name,
    );
    _nearMeet.forget((_) => true);
    _note(p == null ? 'Meet point removed' : 'Meet point set');
    _follow = true;
    _fitNow();
    _checkArrivals();
    _refresh();
    await _sendMeet();
  }

  void _checkArrivals() {
    final me = _me;
    final meet = _meetPoint;
    for (final entry in _others.entries) {
      final f = entry.value;
      // A rough fix could be hundreds of metres out: wait for a better one.
      if (f.accuracy > 75) continue;
      final name = _nameOf(entry.key);
      if (meet != null &&
          _nearMeet.update(entry.key, _metres(f.point, meet))) {
        _alert('$name reached the meet point');
      }
      if (me != null && me.accuracy <= 75) {
        final d = _metres(me.point, f.point);
        if (_nearPerson.update(entry.key, d)) {
          _alert('$name is ${_distanceText(d)} from you');
        }
      }
    }
    if (me != null &&
        me.accuracy <= 75 &&
        meet != null &&
        _nearMeet.update('me', _metres(me.point, meet))) {
      _alert('You reached the meet point');
    }
    _checkGeofences();
  }

  void _checkGeofences() {
    if (_geofences.zones.isEmpty) return;
    final me = _me;
    if (me != null) {
      final alerts = _geoEngine.evaluate(
        memberId: 'me',
        memberName: 'You',
        lat: me.lat,
        lng: me.lng,
        accuracyMeters: me.accuracy,
        zones: _geofences.zones,
      );
      for (final a in alerts) {
        _alert(a.message);
      }
    }
    for (final entry in _others.entries) {
      final f = entry.value;
      final alerts = _geoEngine.evaluate(
        memberId: entry.key,
        memberName: _nameOf(entry.key),
        lat: f.lat,
        lng: f.lng,
        accuracyMeters: f.accuracy,
        zones: _geofences.zones,
      );
      for (final a in alerts) {
        _alert(a.message);
      }
    }
  }

  /// A message on screen when the app is open, otherwise a notification.
  void _alert(String text) {
    _note(text);
    _flash(text);
    if (_life == AppLifecycleState.resumed) {
      HapticFeedback.vibrate();
      _snack(text);
    } else {
      _native.invokeMethod<void>('alert', text).catchError((Object _) {});
    }
  }

  /// 100% in-app live road routing (never opens Google Maps / Apple Maps).
  Future<void> _navigateTo(
    LatLng p, {
    List<LatLng> waypoints = const [],
    String label = 'Destination',
  }) async {
    _startInAppNav('dest', label, p, waypoints: waypoints);
  }

  Future<void> _fetchActiveRoute() async {
    final target = _navTarget;
    final me = _me;
    if (target == null || me == null) return;
    setState(() => _routing = true);
    final route = await InAppRouting.fetchRoute(
      origin: me.point,
      destination: target.point,
      waypoints: _navWaypoints,
      mode: _routeMode,
    );
    if (!mounted || _navTarget?.id != target.id) return;
    setState(() {
      _activeRoute = route;
      _routing = false;
    });
    if (_mapReady && route.points.length >= 2) {
      try {
        _map.fitCamera(
          CameraFit.coordinates(
            coordinates: route.points,
            padding: const EdgeInsets.fromLTRB(48, 170, 48, 250),
            maxZoom: 17,
          ),
        );
      } catch (_) {}
    }
  }

  void _startInAppNav(
    String id,
    String label,
    LatLng point, {
    List<LatLng> waypoints = const [],
  }) {
    setState(() {
      _navTarget = (id: id, label: label, point: point);
      _navWaypoints = waypoints;
      _activeRoute = null;
      _follow = false;
    });
    final me = _me;
    if (me != null && _mapReady) {
      try {
        _map.fitCamera(
          CameraFit.coordinates(
            coordinates: [me.point, ...waypoints, point],
            padding: const EdgeInsets.fromLTRB(56, 150, 56, 260),
            maxZoom: 17,
          ),
        );
      } catch (_) {}
    }
    _fetchActiveRoute();
  }

  void _stopInAppNav() {
    setState(() {
      _navTarget = null;
      _navWaypoints = const [];
      _activeRoute = null;
      _routing = false;
    });
  }

  /// Opens 100% in-app navigation picker: Meet Point, any live member, or
  /// multi-stop route connecting everyone in the circle.
  void _navigate() {
    final meet = _meetPoint;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.cream,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.symmetric(vertical: 10),
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 6, 20, 8),
              child: Text(
                'Navigate In-App',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
            ),
            if (meet != null)
              ListTile(
                leading: const Icon(Icons.explore_rounded, color: AppColors.green),
                title: const Text('Route to Meet Point'),
                subtitle: Text(Digipin.encode(meet.latitude, meet.longitude) ?? 'Live road route'),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _startInAppNav('meet', 'Meet Point', meet);
                },
              ),
            for (final e in _others.entries)
              ListTile(
                leading: const Icon(Icons.person_pin_circle_rounded, color: AppColors.green),
                title: Text(_nameOf(e.key)),
                subtitle: Text(
                  _me == null
                      ? (Digipin.encode(e.value.lat, e.value.lng) ?? 'Live pin')
                      : '${_distanceText(_metres(_me!.point, e.value.point))} · ${Digipin.encode(e.value.lat, e.value.lng) ?? ''}',
                ),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _startInAppNav(e.key, _nameOf(e.key), e.value.point);
                },
              ),
            if (_others.length > 1)
              ListTile(
                leading: const Icon(Icons.route_rounded, color: AppColors.orange),
                title: const Text('Multi-Stop Circle Route'),
                subtitle: Text('Connect ${_others.length} live members in-app'),
                onTap: () {
                  Navigator.of(ctx).pop();
                  final pts = _others.values.map((f) => f.point).toList();
                  final dest = meet ?? pts.last;
                  final stops = meet != null ? pts : pts.sublist(0, pts.length - 1);
                  _startInAppNav('group', 'Circle Route', dest, waypoints: stops);
                },
              ),
          ],
        ),
      ),
    );
  }

  /// Long-press on the map: set a Meet Point or create a Safe Zone (geofence).
  Future<void> _confirmMeet(LatLng p) async {
    final pin = Digipin.encode(p.latitude, p.longitude);
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.cream,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (pin != null) ...[
                DigipinChip(
                  code: pin,
                  label: 'Pin',
                  onNavigate: () {
                    Navigator.of(ctx).pop();
                    _startInAppNav('pin', pin, p);
                  },
                  onShare: () => _shareText('PinTalk location: DIGIPIN $pin'),
                ),
                const SizedBox(height: 10),
              ],
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.location_on, color: AppColors.orange),
                title: const Text('Set Meet Point for everyone'),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _setMeet(p);
                },
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.radar_rounded, color: AppColors.green),
                title: const Text('Create Safe Zone (Geofence)'),
                subtitle: const Text('Alert when someone enters or leaves'),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _createSafeZone(p);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _createSafeZone(LatLng p) async {
    final nameCtrl = TextEditingController(text: 'Safe Zone ${_geofences.zones.length + 1}');
    double radius = 250;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: const Text('New Safe Zone'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'Zone name'),
              ),
              const SizedBox(height: 14),
              Text(
                'Radius: ${radius >= 1000 ? '${(radius / 1000).toStringAsFixed(1)} km' : '${radius.round()} m'}',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              Wrap(
                spacing: 6,
                children: [
                  for (final r in <double>[100, 250, 500, 1000])
                    ChoiceChip(
                      label: Text(r >= 1000 ? '1 km' : '${r.round()} m'),
                      selected: radius == r,
                      onSelected: (_) => setState(() => radius = r),
                    ),
                ],
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: AppColors.green),
              onPressed: () async {
                final zone = SafeZone(
                  id: 'z_${DateTime.now().millisecondsSinceEpoch}',
                  name: nameCtrl.text.trim().isEmpty
                      ? 'Safe Zone'
                      : nameCtrl.text.trim(),
                  lat: p.latitude,
                  lng: p.longitude,
                  radiusMeters: radius,
                  by: _myOpsName(),
                  createdAtMs: DateTime.now().millisecondsSinceEpoch,
                );
                await _geofences.upsert(zone);
                if (ctx.mounted) Navigator.of(ctx).pop();
                _snack('Safe Zone "${zone.name}" active (${radius.round()} m)');
                _refresh();
              },
              child: const Text('Create'),
            ),
          ],
        ),
      ),
    );
    nameCtrl.dispose();
  }

  Future<void> _shareText(String text) async {
    try {
      await _native.invokeMethod<void>('shareText', text);
    } catch (_) {
      Clipboard.setData(ClipboardData(text: text));
      _snack('Copied to clipboard');
    }
  }

  bool _isInsideZone(SafeZone z, Fix f) =>
      GeofenceEngine.distanceMeters(f.lat, f.lng, z.lat, z.lng) <= z.radiusMeters;

  int _zoneInsideCount(SafeZone z) {
    var count = 0;
    final me = _me;
    if (me != null && _isInsideZone(z, me)) count++;
    for (final f in _others.values) {
      if (_isInsideZone(z, f)) count++;
    }
    return count;
  }

  void _focusZone(SafeZone z) {
    if (!_mapReady) return;
    _follow = false;
    try {
      final zoom = z.radiusMeters <= 120
          ? 17.0
          : z.radiusMeters <= 300
              ? 16.0
              : z.radiusMeters <= 600
                  ? 15.0
                  : 14.0;
      _map.move(LatLng(z.lat, z.lng), zoom);
    } catch (_) {}
    _refresh();
  }

  void _showZoneDetail(SafeZone z) {
    _focusZone(z);
    final pin = Digipin.encode(z.lat, z.lng);
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFDDDDDD),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: AppColors.greenSoft,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.radar_rounded, color: AppColors.green, size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          z.name,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: AppColors.ink,
                          ),
                        ),
                        Text(
                          '${z.radiusMeters >= 1000 ? '${(z.radiusMeters / 1000).toStringAsFixed(1)} km' : '${z.radiusMeters.round()} m'} safe radius',
                          style: const TextStyle(fontSize: 12.5, color: AppColors.muted),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Delete zone',
                    icon: const Icon(Icons.delete_outline, color: AppColors.orangeDark),
                    onPressed: () async {
                      _geoEngine.forgetZone(z.id);
                      await _geofences.remove(z.id);
                      if (ctx.mounted) Navigator.of(ctx).pop();
                      _refresh();
                    },
                  ),
                ],
              ),
              if (pin != null) ...[
                const SizedBox(height: 12),
                DigipinChip(
                  code: pin,
                  label: 'Center',
                  compact: true,
                  onNavigate: () {
                    Navigator.of(ctx).pop();
                    _startInAppNav(z.id, z.name, LatLng(z.lat, z.lng));
                  },
                  onShare: () => _shareText('Safe Zone "${z.name}" · DIGIPIN: $pin'),
                ),
              ],
              const SizedBox(height: 14),
              const Text(
                'LIVE STATUS',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.7,
                  color: AppColors.muted,
                ),
              ),
              const SizedBox(height: 6),
              if (_me != null) _zoneMemberRow('You', z, _me!),
              for (final e in _others.entries)
                _zoneMemberRow(_nameOf(e.key), z, e.value),
              if (_me == null && _others.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    'Waiting for live GPS fixes to check who is inside.',
                    style: TextStyle(fontSize: 13, color: AppColors.muted),
                  ),
                ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.black,
                    minimumSize: const Size.fromHeight(48),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    _startInAppNav(z.id, z.name, LatLng(z.lat, z.lng));
                  },
                  icon: const Icon(Icons.explore_rounded, size: 18),
                  label: const Text('Guide to Zone'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _zoneMemberRow(String name, SafeZone z, Fix f) {
    final d = GeofenceEngine.distanceMeters(f.lat, f.lng, z.lat, z.lng);
    final inside = d <= z.radiusMeters;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: inside ? AppColors.green : AppColors.orange,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              name,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
            decoration: BoxDecoration(
              color: inside ? AppColors.greenSoft : const Color(0xFFFDE4DB),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              inside ? 'Inside' : 'Outside · ${_distanceText(d)}',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: inside ? AppColors.green : AppColors.orangeDark,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showSafeZonesSheet() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: const Color(0xFFDDDDDD),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  'Safe Zones',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Alerts fire automatically when someone crosses in or out. Tap a zone to view it on the map.',
                  style: TextStyle(fontSize: 12.5, color: AppColors.muted),
                ),
                const SizedBox(height: 12),
                if (_geofences.zones.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 16),
                    child: Text(
                      'No safe zones yet. Long-press anywhere on the map to create one.',
                      style: TextStyle(color: AppColors.muted),
                    ),
                  ),
                for (final z in _geofences.zones)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    onTap: () {
                      Navigator.of(ctx).pop();
                      _showZoneDetail(z);
                    },
                    leading: Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: AppColors.greenSoft,
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: const Icon(Icons.radar_rounded, color: AppColors.green, size: 20),
                    ),
                    title: Text(z.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text(
                      '${z.radiusMeters >= 1000 ? '${(z.radiusMeters / 1000).toStringAsFixed(1)} km' : '${z.radiusMeters.round()} m'} · ${_zoneInsideCount(z)} inside now',
                    ),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline, color: AppColors.orangeDark),
                      onPressed: () async {
                        _geoEngine.forgetZone(z.id);
                        await _geofences.remove(z.id);
                        setState(() {});
                        _refresh();
                      },
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Opens an interactive action card when tapping a friend's map avatar or chip.
  void _showPersonSheet(String identity) {
    final fix = _others[identity];
    final me = _me;
    final name = _nameOf(identity);
    final isMuted = _mutedIds.contains(identity);
    final isSolo = _soloId == identity;
    final pin = fix != null ? Digipin.encode(fix.lat, fix.lng) : null;
    final dist = (me != null && fix != null)
        ? '${_distanceText(_metres(me.point, fix.point))} · ${_compass(Geolocator.bearingBetween(me.lat, me.lng, fix.lat, fix.lng))}'
        : null;

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.cream,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 24,
                    backgroundColor: isSolo ? AppColors.orange : AppColors.green,
                    child: Text(
                      _initials(name),
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          dist ?? (fix != null ? 'Live pin' : 'Location hidden'),
                          style: const TextStyle(color: AppColors.muted, fontSize: 13),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (pin != null) ...[
                const SizedBox(height: 12),
                DigipinChip(
                  code: pin,
                  label: 'DIGIPIN',
                  onShare: () => _shareText('$name on PinTalk · DIGIPIN: $pin'),
                  onNavigate: () {
                    Navigator.of(ctx).pop();
                    _startInAppNav(identity, name, fix!.point);
                  },
                ),
              ],
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (fix != null)
                    FilledButton.icon(
                      style: FilledButton.styleFrom(backgroundColor: AppColors.green),
                      icon: const Icon(Icons.explore_rounded, size: 18),
                      label: const Text('Guide In-App'),
                      onPressed: () {
                        Navigator.of(ctx).pop();
                        _startInAppNav(identity, name, fix.point);
                      },
                    ),
                  if (fix != null)
                    OutlinedButton.icon(
                      icon: const Icon(Icons.directions, size: 18),
                      label: const Text('Google Maps'),
                      onPressed: () {
                        Navigator.of(ctx).pop();
                        _navigateTo(fix.point);
                      },
                    ),
                  OutlinedButton.icon(
                    icon: Icon(isMuted ? Icons.volume_up_rounded : Icons.volume_off_rounded, size: 18),
                    label: Text(isMuted ? 'Unmute' : 'Mute'),
                    onPressed: () {
                      Navigator.of(ctx).pop();
                      _toggleMuteMember(identity);
                    },
                  ),
                  OutlinedButton.icon(
                    icon: Icon(isSolo ? Icons.hearing_disabled_rounded : Icons.graphic_eq_rounded, size: 18),
                    label: Text(isSolo ? 'End Isolate' : 'Voice Isolate'),
                    onPressed: () {
                      Navigator.of(ctx).pop();
                      _toggleSoloMember(identity);
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _meetMenu() {
    final meet = _meetPoint;
    if (meet == null) return;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.cream,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.directions),
              title: const Text('Navigate to meet point'),
              onTap: () {
                Navigator.of(ctx).pop();
                _navigateTo(meet);
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline),
              title: const Text('Remove for everyone'),
              onTap: () {
                Navigator.of(ctx).pop();
                _setMeet(null);
              },
            ),
          ],
        ),
      ),
    );
  }

  // --------------------------------------------------------------- location

  Future<void> _setShare(bool on) async {
    _shareLoc = on;
    if (on) {
      await Privacy.enableFor(widget.connectionId);
      _shareStartedAt = null;
      await _startLocation();
    } else {
      await _posSub?.cancel();
      _posSub = null;
      _beat?.cancel();
      _sharingLocation = false;
      _me = null;
      _note('Location sharing turned off');
      try {
        await _room.localParticipant?.publishData(
          utf8.encode(jsonEncode(<String, dynamic>{'off': true})),
          reliable: true,
          topic: 'loc',
        );
      } catch (_) {}
    }
    _refresh();
  }

  Future<void> _setHandsFree(bool on) async {
    _handsFree = on;
    _lastVoiceAt = DateTime.now();
    _note(on ? 'Hands-free on' : 'Hands-free off');
    await _talk(on);
  }

  /// Turns hands-free off after two quiet minutes to save battery and data.
  void _voiceWatch() {
    if (!_handsFree) return;
    final speaking = (_room.localParticipant?.isSpeaking ?? false) ||
        _room.remoteParticipants.values.any((p) => p.isSpeaking);
    final now = DateTime.now();
    if (speaking) {
      _lastVoiceAt = now;
    } else if (now.difference(_lastVoiceAt).inSeconds > 120) {
      _handsFree = false;
      _talk(false);
      _note('Hands-free turned off after 2 quiet minutes');
    }
  }

  Future<void> _startLocation() async {
    if (!_shareLoc) return;
    if (!await Geolocator.isLocationServiceEnabled()) {
      _locError = 'Turn on location (GPS) in your phone settings.';
      _note('Location service is off');
      _refresh();
      return;
    }
    await _posSub?.cancel();
    final mode = Privacy.accuracy;
    _appliedMode = mode;
    final settings = AndroidSettings(
      accuracy: mode == Accuracy.precise
          ? LocationAccuracy.best
          : (mode == Accuracy.balanced
              ? LocationAccuracy.high
              : LocationAccuracy.medium),
      distanceFilter: 0,
      intervalDuration: Duration(
        seconds: mode == Accuracy.precise ? 4 : (mode == Accuracy.balanced ? 5 : 15),
      ),
      foregroundNotificationConfig: const ForegroundNotificationConfig(
        notificationTitle: 'PinTalk is sharing your location',
        notificationText: 'Open the app to stop sharing.',
        enableWakeLock: true,
        setOngoing: true,
      ),
    );
    _posSub = Geolocator.getPositionStream(locationSettings: settings).listen(
      _onPosition,
      onError: (Object e) {
        _locError = 'Location problem: $e';
        _note('Location error: $e');
        _refresh();
      },
    );
    _sharingLocation = true;
    _shareStartedAt ??= DateTime.now();
    _note('Location sharing started (${mode.name})');
    // Send a position even when standing still (less often when saving battery).
    _beat?.cancel();
    _beat = Timer.periodic(
      Duration(
        seconds: mode == Accuracy.precise ? 5 : (mode == Accuracy.balanced ? 8 : 20),
      ),
      (_) {
        _sendFix();
        _flushOpsOutbox();
      },
    );
    _refresh();
  }

  void _onPosition(Position p) {
    _fixCount++;
    _lastFixAt = DateTime.now();
    _locError = null;
    _ride.addFix(
      lat: p.latitude,
      lng: p.longitude,
      accuracyMeters: p.accuracy,
      speedMps: p.speed,
      at: _lastFixAt,
    );
    final prev = _me;
    // Keep a better recent fix instead of jumping to a poor one.
    if (prev != null &&
        p.accuracy > 150 &&
        prev.accuracy < p.accuracy &&
        DateTime.now().difference(prev.at).inSeconds < 20) {
      return;
    }
    _me = Fix(p.latitude, p.longitude, p.accuracy, DateTime.now());
    final activeNav = _navTarget;
    final prevRoute = _activeRoute;
    if (activeNav != null && !_routing && prevRoute != null) {
      final moved = Geolocator.distanceBetween(
        prevRoute.origin.latitude,
        prevRoute.origin.longitude,
        p.latitude,
        p.longitude,
      );
      if (moved > 45) {
        _fetchActiveRoute();
      }
    }
    _sendFix();
    _autoFit();
    _checkArrivals();
    _refresh();
  }

  List<LatLng> _allPoints() => <LatLng>[
        if (_me != null) _me!.point,
        ..._others.values.map((f) => f.point),
        if (_meetPoint != null) _meetPoint!,
      ];

  /// The part of the screen not covered by the top bar or the bottom panel.
  Rect _safeRect() {
    final size = MediaQuery.of(context).size;
    return Rect.fromLTRB(36, 120, size.width - 36, size.height - 400);
  }

  Offset? _screenOf(LatLng p) {
    try {
      final sp = _map.camera.latLngToScreenPoint(p);
      return Offset(sp.x.toDouble(), sp.y.toDouble());
    } catch (_) {
      return null;
    }
  }

  bool _isHidden(LatLng p) {
    final o = _screenOf(p);
    if (o == null) return false;
    return !_safeRect().contains(o);
  }

  /// Keeps both people in view. It re-fits whenever a pin leaves the visible
  /// area, until you drag the map yourself ("Show both" turns it back on).
  void _autoFit() {
    if (!_mapReady || !_follow || !mounted) return;
    final points = _allPoints();
    if (points.isEmpty) return;
    if (points.length == 1) {
      if (!_fitDone) {
        try {
          _map.move(points.first, 16);
          _fitDone = true;
        } catch (e) {
          _logFitError(e);
        }
      }
      return;
    }
    if (!_fitDone || points.any(_isHidden)) _fitNow();
  }

  void _fitNow() {
    if (!_mapReady) return;
    final points = _allPoints();
    if (points.isEmpty) return;
    try {
      if (points.length == 1) {
        _map.move(points.first, 16);
      } else {
        _map.fitCamera(
          CameraFit.coordinates(
            coordinates: points,
            padding: const EdgeInsets.fromLTRB(60, 120, 60, 380),
            maxZoom: 17,
          ),
        );
      }
      _fitDone = true;
    } catch (e) {
      _logFitError(e);
    }
  }

  void _logFitError(Object e) {
    final text = e.toString();
    if (text == _lastFitError) return;
    _lastFitError = text;
    _note('Map fit problem: $text');
  }

  /// An arrow at the screen edge pointing to a partner who is off the map view.
  Widget? _offscreenArrow(String id, Fix f, Fix? me) {
    if (!_mapReady) return null;
    final o = _screenOf(f.point);
    if (o == null) return null;
    final r = _safeRect();
    if (r.contains(o)) return null;
    final c = r.center;
    final d = o - c;
    final tx = d.dx == 0 ? double.infinity : (r.width / 2) / d.dx.abs();
    final ty = d.dy == 0 ? double.infinity : (r.height / 2) / d.dy.abs();
    final t = math.min(tx, ty);
    final edge = c + d * t;
    final angle = math.atan2(d.dx, -d.dy); // 0 = up
    final label = me == null
        ? _nameOf(id)
        : '${_nameOf(id)}  ${_distanceText(Geolocator.distanceBetween(me.lat, me.lng, f.lat, f.lng))}';
    const w = 150.0;
    const h = 40.0;
    final size = MediaQuery.of(context).size;
    final left = (edge.dx - w / 2).clamp(8.0, size.width - w - 8).toDouble();
    final top = (edge.dy - h / 2).clamp(110.0, size.height - 420.0).toDouble();
    return Positioned(
      left: left,
      top: top,
      child: GestureDetector(
        onTap: () {
          _follow = true;
          _fitNow();
          _refresh();
        },
        child: Container(
          width: w,
          height: h,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: AppColors.green,
            borderRadius: BorderRadius.circular(20),
            boxShadow: const [BoxShadow(color: Color(0x4D14201F), blurRadius: 8)],
          ),
          child: Row(
            children: [
              Transform.rotate(
                angle: angle,
                child: const Icon(Icons.navigation, color: Colors.white, size: 20),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ------------------------------------------------------------ diagnostics

  String _diagnosticsText() {
    String ago(DateTime? t) =>
        t == null ? 'never' : '${DateTime.now().difference(t).inSeconds} s ago';
    final b = StringBuffer()
      ..writeln('Connection: ${_room.connectionState.name}')
      ..writeln('App state: ${_life.name}')
      ..writeln('Phone: ${_brand.isEmpty ? 'unknown' : _brand}, lock-screen talk: ${_micService ? 'on' : 'off'}')
      ..writeln('GPS updates: $_fixCount (last ${ago(_lastFixAt)})')
      ..writeln(
        'Location sent: $_sentCount (last ${ago(_lastSentAt)}), '
        'failed $_sendFails',
      )
      ..writeln('Reconnects: $_reconnects, GPS restarts: $_streamRestarts')
      ..writeln(
        'My GPS accuracy: '
        '${_me == null ? 'none yet' : '+/- ${_me!.accuracy.round()} m'}',
      )
      ..writeln('--- log ---');
    for (final line in _log) {
      b.writeln(line);
    }
    return b.toString();
  }

  /// Round phone button beside the talk button: ring them, or hang up the ring.
  Widget _ringButton(int liveCount) {
    final someoneAbsent =
        _isGroup ? (_groupTotal == 0 || liveCount < _groupTotal) : _room.remoteParticipants.isEmpty;
    final ringing = _ringStartedAt != null && !_answered;
    if (!someoneAbsent && !ringing) return const SizedBox.shrink();
    final color = ringing ? const Color(0xFFB3261E) : AppColors.green;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Material(
          color: color,
          shape: const CircleBorder(),
          elevation: 2,
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: _ring,
            child: SizedBox(
              width: 56,
              height: 56,
              child: Icon(
                ringing ? Icons.call_end : Icons.phone_in_talk,
                color: Colors.white,
                size: 26,
              ),
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          ringing ? 'Stop' : 'Ring',
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
        ),
      ],
    );
  }

  Accuracy? _appliedMode;

  /// Location sharing settings, opened from this screen. Changes apply now.
  Future<void> _openPrivacy() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const PrivacyScreen()),
    );
    if (!mounted) return;
    if (_shareLoc && !Privacy.canShare(widget.connectionId)) {
      _note('Sharing stopped by your privacy settings');
      await _setShare(false);
    } else if (_shareLoc && _appliedMode != null && _appliedMode != Privacy.accuracy) {
      _note('Accuracy changed to ${Privacy.accuracy.name}');
      await _startLocation();
    }
  }

  String _nearestText(Fix? me) {
    if (me == null || _others.isEmpty) return '-';
    var best = double.infinity;
    for (final f in _others.values) {
      final d = Geolocator.distanceBetween(me.lat, me.lng, f.lat, f.lng);
      if (d < best) best = d;
    }
    return _distanceText(best);
  }

  void _showMembers() {
    final me = _me;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.cream,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _groupTotal > 0
                    ? 'Live members \u00b7 ${_room.remoteParticipants.length + 1} of $_groupTotal'
                    : 'Live members',
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              if (_room.remoteParticipants.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Text('No one else is here yet.',
                      style: TextStyle(color: AppColors.muted)),
                ),
              for (final p in _room.remoteParticipants.values)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: CircleAvatar(
                    backgroundColor: AppColors.green,
                    child: Text(
                      _initials(p.name.isNotEmpty ? p.name : p.identity),
                      style: const TextStyle(color: Colors.white, fontSize: 13),
                    ),
                  ),
                  title: Text(p.name.isNotEmpty ? p.name : p.identity,
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text(
                    p.isSpeaking
                        ? 'Talking'
                        : (_others.containsKey(p.identity)
                            ? 'Sharing location'
                            : 'Location hidden'),
                  ),
                  trailing: (me != null && _others[p.identity] != null)
                      ? Text(
                          _distanceText(Geolocator.distanceBetween(
                            me.lat,
                            me.lng,
                            _others[p.identity]!.lat,
                            _others[p.identity]!.lng,
                          )),
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        )
                      : null,
                ),
            ],
          ),
        ),
      ),
    );
  }

  void _showDiagnostics() {
    final text = _diagnosticsText();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Diagnostics',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(ctx).size.height * 0.55,
                ),
                child: SingleChildScrollView(
                  child: SelectableText(
                    text,
                    style: const TextStyle(
                      fontSize: 12,
                      fontFamily: 'monospace',
                      height: 1.4,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.orange,
                      ),
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: text));
                        Navigator.of(ctx).pop();
                      },
                      child: const Text('Copy'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => openAppSettings(),
                      child: const Text('App settings'),
                    ),
                  ),
                ],
              ),
              TextButton(
                onPressed: () {
                  Navigator.of(ctx).pop();
                  _showBatteryGuide();
                },
                child: const Text('Battery help for my phone'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ------------------------------------------------------------------ build

  String _nameOf(String identity) {
    for (final p in _room.remoteParticipants.values) {
      if (p.identity == identity) {
        return p.name.isNotEmpty ? p.name : p.identity;
      }
    }
    return identity;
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

  String _compass(double degrees) {
    const names = [
      'north',
      'north-east',
      'east',
      'south-east',
      'south',
      'south-west',
      'west',
      'north-west',
    ];
    final d = ((degrees % 360) + 360) % 360;
    return names[(d / 45).round() % 8];
  }

  String _distanceText(double meters) => formatDistance(meters);

  Widget _tile(String label, String value) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: AppColors.surfaceLowest,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.surfaceHigh),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: AppColors.muted,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AppColors.ink,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _menuButton() {
    return Material(
      color: Colors.white,
      elevation: 3,
      shape: const CircleBorder(),
      child: PopupMenuButton<String>(
        tooltip: 'More',
        icon: const Icon(Icons.more_vert, color: AppColors.ink),
        onSelected: (v) {
          if (v == 'privacy') _openPrivacy();
          if (v == 'members') _showMembers();
          if (v == 'fit') {
            _follow = true;
            _fitNow();
            _refresh();
          }
          if (v == 'digipin') {
            showDigipinLookupSheet(context).then((hit) {
              if (hit == null || !mounted) return;
              _startInAppNav('digipin', hit.code, hit.point);
            });
          }
          if (v == 'zones') _showSafeZonesSheet();
          if (v == 'diag') _showDiagnostics();
          if (v == 'island') _toggleIsland();
        },
        itemBuilder: (_) => [
          const PopupMenuItem(
            value: 'digipin',
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              leading: Icon(Icons.grid_3x3_rounded, color: AppColors.green),
              title: Text('Find DIGIPIN'),
            ),
          ),
          const PopupMenuItem(
            value: 'zones',
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              leading: Icon(Icons.radar_rounded, color: AppColors.green),
              title: Text('Safe Zones'),
            ),
          ),
          const PopupMenuItem(
            value: 'privacy',
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              leading: Icon(Icons.location_on_outlined, color: AppColors.ink),
              title: Text('Location sharing'),
            ),
          ),
          if (_isGroup)
            const PopupMenuItem(
              value: 'members',
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                leading: Icon(Icons.groups_2_outlined, color: AppColors.ink),
                title: Text('Members & Audio'),
              ),
            ),
          PopupMenuItem(
            value: 'fit',
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              leading: const Icon(Icons.center_focus_strong, color: AppColors.ink),
              title: Text(_isGroup ? 'Show everyone' : 'Show both'),
            ),
          ),
          const PopupMenuItem(
            value: 'diag',
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              leading: Icon(Icons.bug_report_outlined, color: AppColors.orange),
              title: Text('Diagnostics'),
            ),
          ),
          if (widget.connectionId != null)
            PopupMenuItem(
              value: 'island',
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                leading: Icon(
                  _islandOn ? Icons.layers_clear_outlined : Icons.layers_outlined,
                  color: AppColors.ink,
                ),
                title: Text(_islandOn ? 'Turn island off' : 'Turn island on'),
              ),
            ),
        ],
      ),
    );
  }

  Widget _circleButton(IconData icon, String label, VoidCallback onTap) {
    return Material(
      color: Colors.white,
      elevation: 3,
      shape: const CircleBorder(),
      child: IconButton(
        tooltip: label,
        iconSize: 24,
        constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
        onPressed: onTap,
        icon: Icon(icon, color: AppColors.ink),
      ),
    );
  }

  Widget _banner(String text, {String? actionLabel, VoidCallback? onAction}) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.amberSoft,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            text,
            style: const TextStyle(
              fontSize: 13,
              height: 1.35,
              color: AppColors.amberInk,
            ),
          ),
          if (actionLabel != null && onAction != null)
            TextButton(
              style: TextButton.styleFrom(
                padding: EdgeInsets.zero,
                minimumSize: const Size(0, 36),
                alignment: Alignment.centerLeft,
                foregroundColor: AppColors.amberInk,
              ),
              onPressed: onAction,
              child: Text(
                actionLabel,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final me = _me;
    final otherId = _others.isEmpty ? null : _others.keys.first;
    final other = otherId == null ? null : _others[otherId];

    var distance = '-';
    var direction = '-';
    var updated = '-';
    if (other != null) {
      final secs = DateTime.now().difference(other.at).inSeconds;
      updated = secs < 2 ? 'just now' : '$secs s ago';
      if (me != null) {
        final meters = Geolocator.distanceBetween(
          me.lat,
          me.lng,
          other.lat,
          other.lng,
        );
        final bearing = Geolocator.bearingBetween(
          me.lat,
          me.lng,
          other.lat,
          other.lng,
        );
        distance = _distanceText(meters);
        direction = _compass(bearing);
      }
    }

    final liveCount = _room.remoteParticipants.length + 1;
    final partnerName = _isGroup
        ? (_groupTotal > 0
            ? '$_groupName \u00b7 $liveCount of $_groupTotal live'
            : (_room.remoteParticipants.isEmpty
                ? '$_groupName \u00b7 ${_waitingText()}'
                : '$_groupName \u00b7 $liveCount live'))
        : (otherId == null ? _waitingText() : _nameOf(otherId));
    RemoteParticipant? speaker;
    for (final p in _room.remoteParticipants.values) {
      if (p.isSpeaking) {
        speaker = p;
        break;
      }
    }
    final partnerSpeaking = speaker != null;
    final speakerName = speaker == null
        ? ''
        : (speaker.name.isNotEmpty ? speaker.name : speaker.identity);

    var statusLine = _status;
    if (_room.connectionState == ConnectionState.connected && other == null) {
      statusLine = _ringStartedAt != null
          ? 'Ringing... they can join any moment'
          : (_isGroup
              ? 'Connected. The others are not here yet. Tap the phone button to ring them.'
              : 'Not here yet. Tap the phone button to ring ${widget.partnerLabel ?? 'them'}.');
    } else if (other != null) {
      statusLine = 'Connected';
    }
    if (_talking) statusLine = _isGroup ? 'You are talking to everyone' : 'You are talking';
    if (partnerSpeaking) statusLine = '$speakerName is talking...';

    final gpsLine = me == null
        ? (_sharingLocation ? 'Finding your GPS...' : '')
        : 'Your GPS: +/- ${me.accuracy.round()} m'
            '${other != null ? '  |  Partner: +/- ${other.accuracy.round()} m' : ''}';

    final circles = <CircleMarker>[
      for (final z in _geofences.zones)
        if (z.enabled)
          CircleMarker(
            point: LatLng(z.lat, z.lng),
            radius: z.radiusMeters,
            useRadiusInMeter: true,
            color: const Color(0x220B6B5D),
            borderColor: AppColors.green,
            borderStrokeWidth: 2.5,
          ),
      if (me != null && me.accuracy > 8)
        CircleMarker(
          point: me.point,
          radius: me.accuracy.clamp(5, 800).toDouble(),
          useRadiusInMeter: true,
          color: const Color(0x1FC93A08),
          borderColor: const Color(0x66C93A08),
          borderStrokeWidth: 1,
        ),
      for (final f in _others.values)
        if (f.accuracy > 8)
          CircleMarker(
            point: f.point,
            radius: f.accuracy.clamp(5, 800).toDouble(),
            useRadiusInMeter: true,
            color: const Color(0x1F0B6B5D),
            borderColor: const Color(0x660B6B5D),
            borderStrokeWidth: 1,
          ),
    ];

    final markers = <Marker>[
      for (final z in _geofences.zones)
        if (z.enabled)
          Marker(
            point: LatLng(z.lat, z.lng),
            width: 150,
            height: 36,
            child: GestureDetector(
              onTap: () => _showZoneDetail(z),
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: AppColors.green, width: 1.5),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x26000000),
                        blurRadius: 8,
                        offset: Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.radar_rounded, size: 13, color: AppColors.green),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          z.by.isNotEmpty
                              ? '${z.name} · ${z.by} · ${_zoneInsideCount(z)}'
                              : '${z.name} · ${_zoneInsideCount(z)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: AppColors.ink,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      if (me != null)
        Marker(
          point: me.point,
          width: 96,
          height: 52,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.callBar,
                  borderRadius: BorderRadius.circular(99),
                  boxShadow: const [
                    BoxShadow(color: Color(0x33151B18), blurRadius: 6),
                  ],
                ),
                child: const Text(
                  'You',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: AppType.caption,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(height: 2),
              Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  color: AppColors.orange,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 3),
                  boxShadow: const [
                    BoxShadow(color: Color(0x4D14201F), blurRadius: 6),
                  ],
                ),
              ),
            ],
          ),
        ),
      for (final entry in _others.entries)
        Marker(
          point: entry.value.point,
          width: 56,
          height: 56,
          child: GestureDetector(
            onTap: () => _showPersonSheet(entry.key),
            child: Stack(
              alignment: Alignment.center,
              children: [
                Container(
                  width: 50,
                  height: 50,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: _soloId == entry.key
                        ? AppColors.orange
                        : (_mutedIds.contains(entry.key)
                            ? AppColors.muted
                            : AppColors.green),
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 3),
                    boxShadow: const [
                      BoxShadow(color: Color(0x4D14201F), blurRadius: 8),
                    ],
                  ),
                  child: Text(
                    _initials(_nameOf(entry.key)),
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                ),
                if (_mutedIds.contains(entry.key))
                  Positioned(
                    right: 0,
                    bottom: 0,
                    child: Container(
                      width: 20,
                      height: 20,
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.volume_off_rounded,
                        size: 13,
                        color: AppColors.orangeDark,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      if (_meetPoint != null)
        Marker(
          point: _meetPoint!,
          width: 140,
          height: 68,
          alignment: Alignment.topCenter,
          child: GestureDetector(
            onTap: _meetMenu,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppColors.callBar,
                    borderRadius: BorderRadius.circular(99),
                    boxShadow: const [
                      BoxShadow(color: Color(0x33151B18), blurRadius: 6),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: const [
                      Icon(Icons.flag_rounded, size: 12, color: AppColors.mint),
                      SizedBox(width: 4),
                      Text(
                        'Meet Point',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: AppType.caption,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(
                  Icons.location_on_rounded,
                  color: AppColors.orange,
                  size: 38,
                  semanticLabel: 'Meet point',
                ),
              ],
            ),
          ),
        ),
    ];

    final meet = _meetPoint;
    final meetLine = meet == null
        ? 'Long-press the map to set a meet point'
        : (me == null
            ? 'Meet point set'
            : 'Meet point: ${_distanceText(_metres(me.point, meet))} away');

    final double? lowAccuracy =
        (me != null && me.accuracy > 100) ? me.accuracy : null;
    final activeNav = _navTarget;
    final activeRoute = _activeRoute;
    final navPolylines = <Polyline>[
      if (activeRoute != null && activeRoute.points.length >= 2) ...[
        Polyline(
          points: activeRoute.points,
          color: Colors.white.withValues(alpha: 0.9),
          strokeWidth: 8.5,
        ),
        Polyline(
          points: activeRoute.points,
          color: activeRoute.isOfflineFallback
              ? AppColors.orange
              : AppColors.green,
          strokeWidth: 5,
          pattern: activeRoute.isOfflineFallback
              ? const StrokePattern.dotted()
              : const StrokePattern.solid(),
        ),
      ] else if (me != null && activeNav != null)
        Polyline(
          points: [me.point, activeNav.point],
          color: AppColors.orange,
          strokeWidth: 4,
          pattern: const StrokePattern.dotted(),
        ),
    ];

    return PopScope(
      canPop: !widget.hostedInBackground,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && widget.hostedInBackground) {
          CallSessionHub.minimize();
        }
      },
      child: Scaffold(
      body: Stack(
        children: [
          Positioned.fill(
            child: FlutterMap(
              mapController: _map,
              options: MapOptions(
                initialCenter: const LatLng(20.5937, 78.9629),
                initialZoom: 4.5,
                onLongPress: (_, point) => _confirmMeet(point),
                onPositionChanged: (camera, hasGesture) {
                  if (hasGesture && _follow) {
                    _follow = false;
                    _refresh();
                  }
                },
                onMapReady: () {
                  _mapReady = true;
                  _autoFit();
                },
              ),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'app.circles.talkloc',
                ),
                CircleLayer(circles: circles),
                if (navPolylines.isNotEmpty)
                  PolylineLayer(polylines: navPolylines),
                MarkerLayer(markers: markers),
                RichAttributionWidget(
                  attributions: [
                    TextSourceAttribution('OpenStreetMap contributors'),
                  ],
                ),
              ],
            ),
          ),
          for (final entry in _others.entries)
            if (_offscreenArrow(entry.key, entry.value, me) != null)
              _offscreenArrow(entry.key, entry.value, me)!,
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      _circleButton(
                        widget.hostedInBackground
                            ? Icons.keyboard_arrow_down_rounded
                            : Icons.arrow_back,
                        widget.hostedInBackground ? 'Minimize call' : 'Leave',
                        () {
                          if (widget.hostedInBackground) {
                            CallSessionHub.minimize();
                          } else {
                            Navigator.of(context).pop();
                          }
                        },
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Container(
                          height: 48,
                          padding: const EdgeInsets.fromLTRB(14, 0, 6, 0),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(24),
                            border: Border.all(color: const Color(0xFFE6E4DC)),
                            boxShadow: const [
                              BoxShadow(color: Color(0x1F1B1C19), blurRadius: 10, offset: Offset(0, 2)),
                            ],
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 9,
                                height: 9,
                                decoration: BoxDecoration(
                                  color: _talking
                                      ? AppColors.orange
                                      : (other == null ? AppColors.outline : AppColors.green),
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      partnerName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.ink,
                                      ),
                                    ),
                                    Text(
                                      _talking
                                          ? 'Talking'
                                          : (other != null ? 'Connected · Call Active' : _status),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w600,
                                        color: _talking ? AppColors.orange : AppColors.green,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (widget.hostedInBackground)
                                Material(
                                  color: const Color(0xFFB3261E),
                                  shape: const CircleBorder(),
                                  child: InkWell(
                                    customBorder: const CircleBorder(),
                                    onTap: CallSessionHub.endCurrent,
                                    child: const SizedBox(
                                      width: 34,
                                      height: 34,
                                      child: Icon(Icons.call_end_rounded, color: Colors.white, size: 17),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      _circleButton(Icons.directions, 'Navigate', _navigate),
                      const SizedBox(width: 8),
                      _menuButton(),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ValueListenableBuilder<Ecosystem?>(
                    valueListenable: Ecosystem.current,
                    builder: (context, chosen, _) => Container(
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.94),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: const Color(0xFFE4E2DD)),
                        boxShadow: const [
                          BoxShadow(color: Color(0x161B1C19), blurRadius: 8, offset: Offset(0, 2)),
                        ],
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (final item in <(Ecosystem?, String)>[
                            (null, 'Core'),
                            (Ecosystem.ops, 'Operations'),
                            (Ecosystem.ride, 'Ride'),
                          ])
                            GestureDetector(
                              onTap: () => Ecosystem.choose(item.$1),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 140),
                                padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 6),
                                decoration: BoxDecoration(
                                  color: chosen == item.$1 ? AppColors.greenSoft : Colors.transparent,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  item.$2,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: chosen == item.$1 ? AppColors.onGreenSoft : AppColors.muted,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          // Floating In-App Turn-by-Turn Navigation HUD (replaces Google/Apple Maps)
          if (activeNav != null)
            Positioned(
              left: 12,
              right: 12,
              top: MediaQuery.of(context).padding.top + 66,
              child: InAppNavBanner(
                targetLabel: activeNav.label,
                route: activeRoute,
                loading: _routing,
                mode: _routeMode,
                onModeChange: (m) {
                  setState(() => _routeMode = m);
                  _fetchActiveRoute();
                },
                onShowSteps: () {
                  if (activeRoute != null) {
                    showRouteStepsSheet(
                      context,
                      targetLabel: activeNav.label,
                      route: activeRoute,
                    );
                  }
                },
                onStop: _stopInAppNav,
              ),
            ),
          // Right Floating 3D Isometric Spatial Rail (exact HTML `.map-iso-rail`)
          Positioned(
            right: 12,
            top: MediaQuery.of(context).padding.top + 116,
            child: Column(
              children: [
                _isoRailBtn(
                  asset: AppIso.digipin,
                  badge: 'PIN',
                  onTap: () => showDigipinLookupSheet(context),
                ),
                const SizedBox(height: 10),
                _isoRailBtn(
                  asset: AppIso.safezone,
                  badge: 'ZONES',
                  onTap: _showSafeZonesSheet,
                ),
                const SizedBox(height: 10),
                _isoRailBtn(
                  icon: Icons.speed_rounded,
                  badge: 'NUMS',
                  onTap: () => setState(() => _cockpitOpen = true),
                ),
                const SizedBox(height: 10),
                _isoRailBtn(
                  icon: Icons.center_focus_strong_rounded,
                  badge: 'FIT',
                  onTap: _fitNow,
                ),
              ],
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: Container(
              padding: EdgeInsets.fromLTRB(
                20,
                10,
                20,
                MediaQuery.of(context).padding.bottom + 14,
              ),
              decoration: BoxDecoration(
                color: Ecosystem.current.value == Ecosystem.ride
                    ? (RideKind.current.value == RideKind.bike
                        ? const Color(0xFF161D1A)
                        : (RideKind.current.value == RideKind.trek
                            ? const Color(0xFF0E2B22)
                            : AppColors.cream))
                    : (Ecosystem.isOps ? const Color(0xFFF4F6F5) : AppColors.cream),
                borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
                border: Ecosystem.isOps
                    ? const Border(
                        top: BorderSide(color: AppColors.callBar, width: 2),
                      )
                    : null,
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x28151B18),
                    blurRadius: 28,
                    offset: Offset(0, -8),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => setState(() => _sheetExpanded = !_sheetExpanded),
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Column(
                        children: [
                          Container(
                            width: 40,
                            height: 4,
                            decoration: BoxDecoration(
                              color: const Color(0xFFD6D0C4),
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  activeNav != null && me != null
                                      ? 'Guiding to ${activeNav.label} · ${_distanceText(_metres(me.point, activeNav.point))} ${_compass(Geolocator.bearingBetween(me.lat, me.lng, activeNav.point.latitude, activeNav.point.longitude))}'
                                      : (_isGroup
                                          ? '$liveCount in room · ${_nearestText(me)}'
                                          : (distance == '-' ? meetLine : '$distance · $direction')),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.ink,
                                  ),
                                ),
                              ),
                              if (activeNav != null)
                                TextButton(
                                  onPressed: _stopInAppNav,
                                  child: const Text('Clear'),
                                ),
                              Tooltip(
                                message: _shareLoc ? 'Hide my pin' : 'Share my pin',
                                child: InkWell(
                                  onTap: () => _setShare(!_shareLoc),
                                  borderRadius: BorderRadius.circular(999),
                                  child: Container(
                                    width: 34,
                                    height: 34,
                                    decoration: BoxDecoration(
                                      color: _shareLoc ? AppColors.greenSoft : AppColors.sand,
                                      shape: BoxShape.circle,
                                    ),
                                    child: Icon(
                                      _shareLoc ? Icons.location_on : Icons.location_off_outlined,
                                      size: 17,
                                      color: _shareLoc ? AppColors.green : AppColors.muted,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Tooltip(
                                message: _handsFree ? 'Switch to PTT' : 'Hands-free open mic',
                                child: InkWell(
                                  onTap: () => _setHandsFree(!_handsFree),
                                  borderRadius: BorderRadius.circular(999),
                                  child: Container(
                                    width: 34,
                                    height: 34,
                                    decoration: BoxDecoration(
                                      color: _handsFree ? AppColors.sosTint : AppColors.sand,
                                      shape: BoxShape.circle,
                                    ),
                                    child: Icon(
                                      _handsFree ? Icons.headset_mic_rounded : Icons.headset_mic_outlined,
                                      size: 17,
                                      color: _handsFree ? AppColors.orangeDark : AppColors.muted,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 4),
                              Icon(
                                _sheetExpanded
                                    ? Icons.expand_more_rounded
                                    : Icons.expand_less_rounded,
                                color: AppColors.muted,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (_soloId != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: StampToast(
                        label: 'Voice isolated: ${_nameOf(_soloId!)} · Tap to hear all',
                        icon: Icons.graphic_eq_rounded,
                        background: AppColors.greenSoft,
                        foreground: AppColors.green,
                        onTap: _clearSolo,
                      ),
                    ),
                  if (_sheetExpanded && _others.isNotEmpty)
                    SizedBox(
                      height: 44,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: _others.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 8),
                        itemBuilder: (_, i) {
                          final id = _others.keys.elementAt(i);
                          final muted = _mutedIds.contains(id);
                          final solo = _soloId == id;
                          return TactilePress(
                            onTap: () => _showPersonSheet(id),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10),
                              decoration: BoxDecoration(
                                color: solo
                                    ? AppColors.orange
                                    : (muted ? AppColors.sand : AppColors.greenSoft),
                                borderRadius: BorderRadius.circular(22),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    muted
                                        ? Icons.volume_off_rounded
                                        : (solo
                                            ? Icons.graphic_eq_rounded
                                            : Icons.person_rounded),
                                    size: 16,
                                    color: solo
                                        ? Colors.white
                                        : (muted ? AppColors.muted : AppColors.green),
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    _nameOf(id),
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      color: solo
                                          ? Colors.white
                                          : (muted ? AppColors.muted : AppColors.green),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  if (_connError != null)
                    _banner(
                      _connError!,
                      actionLabel: _connecting ? null : 'Retry connection',
                      onAction: _connecting
                          ? null
                          : () {
                              _giveUp = false;
                              _reconnects = 0;
                              _connError = null;
                              _refresh();
                              _rebuildAndConnect();
                            },
                    ),
                  if (_locError != null) _banner(_locError!),
                  if (_latestOpsBanner != null &&
                      _latestOpsBannerAt != null &&
                      DateTime.now().difference(_latestOpsBannerAt!).inSeconds <
                          18)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: StampToast(
                        label:
                            '${_latestOpsBanner!.isSos ? 'SOS · ' : ''}${_latestOpsBanner!.byName}: ${_latestOpsBanner!.message}',
                        icon: _latestOpsBanner!.isSos
                            ? Icons.emergency_rounded
                            : _latestOpsBanner!.kind == IncidentKind.checkin
                                ? Icons.location_on_outlined
                                : Icons.campaign_outlined,
                        background: _latestOpsBanner!.isSos
                            ? const Color(0xFFFDE4DB)
                            : AppColors.greenSoft,
                        foreground: _latestOpsBanner!.isSos
                            ? AppColors.orangeDark
                            : AppColors.green,
                        onTap: () => showOpsIncidentSheet(
                          context,
                          store: _opsLog,
                          onAck: (inc) =>
                              _setIncidentStatus(inc, IncidentStatus.acked),
                          onResolve: (inc) =>
                              _setIncidentStatus(inc, IncidentStatus.resolved),
                          onClearResolved: () {
                            _opsLog.clearResolved().then((_) => _refresh());
                          },
                        ),
                      ),
                    ),
                  if (Ecosystem.isOps)
                    ValueListenableBuilder<OpsRole>(
                      valueListenable: Ecosystem.opsRole,
                      builder: (context, role, _) =>
                          ValueListenableBuilder<String>(
                        valueListenable: Ecosystem.opsZone,
                        builder: (context, zone, _) =>
                            ValueListenableBuilder<CrowdLevel>(
                          valueListenable: Ecosystem.opsCrowd,
                          builder: (context, crowd, _) => OpsControlStrip(
                            role: role,
                            zone: zone,
                            crowd: crowd,
                            openCount: _opsLog.openCount,
                            hasSos: _opsLog.openSosCount > 0,
                            onOpenCheckIn: () => showOpsCheckInSheet(
                              context,
                              onBroadcast: _sendOpsCheckIn,
                            ),
                            onOpenLog: () => showOpsIncidentSheet(
                              context,
                              store: _opsLog,
                              onAck: (inc) => _setIncidentStatus(
                                inc,
                                IncidentStatus.acked,
                              ),
                              onResolve: (inc) => _setIncidentStatus(
                                inc,
                                IncidentStatus.resolved,
                              ),
                              onClearResolved: () {
                                _opsLog
                                    .clearResolved()
                                    .then((_) => _refresh());
                              },
                              onNewLostPerson: () => showLostPersonSheet(
                                context,
                                defaultZone: Ecosystem.opsZone.value,
                                onSend: _sendLostPerson,
                              ),
                            ),
                            onSos: _sendOpsSos,
                          ),
                        ),
                      ),
                    ),
                  if (Ecosystem.current.value == Ecosystem.ride)
                    ValueListenableBuilder<RideKind>(
                      valueListenable: RideKind.current,
                      builder: (context, kind, _) => RideControlStrip(
                        tracker: _ride,
                        kind: kind,
                        onToggle: () {
                          _ride.active ? _ride.pause() : _ride.start();
                          _refresh();
                        },
                        onEnd: () {
                          _ride.pause();
                          _refresh();
                          showRideSummarySheet(
                            context,
                            tracker: _ride,
                            kind: kind,
                            roomName: partnerName,
                            onReset: () {
                              _ride.reset();
                              _refresh();
                            },
                          );
                        },
                        onSos: () async {
                          _ride.recordSos();
                          final now = DateTime.now().millisecondsSinceEpoch;
                          final me = _me;
                          final inc = OpsIncident(
                            id: 'sos-$now-${_room.localParticipant?.identity ?? 'me'}',
                            kind: IncidentKind.sos,
                            message:
                                'RIDE SOS (${kind.label}) — Immediate help needed',
                            byId: _room.localParticipant?.identity ?? 'me',
                            byName: _myOpsName(),
                            role: OpsRole.volunteer,
                            zone: '${_ride.distanceKm.toStringAsFixed(1)} km',
                            lat: me?.lat,
                            lng: me?.lng,
                            atMs: now,
                          );
                          await _publishOps(inc);
                          _snack('Ride SOS sent to group!');
                        },
                      ),
                    ),
                  if (_sheetExpanded) ...[
                    QuickCalls(onSend: _sendCall),
                    if (lowAccuracy != null)
                      _banner(
                        'Your GPS is only accurate to about '
                        '${lowAccuracy.round()} m, so your pin may be off. '
                        'Go outdoors for a clear sky view, and in the app '
                        'settings turn on "Use precise location".',
                        actionLabel: 'Open app settings',
                        onAction: () => openAppSettings(),
                      ),
                    if (gpsLine.isNotEmpty)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(
                            gpsLine,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.muted,
                            ),
                          ),
                        ),
                      ),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          meetLine,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.muted,
                          ),
                        ),
                      ),
                    ),
                    if (me != null && Digipin.encode(me.lat, me.lng) != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: DigipinChip(
                            code: Digipin.encode(me.lat, me.lng)!,
                            label: 'Me',
                            compact: true,
                            onShare: () => _shareText(
                              'My live PinTalk location · DIGIPIN: ${Digipin.encode(me.lat, me.lng)}',
                            ),
                          ),
                        ),
                      ),
                    const SizedBox(height: 12),
                    if (_isGroup)
                      Row(
                        children: [
                          _tile('In room', '$liveCount'),
                          const SizedBox(width: 8),
                          _tile('Nearest', _nearestText(me)),
                          const SizedBox(width: 8),
                          _tile('Sharing', '${_others.length}'),
                        ],
                      )
                    else
                      Row(
                        children: [
                          _tile('Distance', distance),
                          const SizedBox(width: 8),
                          _tile('Direction', direction),
                          const SizedBox(width: 8),
                          _tile('Updated', updated),
                        ],
                      ),
                  ],
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      SizedBox(width: 64, child: _ringButton(liveCount)),
                      const SizedBox(width: 18),
                      IgnorePointer(
                        ignoring: _handsFree,
                        child: Semantics(
                          button: true,
                          label: 'Talk',
                          hint: 'Hold to talk, tap to toggle',
                          child: Listener(
                            onPointerDown: (_) {
                              _downAt = DateTime.now();
                              _wasTalking = _talking;
                              HapticFeedback.lightImpact();
                              _talk(!_talking);
                            },
                            onPointerUp: (_) {
                              // A quick tap keeps the mic on until the next tap.
                              // Holding longer stops when you let go.
                              final held = DateTime.now().difference(_downAt);
                              if (!_wasTalking &&
                                  held > const Duration(milliseconds: 400)) {
                                HapticFeedback.selectionClick();
                                _talk(false);
                              }
                            },
                            onPointerCancel: (_) {
                              if (!_wasTalking) _talk(false);
                            },
                            child: AnimatedContainer(
                              duration: AppMotion.adapt(context, AppMotion.press),
                              curve: AppMotion.easeOut,
                              width: (_talking || _handsFree) ? 120 : 112,
                              height: (_talking || _handsFree) ? 120 : 112,
                              decoration: BoxDecoration(
                                color: (_talking || _handsFree)
                                    ? AppColors.orangeDark
                                    : AppColors.orange,
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(
                                    color: const Color(0x40B32B00),
                                    blurRadius: (_talking || _handsFree) ? 12 : 0,
                                    spreadRadius:
                                        (_talking || _handsFree) ? 18 : 8,
                                  ),
                                ],
                              ),
                              child: const Icon(
                                Icons.mic_rounded,
                                color: Colors.white,
                                size: 48,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 18),
                      Flexible(
                        child: ConicSosButton(
                          label: 'Hold SOS',
                          onTrigger: () {
                            _sendOpsSos();
                            if (mounted) {
                              setState(() => _sosOverlayOpen = true);
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  LiveVoiceWaveform(active: _talking || _handsFree),
                  const SizedBox(height: 4),
                  Text(
                    _handsFree
                        ? 'Hands-free · mic is open'
                        : (_talking ? 'Release or tap to stop' : 'Tap to talk · hold to PTT'),
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.muted,
                    ),
                  ),
                ],
              ),
            ),
          ),
          // Big Numbers Cockpit Overlay (exact HTML `.cockpit-overlay`)
          if (_cockpitOpen)
            Positioned.fill(
              child: Container(
                color: AppColors.cream,
                padding: EdgeInsets.fromLTRB(
                  24,
                  MediaQuery.of(context).padding.top + 28,
                  24,
                  MediaQuery.of(context).padding.bottom + 28,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'LIVE TELEMETRY',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.9,
                            color: AppColors.inkSubtle,
                          ),
                        ),
                        OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 36),
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                          ),
                          onPressed: () => setState(() => _cockpitOpen = false),
                          child: const Text('Show map',
                              style: TextStyle(fontSize: 12)),
                        ),
                      ],
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _cockpitStat(
                          'TIME',
                          _ride.formattedElapsed(),
                          '',
                          large: true,
                        ),
                        _cockpitStat(
                          'AVG SPEED',
                          _ride.avgSpeedKmh().toStringAsFixed(1),
                          'km/h',
                        ),
                        _cockpitStat(
                          'DISTANCE',
                          _ride.distanceKm.toStringAsFixed(2),
                          'km',
                        ),
                        _cockpitStat(
                          'GAP TO LEAD',
                          distance == '-' ? '0 m' : distance,
                          '',
                          color: AppColors.greenDark,
                        ),
                      ],
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _cockpitCircleBtn(
                          icon: Icons.stop_rounded,
                          onTap: () {
                            _ride.stop();
                            setState(() => _cockpitOpen = false);
                          },
                        ),
                        TactilePress(
                          onTap: () {
                            setState(() {
                              _ride.active
                                  ? _ride.pause()
                                  : _ride.start();
                            });
                          },
                          child: Container(
                            width: 78,
                            height: 78,
                            decoration: const BoxDecoration(
                              color: AppColors.orange,
                              shape: BoxShape.circle,
                              boxShadow: [
                                BoxShadow(
                                  color: Color(0x55B32B00),
                                  blurRadius: 24,
                                  offset: Offset(0, 10),
                                ),
                              ],
                            ),
                            child: Icon(
                              _ride.active
                                  ? Icons.pause_rounded
                                  : Icons.play_arrow_rounded,
                              size: 36,
                              color: Colors.white,
                            ),
                          ),
                        ),
                        _cockpitCircleBtn(
                          icon: Icons.location_on_rounded,
                          onTap: () {
                            if (me != null) _confirmMeet(me.point);
                          },
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          // Full-Screen Terracotta SOS Overlay (exact HTML `.sos-overlay`)
          if (_sosOverlayOpen)
            Positioned.fill(
              child: Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0xFFB32B00), Color(0xFF7F1D00)],
                  ),
                ),
                padding: EdgeInsets.fromLTRB(
                  22,
                  MediaQuery.of(context).padding.top + 36,
                  22,
                  MediaQuery.of(context).padding.bottom + 28,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      children: [
                        Container(
                          width: 68,
                          height: 68,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.16),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.emergency_rounded,
                            color: Colors.white,
                            size: 36,
                          ),
                        ),
                        const SizedBox(height: 16),
                        const Text(
                          'SOS Alert Broadcast',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.5,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Your live pin & DIGIPIN were sent to everyone in this room.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.86),
                            fontSize: 13.5,
                          ),
                        ),
                      ],
                    ),
                    Column(
                      children: [
                        _sosAckCard('Voice channel', 'Priority open'),
                        const SizedBox(height: 10),
                        _sosAckCard(
                          'Room members',
                          '$liveCount notified',
                        ),
                        const SizedBox(height: 10),
                        _sosAckCard(
                          'GPS accuracy',
                          me == null ? 'Acquiring…' : '±${me.accuracy.round()} m',
                        ),
                      ],
                    ),
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: AppColors.orangeDark,
                        ),
                        onPressed: () =>
                            setState(() => _sosOverlayOpen = false),
                        child: const Text(
                          "I'm safe — Resolve SOS",
                          style: TextStyle(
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
        ],
      ),
      ),
    );
  }

  Widget _isoRailBtn({
    String? asset,
    IconData? icon,
    required String badge,
    required VoidCallback onTap,
  }) =>
      TactilePress(
        onTap: onTap,
        child: SizedBox(
          width: 48,
          height: 54,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.topCenter,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.95),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: AppColors.ink.withValues(alpha: 0.08),
                  ),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x18151B18),
                      blurRadius: 10,
                      offset: Offset(0, 3),
                    ),
                  ],
                ),
                child: Center(
                  child: asset != null
                      ? IsoArt(asset: asset, size: 32)
                      : Icon(icon, size: 21, color: AppColors.ink),
                ),
              ),
              Positioned(
                bottom: 0,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                  decoration: BoxDecoration(
                    color: AppColors.callBar,
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(
                    badge,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 8,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.3,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );

  Widget _cockpitStat(
    String label,
    String value,
    String unit, {
    bool large = false,
    Color color = AppColors.ink,
  }) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.8,
                color: AppColors.inkSubtle,
              ),
            ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  value,
                  style: tabularStyle(
                    TextStyle(
                      fontSize: large ? 48 : 36,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -1.4,
                      color: color,
                      height: 1.05,
                    ),
                  ),
                ),
                if (unit.isNotEmpty) ...[
                  const SizedBox(width: 6),
                  Text(
                    unit,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AppColors.inkSubtle,
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      );

  Widget _cockpitCircleBtn({
    required IconData icon,
    required VoidCallback onTap,
  }) =>
      TactilePress(
        onTap: onTap,
        child: Container(
          width: 54,
          height: 54,
          decoration: BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
            border: Border.all(color: AppColors.border, width: 1.5),
            boxShadow: const [
              BoxShadow(
                color: Color(0x14151B18),
                blurRadius: 10,
                offset: Offset(0, 3),
              ),
            ],
          ),
          child: Icon(icon, color: AppColors.ink, size: 22),
        ),
      );

  Widget _sosAckCard(String title, String value) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              title,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
              ),
            ),
            Text(
              value,
              style: tabularStyle(
                const TextStyle(
                  color: Colors.white,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
      );
}
