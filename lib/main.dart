import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';

import 'auth_screens.dart';
import 'backend.dart';
import 'call_session.dart';
import 'ecosystem.dart';
import 'firebase_setup.dart';
import 'onboarding_screen.dart';
import 'privacy.dart';
import 'push.dart';
import 'ride.dart';
import 'talk_screen.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: firebaseOptions);
  await Privacy.load();
  await Ecosystem.load();
  await RideKind.load();
  final onboardingDone = await OnboardingScreen.isDone();
  FirebaseMessaging.onBackgroundMessage(pushBackgroundHandler);
  runApp(PinTalkApp(showOnboarding: !onboardingDone));
}

class PinTalkApp extends StatefulWidget {
  const PinTalkApp({super.key, this.showOnboarding = false});

  final bool showOnboarding;

  @override
  State<PinTalkApp> createState() => _PinTalkAppState();
}

class _PinTalkAppState extends State<PinTalkApp> {
  late bool _showOnboarding = widget.showOnboarding;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'PinTalk',
      navigatorKey: navigatorKey,
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      home: _showOnboarding
          ? OnboardingScreen(
              onFinished: () => setState(() => _showOnboarding = false),
            )
          : const AuthGate(),
      builder: (context, child) {
        return Stack(
          children: [
            if (child != null) child,
            ValueListenableBuilder<HostedCall?>(
              valueListenable: CallSessionHub.hosted,
              builder: (context, call, _) {
                if (call == null) return const SizedBox.shrink();
                return ValueListenableBuilder<bool>(
                  valueListenable: CallSessionHub.minimized,
                  builder: (context, isMin, _) => Offstage(
                    offstage: isMin,
                    child: Navigator(
                      key: ValueKey('callnav_${call.connectionId}'),
                      onGenerateRoute: (_) => MaterialPageRoute<void>(
                        builder: (_) => TalkScreen(
                          key: ValueKey('hosted_${call.connectionId}'),
                          connectionId: call.connectionId,
                          partnerLabel: call.label,
                          openedFrom: call.from,
                          tokenProvider: () => Backend.roomAccess(call.connectionId),
                          hostedInBackground: true,
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ],
        );
      },
    );
  }
}
