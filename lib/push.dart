import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_callkit_incoming/entities/entities.dart';
import 'package:flutter_callkit_incoming/flutter_callkit_incoming.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'backend.dart';
import 'firebase_setup.dart';
import 'talk_screen.dart';
import 'theme.dart';

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

/// Runs when a message arrives and the app is closed or in the background.
@pragma('vm:entry-point')
Future<void> pushBackgroundHandler(RemoteMessage message) async {
  try {
    await Firebase.initializeApp(options: firebaseOptions);
  } catch (_) {}
  await Push.handleData(message.data);
}

/// Incoming-call ringing, "declined" notices and the phone's notification address.
class Push {
  static final StreamController<String> _declined =
      StreamController<String>.broadcast();
  static final StreamController<MissedCallNotice> _missed =
      StreamController<MissedCallNotice>.broadcast();

  /// Connection ids of calls that the other person declined.
  static Stream<String> get declined => _declined.stream;

  /// Live stream of missed calls / unanswered rings so HomeScreen updates
  /// immediately without restarting the app.
  static Stream<MissedCallNotice> get missed => _missed.stream;

  /// Most recent missed call notice seen in this session (for instant badge/banner).
  static final ValueNotifier<MissedCallNotice?> latestMissed = ValueNotifier(null);

  static Map<String, dynamic>? _pendingAccept;
  static bool _started = false;
  static String? _lastAcceptedCallId;
  static String? _lastDeclinedCallId;

  static Future<void> handleData(Map<String, dynamic> data) async {
    final type = data['type']?.toString();
    if (type == 'call') {
      await _showIncomingCall(data);
    } else if (type == 'cancel') {
      await FlutterCallkitIncoming.endAllCalls();
      final id = data['connectionId']?.toString() ?? '';
      final who = data['callerName']?.toString() ?? 'Someone';
      if (id.isNotEmpty) {
        final notice = MissedCallNotice(
          connectionId: id,
          callerName: who,
          at: DateTime.now(),
        );
        latestMissed.value = notice;
        _missed.add(notice);
        showBanner('Missed call from $who', onTap: () => openFromNudge(data));
      }
    } else if (type == 'nudge') {
      // Foreground only: in the background the phone shows the notification itself.
      final who = data['callerName']?.toString() ?? 'Someone';
      showBanner('$who wants to talk to you', onTap: () => openFromNudge(data));
    } else if (type == 'declined') {
      final id = data['connectionId']?.toString();
      if (id != null) _declined.add(id);
    } else if (type == 'geofence') {
      final msg = data['message']?.toString() ?? 'Geofence alert';
      showBanner(msg, onTap: () => openFromNudge(data));
    }
  }

  static Future<void> _showIncomingCall(Map<String, dynamic> data) async {
    final caller = data['callerName']?.toString() ?? 'Someone';
    final callId =
        data['callId']?.toString() ?? DateTime.now().millisecondsSinceEpoch.toString();
    final params = CallKitParams(
      id: callId,
      nameCaller: caller,
      appName: 'PinTalk',
      handle: 'PinTalk call',
      type: 0,
      duration: 30000,
      textAccept: 'Accept',
      textDecline: 'Decline',
      missedCallNotification: NotificationParams(
        showNotification: true,
        isShowCallback: false,
        subtitle: 'Missed call',
      ),
      extra: <String, dynamic>{
        'connectionId': data['connectionId']?.toString() ?? '',
        'callerName': caller,
      },
      android: AndroidParams(
        isCustomNotification: true,
        isShowLogo: false,
        ringtonePath: 'system_ringtone_default',
        backgroundColor: '#0A4F45',
        actionColor: '#E4571A',
        textColor: '#FFFFFF',
        incomingCallNotificationChannelName: 'PinTalk calls',
        missedCallNotificationChannelName: 'Missed calls',
      ),
    );
    await FlutterCallkitIncoming.showCallkitIncoming(params);
  }

