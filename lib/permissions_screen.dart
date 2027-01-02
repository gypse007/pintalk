import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'theme.dart';
import 'ui/tactile.dart';

/// Post-login all-in-one permissions & device setup screen.
/// Shown once after sign-in so users never miss a setting for background calls,
/// live pins, Safe Zone alerts, or the floating island.
class PermissionsSetupScreen extends StatefulWidget {
  const PermissionsSetupScreen({super.key, required this.onFinished});

  static const String prefsKey = 'permissions_setup_done';
  final VoidCallback onFinished;

  static Future<bool> isDone() async {
    final p = await SharedPreferences.getInstance();
    return p.getBool(prefsKey) ?? false;
  }

  static Future<void> markDone() async {
    final p = await SharedPreferences.getInstance();
    await p.setBool(prefsKey, true);
  }

  @override
  State<PermissionsSetupScreen> createState() => _PermissionsSetupScreenState();
}

class _PermissionsSetupScreenState extends State<PermissionsSetupScreen>
    with WidgetsBindingObserver {
  static const _native = MethodChannel('pintalk/native');

  bool _loc = false;
  bool _locBg = false;
  bool _mic = false;
  bool _notif = false;
  bool _island = false;
  bool _battery = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _checkAll();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _checkAll();
    }
  }

  Future<void> _checkAll() async {
    final loc = await Permission.locationWhenInUse.isGranted;
    final locBg = await Permission.locationAlways.isGranted;
    final mic = await Permission.microphone.isGranted;
    final notif = await Permission.notification.isGranted;
    final battery = await Permission.ignoreBatteryOptimizations.isGranted;
    bool island = false;
    try {
      island = await _native.invokeMethod<bool>('islandAllowed') ?? false;
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _loc = loc;
      _locBg = locBg;
      _mic = mic;
      _notif = notif;
      _island = island;
      _battery = battery;
    });
  }

  Future<void> _request(Permission p) async {
    HapticFeedback.selectionClick();
    final st = await p.request();
    if (st.isPermanentlyDenied) {
      await openAppSettings();
    }
    await _checkAll();
  }

  Future<void> _requestIsland() async {
    HapticFeedback.selectionClick();
    try {
      await _native.invokeMethod<void>('islandPermission');
    } catch (_) {
      await openAppSettings();
    }
  }

  Future<void> _finish() async {
    HapticFeedback.mediumImpact();
    await PermissionsSetupScreen.markDone();
    if (mounted) widget.onFinished();
  }

  int get _coreDoneCount =>
      [_loc, _locBg, _mic, _notif, _battery].where((e) => e).length;

  @override
  Widget build(BuildContext context) {
    final progress = _coreDoneCount / 5.0;
    return Scaffold(
      body: AmbientBackdrop(
        child: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(
                    AppGrid.s2,
                    AppGrid.s2,
                    AppGrid.s2,
                    AppGrid.s2,
                  ),
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Quick Setup',
                          style: TextStyle(
                            fontSize: AppType.display,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.6,
                            color: AppColors.ink,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: _coreDoneCount == 5
                                ? AppColors.green
                                : AppColors.greenSoft,
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: Text(
                            '$_coreDoneCount / 5 ready',
                            style: tabularStyle(
                              TextStyle(
                                fontSize: AppType.caption,
                                fontWeight: FontWeight.w800,
                                color: _coreDoneCount == 5
                                    ? Colors.white
                                    : AppColors.greenDark,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppGrid.s1),
                    const Text(
                      'Enable these once so calls never drop, Safe Zones alert on time, and live pins stay accurate.',
                      style: TextStyle(
                        fontSize: AppType.body,
                        height: 1.45,
                        color: AppColors.muted,
                      ),
                    ),
                    const SizedBox(height: AppGrid.s2),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(99),
                      child: LinearProgressIndicator(
                        value: progress,
                        minHeight: 8,
                        backgroundColor: AppColors.sand,
                        valueColor: const AlwaysStoppedAnimation(AppColors.green),
                      ),
                    ),
                    const SizedBox(height: AppGrid.s3),
                    _permCard(
                      icon: Icons.mic_rounded,
                      title: 'Microphone',
                      subtitle: 'Hold-to-talk voice & hands-free calls',
                      granted: _mic,
                      onTap: () => _request(Permission.microphone),
                    ),
                    const SizedBox(height: AppGrid.s1),
                    _permCard(
                      icon: Icons.location_on_rounded,
                      title: 'Precise Location',
                      subtitle: 'Share live pin & accurate routing',
                      granted: _loc,
                      onTap: () => _request(Permission.locationWhenInUse),
                    ),
                    const SizedBox(height: AppGrid.s1),
                    _permCard(
                      icon: Icons.radar_rounded,
                      title: 'Background Location',
                      subtitle: 'Keep Safe Zone entry & exit alerts active',
                      granted: _locBg,
                      onTap: () => _request(Permission.locationAlways),
                    ),
                    const SizedBox(height: AppGrid.s1),
                    _permCard(
                      icon: Icons.notifications_active_rounded,
                      title: 'Notifications',
                      subtitle: 'Incoming rings, nudges & geofence alerts',
                      granted: _notif,
                      onTap: () => _request(Permission.notification),
                    ),
                    const SizedBox(height: AppGrid.s1),
                    _permCard(
                      icon: Icons.layers_rounded,
                      title: 'Floating Call Island (Optional)',
                      subtitle: 'Skip if your phone hides overlays',
                      granted: _island,
                      onTap: _requestIsland,
                    ),
                    const SizedBox(height: AppGrid.s1),
                    _permCard(
                      icon: Icons.battery_charging_full_rounded,
                      title: 'Unrestricted Battery',
                      subtitle: 'Prevent Android from killing active calls',
                      granted: _battery,
                      onTap: () =>
                          _request(Permission.ignoreBatteryOptimizations),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppGrid.s2,
                  AppGrid.s1,
                  AppGrid.s2,
                  AppGrid.s2,
                ),
                child: Column(
                  children: [
                    TactilePress(
                      onTap: _finish,
                      child: Container(
                        height: 52,
                        width: double.infinity,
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
                        child: const Center(
                          child: Text(
                            'Continue to PinTalk →',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: AppType.title,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: AppGrid.s1),
                    TextButton(
                      onPressed: _finish,
                      child: const Text(
                        'Set up later in Profile',
                        style: TextStyle(
                          fontSize: AppType.caption,
                          fontWeight: FontWeight.w600,
                          color: AppColors.inkSubtle,
                        ),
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
  }

  Widget _permCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required bool granted,
    required VoidCallback onTap,
  }) =>
      TactilePress(
        onTap: granted ? null : onTap,
        child: GlassCard(
          padding: const EdgeInsets.all(AppGrid.s2),
          radius: 20,
          tint: granted
              ? AppColors.greenSoft.withValues(alpha: 0.82)
              : Colors.white.withValues(alpha: 0.82),
          borderColor: granted ? AppColors.greenBorder : Colors.white,
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: granted ? AppColors.green : AppColors.sand,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  granted ? Icons.check_rounded : icon,
                  color: granted ? Colors.white : AppColors.ink,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: AppType.title,
                        fontWeight: FontWeight.w700,
                        color: AppColors.ink,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontSize: AppType.caption,
                        color: AppColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppGrid.s1),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: granted ? Colors.white : AppColors.green,
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text(
                  granted ? 'Enabled' : 'Allow',
                  style: TextStyle(
                    fontSize: AppType.caption,
                    fontWeight: FontWeight.w800,
                    color: granted ? AppColors.greenDark : Colors.white,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
}
