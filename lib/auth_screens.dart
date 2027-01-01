import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'backend.dart';
import 'ecosystem.dart';
import 'home_screen.dart';
import 'permissions_screen.dart';
import 'push.dart';
import 'ride.dart';
import 'theme.dart';
import 'ui/tactile.dart';

/// Decides what to show: sign in, finish the profile, or the home screen.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            backgroundColor: AppColors.cream,
            body: Center(child: CircularProgressIndicator(color: AppColors.green)),
          );
        }
        if (snap.data == null) return const SignInScreen();
        return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          stream: Backend.myProfile(),
          builder: (context, profile) {
            if (profile.hasError) {
              return _Problem(
                  text: 'Could not load your profile.\n${profile.error}');
            }
            if (!profile.hasData) {
              return const Scaffold(
                backgroundColor: AppColors.cream,
                body: Center(
                    child: CircularProgressIndicator(color: AppColors.green)),
              );
            }
            final data = profile.data!.data();
            if (data == null) return const ProfileScreen();
            return _PostLoginGate(profile: data);
          },
        );
      },
    );
  }
}

/// Shows the one-time all-in-one Permissions Setup screen after login.
class _PostLoginGate extends StatefulWidget {
  const _PostLoginGate({required this.profile});

  final Map<String, dynamic> profile;

  @override
  State<_PostLoginGate> createState() => _PostLoginGateState();
}

class _PostLoginGateState extends State<_PostLoginGate> {
  bool? _done;

  @override
  void initState() {
    super.initState();
    PermissionsSetupScreen.isDone().then((v) {
      if (mounted) setState(() => _done = v);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_done == null) {
      return const Scaffold(
        backgroundColor: AppColors.cream,
        body: Center(child: CircularProgressIndicator(color: AppColors.green)),
      );
    }
    if (!_done!) {
      return PermissionsSetupScreen(
        onFinished: () => setState(() => _done = true),
      );
    }
    return PushBoot(child: HomeScreen(profile: widget.profile));
  }
}

class _Problem extends StatelessWidget {
  const _Problem({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.cream,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: ErrorStateCard(
            title: 'Profile unavailable',
            body: text,
            onRetry: Backend.signOut,
          ),
        ),
      ),
    );
  }
}

/// Shared 3-column 3D Isometric Lens Picker Grid (exact HTML `.lens-pick-grid`).
class LensPickGrid extends StatelessWidget {
  const LensPickGrid({
    super.key,
    required this.selectedKey,
    required this.onSelect,
  });

  final String selectedKey;
  final ValueChanged<LensSpec> onSelect;

  static Future<void> applyLens(LensSpec lens) async {
    switch (lens.key) {
      case 'ops':
        await Ecosystem.choose(Ecosystem.ops);
      case 'cycle':
        await Ecosystem.choose(Ecosystem.ride);
        await RideKind.choose(RideKind.cycling);
      case 'moto':
        await Ecosystem.choose(Ecosystem.ride);
        await RideKind.choose(RideKind.bike);
      case 'trek':
        await Ecosystem.choose(Ecosystem.ride);
        await RideKind.choose(RideKind.trek);
      default:
        await Ecosystem.choose(null);
    }
  }

  static String currentLensKey() {
    final eco = Ecosystem.current.value;
    if (eco == Ecosystem.ops) return 'ops';
    if (eco == Ecosystem.ride) {
      return switch (RideKind.current.value) {
        RideKind.cycling => 'cycle',
        RideKind.bike => 'moto',
        RideKind.trek => 'trek',
      };
    }
    return 'core';
  }

  @override
  Widget build(BuildContext context) {
    final reduce = AppMotion.reduced(context);
    return GridView.count(
      crossAxisCount: 3,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 8,
      crossAxisSpacing: 8,
      childAspectRatio: 1.08,
      children: [
        for (final lens in LensSpec.all)
          GestureDetector(
            onTap: () {
              HapticFeedback.selectionClick();
              onSelect(lens);
            },
            child: AnimatedContainer(
              duration: Duration(milliseconds: reduce ? 0 : 200),
              curve: AppMotion.spring,
              transform: Matrix4.translationValues(
                  0, (lens.key == selectedKey && !reduce) ? -2 : 0, 0),
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
              decoration: BoxDecoration(
                color: lens.key == selectedKey
                    ? AppColors.greenSoft
                    : Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  width: 1.5,
                  color: lens.key == selectedKey
                      ? AppColors.green
                      : AppColors.border,
                ),
                boxShadow: lens.key == selectedKey
                    ? const [
                        BoxShadow(
                          color: Color(0x180E6B5B),
                          blurRadius: 12,
                          offset: Offset(0, 4),
                        ),
                      ]
                    : const [],
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IsoArt(asset: lens.isoAsset, size: 42),
                  const SizedBox(height: 4),
                  Text(
                    lens.label == 'Run / Trek' ? 'Run/Trek' : lens.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: lens.key == selectedKey
                          ? AppColors.greenDark
                          : AppColors.ink,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// Shared rotating 3D Isometric Hero Stage with radial teal halo ring.
class IsoHeroStage extends StatelessWidget {
  const IsoHeroStage({
    super.key,
    required this.isoAsset,
    this.size = 166,
  });

  final String isoAsset;
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: size * 0.84,
            height: size * 0.84,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  AppColors.greenSoft,
                  Color(0x00E3F1EE),
                ],
                stops: [0.0, 0.72],
              ),
            ),
          ),
          AnimatedSwitcher(
            duration: AppMotion.adapt(context, AppMotion.normal),
            child: IsoArt(
              key: ValueKey(isoAsset),
              asset: isoAsset,
              size: size * 0.86,
              float: true,
            ),
          ),
        ],
      ),
    );
  }
}

