import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'theme.dart';

/// A way of using the app. The core is the same; each one adds its own quick calls.
/// To add another ecosystem, add a value here.
enum Ecosystem {
  ride('Ride', 'Cyclists and bikers', Icons.two_wheeler,
      ['Stopping', 'Slow down', 'Regroup', 'Need help']),
  ops('Operations', 'Event and field teams', Icons.support_agent,
      ['On site', 'Need backup', 'Medical needed', 'Crowd building']);

  const Ecosystem(this.title, this.who, this.icon, this.calls);

  final String title;
  final String who;
  final IconData icon;
  final List<String> calls;

  static const _key = 'ecosystem';
  static final ValueNotifier<Ecosystem?> current = ValueNotifier(null);

  static Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    current.value = values.asNameMap()[prefs.getString(_key)];
  }

  static Future<void> choose(Ecosystem? e) async {
    current.value = e;
    final prefs = await SharedPreferences.getInstance();
    e == null ? await prefs.remove(_key) : await prefs.setString(_key, e.name);
  }
}

/// Big one-tap choices. The selected one is tapped again to go back to basic.
class EcosystemPicker extends StatelessWidget {
  const EcosystemPicker({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Ecosystem?>(
      valueListenable: Ecosystem.current,
      builder: (context, chosen, _) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Row(
          children: [
            for (final e in Ecosystem.values)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Material(
                    color: e == chosen ? AppColors.greenSoft : AppColors.sand,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                      side: BorderSide(
                        width: 2,
                        color: e == chosen ? AppColors.green : AppColors.sand,
                      ),
                    ),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(18),
                      onTap: () => Ecosystem.choose(e == chosen ? null : e),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          children: [
                            Icon(e.icon, color: AppColors.green, size: 28),
                            Text(e.title,
                                style: const TextStyle(
                                    color: AppColors.ink,
                                    fontWeight: FontWeight.w700)),
                            Text(e.who,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                    color: AppColors.muted, fontSize: 12)),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// One-tap messages for the chosen ecosystem, shown in a room.
class QuickCalls extends StatelessWidget {
  const QuickCalls({super.key, required this.onSend});

  final ValueChanged<String> onSend;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Ecosystem?>(
      valueListenable: Ecosystem.current,
      builder: (context, e, _) => e == null
          ? const SizedBox.shrink()
          : Wrap(
              spacing: 8,
              alignment: WrapAlignment.center,
              children: [
                for (final call in e.calls)
                  ActionChip(
                    label: Text(call),
                    backgroundColor: AppColors.amberSoft,
                    labelStyle: const TextStyle(color: AppColors.amberInk),
                    onPressed: () => onSend(call),
                  ),
              ],
            ),
    );
  }
}