  /// Call once after sign-in.
  static Future<void> start() async {
    if (_started) return;
    _started = true;

    FirebaseMessaging.onMessage.listen((m) => handleData(m.data));
    FirebaseMessaging.onMessageOpenedApp.listen((m) {
      if (m.data['type'] == 'nudge') openFromNudge(m.data);
    });
    FlutterCallkitIncoming.onEvent.listen(_onCallEvent);

    try {
      final fm = FirebaseMessaging.instance;
      await fm.requestPermission();
      final token = await fm.getToken();
      if (token != null) await Backend.saveToken(token);
      fm.onTokenRefresh.listen((t) {
        if (FirebaseAuth.instance.currentUser != null) Backend.saveToken(t);
      });
    } catch (_) {}

    // Opened by tapping a nudge notification while the app was closed.
    try {
      final first = await FirebaseMessaging.instance.getInitialMessage();
      if (first != null && first.data['type'] == 'nudge') {
        Future<void>.delayed(const Duration(milliseconds: 600), () => openFromNudge(first.data));
      }
    } catch (_) {}

    // The app may have been opened by tapping Accept on the call screen.
    try {
      final calls = await FlutterCallkitIncoming.activeCalls();
      if (calls is List && calls.isNotEmpty) {
        final first = Map<String, dynamic>.from(calls.first as Map);
        if (first['isAccepted'] == true) {
          final extra = Map<String, dynamic>.from((first['extra'] as Map?) ?? {});
          _pendingAccept = extra;
        }
      }
    } catch (_) {}
    flushPending();
    await _offerCallSetup();
  }

  static Future<void> _onCallEvent(CallEvent? event) async {
    if (event == null) return;
    final body = event.body is Map
        ? Map<String, dynamic>.from(event.body as Map)
        : <String, dynamic>{};
    final extra = Map<String, dynamic>.from((body['extra'] as Map?) ?? {});
    final callId = body['id']?.toString() ?? '';
    final connId = extra['connectionId']?.toString() ?? '';
    final caller = extra['callerName']?.toString() ?? 'Someone';

    if (event.event == Event.actionCallAccept) {
      _lastAcceptedCallId = callId;
      if (latestMissed.value?.connectionId == connId) {
        latestMissed.value = null;
      }
      _pendingAccept = extra;
      flushPending();
      await FlutterCallkitIncoming.endAllCalls();
    } else if (event.event == Event.actionCallDecline) {
      _lastDeclinedCallId = callId;
      if (connId.isNotEmpty && !Backend.isCircleRoom(connId)) {
        Backend.ring(connId, 'decline');
      }
    } else if (event.event == Event.actionCallTimeout ||
        (event.event == Event.actionCallEnded &&
            callId != _lastAcceptedCallId &&
            callId != _lastDeclinedCallId)) {
      if (connId.isNotEmpty) {
        final notice = MissedCallNotice(
          connectionId: connId,
          callerName: caller,
          at: DateTime.now(),
        );
        latestMissed.value = notice;
        _missed.add(notice);
        showBanner(
          'Missed call from $caller',
          onTap: () => openFromNudge(<String, dynamic>{
            'connectionId': connId,
            'callerName': caller,
          }),
        );
      }
    }
  }

  static void clearMissedFor(String connectionId) {
    if (latestMissed.value?.connectionId == connectionId) {
      latestMissed.value = null;
    }
  }

  /// Opens the talk screen for an accepted call, once the app is ready.
  static void flushPending() {
    final extra = _pendingAccept;
    if (extra == null) return;
    final id = extra['connectionId']?.toString() ?? '';
    final nav = navigatorKey.currentState;
    if (id.isEmpty || nav == null || FirebaseAuth.instance.currentUser == null) {
      return;
    }
    _pendingAccept = null;
    final name = extra['callerName']?.toString();
    TalkScreen.open(nav, connectionId: id, label: name, from: 'accept');
  }