InputDecoration _studioInput(String hint, {IconData? icon}) => InputDecoration(
      hintText: hint,
      prefixIcon: icon == null
          ? null
          : Icon(icon, size: 18, color: AppColors.inkSubtle),
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      hintStyle: const TextStyle(color: AppColors.inkSubtle, fontSize: 13.5),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(13),
        borderSide: const BorderSide(color: AppColors.border, width: 1.5),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(13),
        borderSide: const BorderSide(color: AppColors.border, width: 1.5),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(13),
        borderSide: const BorderSide(color: AppColors.green, width: 1.5),
      ),
    );

/// Email and password sign-in / sign-up redesigned to match HTML Screen 1.
class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key});

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  final TextEditingController _email = TextEditingController();
  final TextEditingController _password = TextEditingController();
  bool _creating = false;
  bool _busy = false;
  int _slide = 0;
  String? _message;
  String _selectedLens = LensPickGrid.currentLensKey();

  static const _slides = <(String, String, String)>[
    (
      AppIso.core,
      'Talk & see live pins together',
      'One persistent room for hold-to-talk voice, live GPS, and offline DIGIPIN sharing. Pressing back never drops your call.',
    ),
    (
      AppIso.digipin,
      'Offline 4m × 4m DIGIPIN',
      'Drop, copy, and share precise Indian postal grid pins with zero mobile data required.',
    ),
    (
      AppIso.safezone,
      'Safe Zones & instant SOS',
      'Hold SOS for a haptic ring alert. Know the second someone enters or exits a zone.',
    ),
  ];

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  String _explain(FirebaseAuthException e) {
    switch (e.code) {
      case 'invalid-email':
        return 'That email address does not look right.';
      case 'weak-password':
        return 'Choose a password with at least 6 characters.';
      case 'email-already-in-use':
        return 'This email already has an account. Use Sign in.';
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return 'Email or password is not correct.';
      case 'network-request-failed':
        return 'No internet connection.';
      case 'too-many-requests':
        return 'Too many tries. Wait a few minutes and try again.';
      default:
        return 'Could not continue (${e.code}).';
    }
  }

  Future<void> _submit() async {
    final email = _email.text.trim();
    final password = _password.text;
    if (email.isEmpty || password.isEmpty) {
      setState(() => _message = 'Enter your email and password.');
      return;
    }
    setState(() {
      _busy = true;
      _message = null;
    });
    await LensPickGrid.applyLens(LensSpec.fromKey(_selectedLens));
    try {
      if (_creating) {
        await FirebaseAuth.instance
            .createUserWithEmailAndPassword(email: email, password: password);
      } else {
        await FirebaseAuth.instance
            .signInWithEmailAndPassword(email: email, password: password);
      }
    } on FirebaseAuthException catch (e) {
      _message = _explain(e);
    } catch (e) {
      _message = 'Something went wrong: $e';
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _reset() async {
    final email = _email.text.trim();
    if (email.isEmpty) {
      setState(
          () => _message = 'Type your email first, then tap Forgot password.');
      return;
    }
    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(email: email);
      setState(() =>
          _message = 'If this email has an account, a reset link was sent.');
    } on FirebaseAuthException catch (e) {
      setState(() => _message = _explain(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final cur = _slides[_slide];
    final heroAsset = _slide == 0
        ? LensSpec.fromKey(_selectedLens).isoAsset
        : cur.$1;
    final reduce = AppMotion.reduced(context);

    return Scaffold(
      backgroundColor: AppColors.cream,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 28),
          children: [
            // Hero stage + animated pill dots
            Column(
              children: [
                GestureDetector(
                  onTap: () =>
                      setState(() => _slide = (_slide + 1) % _slides.length),
                  child: IsoHeroStage(isoAsset: heroAsset, size: 164),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var i = 0; i < _slides.length; i++)
                      GestureDetector(
                        onTap: () => setState(() => _slide = i),
                        child: AnimatedContainer(
                          duration: Duration(milliseconds: reduce ? 0 : 240),
                          curve: AppMotion.spring,
                          margin: const EdgeInsets.symmetric(horizontal: 3),
                          width: i == _slide ? 22 : 7,
                          height: 7,
                          decoration: BoxDecoration(
                            color: i == _slide
                                ? AppColors.green
                                : AppColors.border,
                            borderRadius: BorderRadius.circular(99),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  cur.$2,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.6,
                    color: AppColors.ink,
                  ),
                ),
                const SizedBox(height: 6),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 310),
                  child: Text(
                    cur.$3,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 12.5,
                      height: 1.45,
                      color: AppColors.muted,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            const Text(
              'PICK YOUR PINTALK ECOSYSTEM',
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.7,
                color: AppColors.inkSubtle,
              ),
            ),
            const SizedBox(height: 8),
            LensPickGrid(
              selectedKey: _selectedLens,
              onSelect: (lens) {
                setState(() {
                  _selectedLens = lens.key;
                  _slide = 0;
                });
                LensPickGrid.applyLens(lens);
              },
            ),
            const SizedBox(height: 12),
            // Crisp white rounded auth card
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppColors.border),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x0A151B18),
                    blurRadius: 12,
                    offset: Offset(0, 3),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    autocorrect: false,
                    decoration:
                        _studioInput('Email address', icon: Icons.mail_outline),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _password,
                    obscureText: true,
                    decoration: _studioInput(
                      'Password (6+ chars)',
                      icon: Icons.lock_outline_rounded,
                    ),
                    onSubmitted: (_) => _submit(),
                  ),
                  if (_message != null) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 8),
                      decoration: BoxDecoration(
                        color: AppColors.sosTint,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        _message!,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppColors.orangeDark,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  TactilePress(
                    onTap: _busy ? null : _submit,
                    child: Container(
                      height: 48,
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
                      child: Center(
                        child: _busy
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.2,
                                  color: Colors.white,
                                ),
                              )
                            : Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    _creating
                                        ? 'Create Account'
                                        : 'Enter Circles',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  const Icon(Icons.arrow_forward_rounded,
                                      color: Colors.white, size: 17),
                                ],
                              ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      TextButton(
                        onPressed: () => setState(() {
                          _creating = !_creating;
                          _message = null;
                        }),
                        child: Text(
                          _creating
                              ? 'I have an account'
                              : 'Create account',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.greenDark,
                          ),
                        ),
                      ),
                      if (!_creating)
                        TextButton(
                          onPressed: _reset,
                          child: const Text(
                            'Forgot password?',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.inkSubtle,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Shown once after the first sign-up: pick a name, username, and starting lens.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final TextEditingController _name = TextEditingController();
  final TextEditingController _username = TextEditingController();
  String _selectedLens = LensPickGrid.currentLensKey();
  bool _busy = false;
  String? _message;

  @override
  void dispose() {
    _name.dispose();
    _username.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _message = null;
    });
    await LensPickGrid.applyLens(LensSpec.fromKey(_selectedLens));
    final problem = await Backend.createProfile(_name.text, _username.text);
    if (mounted) {
      setState(() {
        _busy = false;
        _message = problem;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final lens = LensSpec.fromKey(_selectedLens);
    return Scaffold(
      backgroundColor: AppColors.cream,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
          children: [
            Center(child: IsoHeroStage(isoAsset: lens.isoAsset, size: 148)),
            const SizedBox(height: 8),
            const Text(
              'Choose how people find you',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.5,
                color: AppColors.ink,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Friends add your @handle. Nobody sees your live location until you accept and enable sharing.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12.5,
                height: 1.45,
                color: AppColors.muted,
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'DEFAULT ECOSYSTEM',
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.7,
                color: AppColors.inkSubtle,
              ),
            ),
            const SizedBox(height: 8),
            LensPickGrid(
              selectedKey: _selectedLens,
              onSelect: (l) => setState(() => _selectedLens = l.key),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: _name,
                    decoration:
                        _studioInput('Display name', icon: Icons.person_outline),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _username,
                    autocorrect: false,
                    decoration: _studioInput(
                      '@username (letters, numbers, _)',
                      icon: Icons.alternate_email_rounded,
                    ),
                  ),
                  if (_message != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      _message!,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.orangeDark,
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  TactilePress(
                    onTap: _busy ? null : _save,
                    child: Container(
                      height: 48,
                      decoration: BoxDecoration(
                        color: AppColors.green,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Center(
                        child: Text(
                          _busy ? 'Saving…' : 'Enter Circles →',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: Backend.signOut,
                    child: const Text(
                      'Use a different account',
                      style: TextStyle(color: AppColors.inkSubtle, fontSize: 12),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