  /// A green bar that slides in from the top of the app (nudges while the app is open).
  static void showBanner(String text, {VoidCallback? onTap}) {
    final overlay = navigatorKey.currentState?.overlay;
    if (overlay == null) return;
    late OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) => _GreenBar(
        text: text,
        onTap: onTap,
        onDone: () {
          if (entry.mounted) entry.remove();
        },
      ),
    );
    overlay.insert(entry);
  }

  /// Opens the room for a tapped nudge notification or banner.
  static void openFromNudge(Map<String, dynamic> data) {
    final id = data['connectionId']?.toString() ?? '';
    final nav = navigatorKey.currentState;
    if (id.isEmpty || nav == null || FirebaseAuth.instance.currentUser == null) return;
    TalkScreen.open(nav,
        connectionId: id, label: data['callerName']?.toString(), from: 'notification');
  }

  static const MethodChannel _native = MethodChannel('pintalk/native');

  /// Once per install: explain the phone settings that let a call ring on the lock screen.
  static Future<void> _offerCallSetup() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool('call_setup_shown') == true) return;
      final ctx = navigatorKey.currentContext;
      if (ctx == null || !ctx.mounted) return;

      var brand = '';
      try {
        brand = ((await _native.invokeMethod<String>('manufacturer')) ?? '')
            .toLowerCase();
      } catch (_) {}
      var canFull = true;
      try {
        canFull = (await _native.invokeMethod<bool>('canFullScreen')) ?? true;
      } catch (_) {}

      String extra = '';
      if (brand.contains('xiaomi') ||
          brand.contains('redmi') ||
          brand.contains('poco')) {
        extra = '\n\nOn Xiaomi: in App settings > Other permissions, switch ON '
            '"Display pop-up windows while running in the background" and '
            '"Show on lock screen".';
      } else if (brand.contains('oppo') ||
          brand.contains('realme') ||
          brand.contains('oneplus')) {
        extra = '\n\nOn Oppo and Realme: in App settings, switch ON '
            '"Floating windows" or "Display over other apps", and allow '
            'notifications on the lock screen.';
      } else if (brand.contains('vivo') || brand.contains('iqoo')) {
        extra = '\n\nOn Vivo: in App settings > Permissions, allow '
            '"Display pop-up windows while running in the background" and '
            '"Lock screen notifications".';
      } else if (brand.contains('huawei') || brand.contains('honor')) {
        extra = '\n\nOn Huawei and Honor: allow notifications on the lock '
            'screen and "Floating windows" in App settings.';
      }

      await showDialog<void>(
        context: ctx,
        builder: (d) => AlertDialog(
          title: const Text('Let calls ring on your lock screen'),
          content: SingleChildScrollView(
            child: Text(
              'When a friend taps Talk, PinTalk rings like a phone call, even '
              'with the screen off. Your phone may need permission to show '
              'the call screen over the lock screen.$extra',
              style: const TextStyle(height: 1.4),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () async {
                if (!canFull) {
                  try {
                    await _native.invokeMethod<void>('openFullScreenSettings');
                    return;
                  } catch (_) {}
                }
                await openAppSettings();
              },
              child: const Text('Open settings'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: AppColors.orange),
              onPressed: () => Navigator.of(d).pop(),
              child: const Text('Done'),
            ),
          ],
        ),
      );
      await prefs.setBool('call_setup_shown', true);
    } catch (_) {}
  }
}

/// Starts the call listeners once the user is signed in and on the home screen.
class PushBoot extends StatefulWidget {
  const PushBoot({super.key, required this.child});

  final Widget child;

  @override
  State<PushBoot> createState() => _PushBootState();
}

class _PushBootState extends State<PushBoot> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => Push.start());
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class MissedCallNotice {
  const MissedCallNotice({
    required this.connectionId,
    required this.callerName,
    required this.at,
  });

  final String connectionId;
  final String callerName;
  final DateTime at;
}

class _GreenBar extends StatefulWidget {
  const _GreenBar({required this.text, required this.onDone, this.onTap});

  final String text;
  final VoidCallback onDone;
  final VoidCallback? onTap;

  @override
  State<_GreenBar> createState() => _GreenBarState();
}

class _GreenBarState extends State<_GreenBar> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 280),
  );
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _c.forward();
    _timer = Timer(const Duration(seconds: 7), _close);
  }

  Future<void> _close() async {
    _timer?.cancel();
    if (!mounted) return;
    await _c.reverse();
    widget.onDone();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: SlideTransition(
        position: Tween<Offset>(begin: const Offset(0, -1), end: Offset.zero)
            .animate(CurvedAnimation(parent: _c, curve: Curves.easeOut)),
        child: Material(
          color: const Color(0xFF0B6B5D),
          elevation: 8,
          child: SafeArea(
            bottom: false,
            child: InkWell(
              onTap: () {
                _close();
                widget.onTap?.call();
              },
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                child: Row(
                  children: [
                    const Icon(Icons.waving_hand, color: Colors.white),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        widget.text,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const Text('Open',
                        style: TextStyle(
                            color: Colors.white, fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
