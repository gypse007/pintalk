import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme.dart';

/// Tactile press wrapper inspired by devl.dev spring interactions.
/// Gives immediate scale + haptic feedback so buttons feel unmistakable.
class TactilePress extends StatefulWidget {
  const TactilePress({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.scale = 0.96,
    this.haptic = true,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double scale;
  final bool haptic;

  @override
  State<TactilePress> createState() => _TactilePressState();
}

class _TactilePressState extends State<TactilePress> {
  bool _down = false;

  void _setDown(bool v) {
    if (_down == v || !mounted) return;
    setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final enabled = widget.onTap != null || widget.onLongPress != null;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: enabled ? (_) => _setDown(true) : null,
      onTapUp: enabled ? (_) => _setDown(false) : null,
      onTapCancel: enabled ? () => _setDown(false) : null,
      onTap: widget.onTap == null
          ? null
          : () {
              if (widget.haptic) HapticFeedback.selectionClick();
              widget.onTap!();
            },
      onLongPress: widget.onLongPress == null
          ? null
          : () {
              if (widget.haptic) HapticFeedback.heavyImpact();
              widget.onLongPress!();
            },
      child: AnimatedScale(
        scale: (_down && !reduce) ? widget.scale : 1.0,
        duration: reduce ? Duration.zero : AppMotion.press,
        curve: AppMotion.easeOut,
        child: widget.child,
      ),
    );
  }
}

/// Fluid sliding pill selector (devl.dev liquid segment feel) in AppColors.
class LiquidSegmentBar extends StatelessWidget {
  const LiquidSegmentBar({
    super.key,
    required this.labels,
    required this.selected,
    required this.onSelected,
    this.height = 42,
    this.activeColor = Colors.white,
    this.activeTextColor = AppColors.green,
    this.trackColor = AppColors.sand,
  });

  final List<String> labels;
  final int selected;
  final ValueChanged<int> onSelected;
  final double height;
  final Color activeColor;
  final Color activeTextColor;
  final Color trackColor;

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return Container(
      height: height,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: trackColor,
        borderRadius: BorderRadius.circular(height / 2),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final count = labels.length;
          final segWidth = count == 0 ? 0.0 : constraints.maxWidth / count;
          return Stack(
            children: [
              AnimatedPositioned(
                duration: Duration(milliseconds: reduce ? 0 : 240),
                curve: Curves.easeOutBack,
                left: selected * segWidth,
                top: 0,
                bottom: 0,
                width: segWidth,
                child: Container(
                  decoration: BoxDecoration(
                    color: activeColor,
                    borderRadius: BorderRadius.circular((height - 8) / 2),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x1814201F),
                        blurRadius: 8,
                        offset: Offset(0, 2),
                      ),
                    ],
                  ),
                ),
              ),
              Row(
                children: [
                  for (var i = 0; i < count; i++)
                    Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () {
                          if (i != selected) {
                            HapticFeedback.selectionClick();
                            onSelected(i);
                          }
                        },
                        child: Center(
                          child: AnimatedDefaultTextStyle(
                            duration: Duration(milliseconds: reduce ? 0 : 180),
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: i == selected
                                  ? FontWeight.w800
                                  : FontWeight.w600,
                              color: i == selected
                                  ? activeTextColor
                                  : AppColors.muted,
                            ),
                            child: Text(
                              labels[i],
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

/// RareUI-inspired breathing status orb for live indicators and active alerts.
class PulseOrb extends StatefulWidget {
  const PulseOrb({
    super.key,
    required this.color,
    this.size = 10,
    this.active = true,
  });

  final Color color;
  final double size;
  final bool active;

  @override
  State<PulseOrb> createState() => _PulseOrbState();
}

class _PulseOrbState extends State<PulseOrb>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );

  @override
  void initState() {
    super.initState();
    if (widget.active) _ctrl.repeat();
  }

  @override
  void didUpdateWidget(PulseOrb oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !_ctrl.isAnimating) {
      _ctrl.repeat();
    } else if (!widget.active && _ctrl.isAnimating) {
      _ctrl.stop();
      _ctrl.value = 0;
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final box = widget.size * 2.2;
    return SizedBox(
      width: box,
      height: box,
      child: AnimatedBuilder(
        animation: _ctrl,
        builder: (context, _) {
          final t = reduce ? 0.0 : _ctrl.value;
          return Stack(
            alignment: Alignment.center,
            children: [
              if (widget.active && !reduce)
                Container(
                  width: widget.size + (box - widget.size) * t,
                  height: widget.size + (box - widget.size) * t,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: widget.color.withValues(alpha: (1 - t) * 0.35),
                  ),
                ),
              Container(
                width: widget.size,
                height: widget.size,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: widget.color,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Ink-stamp confirmation / alert pill (devl.dev stamp aesthetic).
class StampToast extends StatelessWidget {
  const StampToast({
    super.key,
    required this.label,
    required this.icon,
    this.background = AppColors.amberSoft,
    this.foreground = AppColors.amberInk,
    this.onTap,
  });

  final String label;
  final IconData icon;
  final Color background;
  final Color foreground;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final content = Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: foreground.withValues(alpha: 0.22),
          width: 1.5,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x1414201F),
            blurRadius: 10,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: foreground),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: foreground,
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.1,
              ),
            ),
          ),
        ],
      ),
    );
    return onTap == null ? content : TactilePress(onTap: onTap, child: content);
  }
}

/// Tactile selection card for choosing an ecosystem mode.
class EcoCard extends StatelessWidget {
  const EcoCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.selected,
    required this.onTap,
    this.badge,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;
  final String? badge;

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return TactilePress(
      onTap: onTap,
      scale: 0.97,
      child: AnimatedContainer(
        duration: Duration(milliseconds: reduce ? 0 : 200),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        decoration: BoxDecoration(
          color: selected ? AppColors.greenSoft : AppColors.sand,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            width: selected ? 2 : 1.5,
            color: selected ? AppColors.green : const Color(0xFFE3DED2),
          ),
          boxShadow: selected
              ? const [
                  BoxShadow(
                    color: Color(0x180B6B5D),
                    blurRadius: 12,
                    offset: Offset(0, 4),
                  ),
                ]
              : const [],
        ),
        child: Row(
          children: [
            AnimatedContainer(
              duration: Duration(milliseconds: reduce ? 0 : 200),
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: selected ? AppColors.green : Colors.white,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                icon,
                color: selected ? Colors.white : AppColors.green,
                size: 20,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.ink,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      if (badge != null) ...[
                        const SizedBox(width: 5),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 1.5,
                          ),
                          decoration: BoxDecoration(
                            color: selected
                                ? AppColors.orange
                                : AppColors.amberSoft,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            badge!,
                            style: TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w800,
                              color: selected
                                  ? Colors.white
                                  : AppColors.amberInk,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 1),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.muted,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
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

/// Hold-to-confirm SOS button with conic ring fill + escalating haptics so
/// field teams never trigger a false alarm. Releasing early cancels cleanly.
class HoldSosButton extends StatefulWidget {
  const HoldSosButton({
    super.key,
    required this.onTrigger,
    this.label = 'HOLD SOS',
  });

  final VoidCallback onTrigger;
  final String label;

  @override
  State<HoldSosButton> createState() => _HoldSosButtonState();
}

class _HoldSosButtonState extends State<HoldSosButton>
    with SingleTickerProviderStateMixin {
  int _lastStep = 0;

  late final AnimationController _fill = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 950),
  )
    ..addListener(() {
      final step = (_fill.value * 4).floor();
      if (step > _lastStep && step < 4) {
        _lastStep = step;
        if (step == 1) {
          HapticFeedback.lightImpact();
        } else if (step == 2) {
          HapticFeedback.mediumImpact();
        } else {
          HapticFeedback.heavyImpact();
        }
      }
    })
    ..addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        HapticFeedback.heavyImpact();
        _lastStep = 0;
        _fill.reset();
        widget.onTrigger();
      }
    });

  @override
  void dispose() {
    _fill.dispose();
    super.dispose();
  }

  void _start() {
    _lastStep = 0;
    HapticFeedback.selectionClick();
    _fill.forward(from: 0);
  }

  void _cancel() {
    _lastStep = 0;
    if (_fill.isAnimating) {
      _fill.animateBack(0, duration: const Duration(milliseconds: 160));
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => _start(),
      onTapUp: (_) => _cancel(),
      onTapCancel: _cancel,
      child: AnimatedBuilder(
        animation: _fill,
        builder: (context, _) {
          final progress = _fill.value;
          final holding = progress > 0.03;
          return ConstrainedBox(
            constraints: const BoxConstraints(minHeight: AppSpacing.minTap),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppRadii.pill),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Container(
                    height: 44,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      color: holding
                          ? AppColors.sosTint
                          : AppColors.orange.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(AppRadii.pill),
                      border: Border.all(
                        color: AppColors.orange.withValues(
                          alpha: holding ? 0.95 : 0.55,
                        ),
                        width: holding ? 2 : 1.5,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          width: 22,
                          height: 22,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              CircularProgressIndicator(
                                value: holding ? progress : 0,
                                strokeWidth: 2.5,
                                backgroundColor:
                                    AppColors.orange.withValues(alpha: 0.18),
                                valueColor: const AlwaysStoppedAnimation(
                                  AppColors.orangeDark,
                                ),
                              ),
                              const Icon(
                                Icons.emergency_rounded,
                                size: 13,
                                color: AppColors.orange,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 7),
                        Text(
                          holding ? 'KEEP HOLDING…' : widget.label,
                          style: const TextStyle(
                            color: AppColors.orangeDark,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.3,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Positioned.fill(
                    child: IgnorePointer(
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: FractionallySizedBox(
                          widthFactor: progress,
                          child: Container(
                            color: AppColors.orange.withValues(alpha: 0.22),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Pre-rendered transparent 3D isometric illustration.
/// Set [float] true *only* on the primary hero card to keep the UI calm.
class IsoArt extends StatefulWidget {
  const IsoArt({
    super.key,
    required this.asset,
    this.size = 64,
    this.float = false,
    this.lifted = false,
    this.semanticLabel,
  });

  final String asset;
  final double size;
  final bool float;
  final bool lifted;
  final String? semanticLabel;

  @override
  State<IsoArt> createState() => _IsoArtState();
}

class _IsoArtState extends State<IsoArt> with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2800),
  );

  @override
  void initState() {
    super.initState();
    if (widget.float) _ctrl.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(IsoArt oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.float && !_ctrl.isAnimating) {
      _ctrl.repeat(reverse: true);
    } else if (!widget.float && _ctrl.isAnimating) {
      _ctrl.stop();
      _ctrl.value = 0;
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduce = AppMotion.reduced(context);
    final img = Image.asset(
      widget.asset,
      width: widget.size,
      height: widget.size,
      fit: BoxFit.contain,
      semanticLabel: widget.semanticLabel,
      errorBuilder: (_, __, ___) => SizedBox(
        width: widget.size,
        height: widget.size,
        child: const Icon(Icons.layers_rounded, color: AppColors.green),
      ),
    );

    if (reduce) return img;

    return AnimatedScale(
      scale: widget.lifted ? 1.08 : 1.0,
      duration: AppMotion.fast,
      curve: AppMotion.spring,
      child: widget.float
          ? AnimatedBuilder(
              animation: _ctrl,
              builder: (context, child) {
                final dy = (0.5 - _ctrl.value) * 6;
                final angle = (_ctrl.value - 0.5) * 0.04;
                return Transform.translate(
                  offset: Offset(0, dy),
                  child: Transform.rotate(angle: angle, child: child),
                );
              },
              child: img,
            )
          : img,
    );
  }
}

/// DIGIPIN copy button that visibly turns into a green tick on tap.
class CopyDigipinButton extends StatefulWidget {
  const CopyDigipinButton({
    super.key,
    required this.code,
    this.compact = false,
  });

  final String code;
  final bool compact;

  @override
  State<CopyDigipinButton> createState() => _CopyDigipinButtonState();
}

class _CopyDigipinButtonState extends State<CopyDigipinButton> {
  bool _copied = false;

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: widget.code));
    HapticFeedback.selectionClick();
    if (!mounted) return;
    setState(() => _copied = true);
    await Future<void>.delayed(const Duration(milliseconds: 1600));
    if (mounted) setState(() => _copied = false);
  }

  @override
  Widget build(BuildContext context) {
    final reduce = AppMotion.reduced(context);
    return TactilePress(
      onTap: _copy,
      child: AnimatedContainer(
        duration: reduce ? Duration.zero : AppMotion.fast,
        curve: AppMotion.easeOut,
        padding: EdgeInsets.symmetric(
          horizontal: widget.compact ? 10 : 12,
          vertical: widget.compact ? 6 : 8,
        ),
        decoration: BoxDecoration(
          color: _copied ? AppColors.greenSoft : AppColors.surfaceLowest,
          borderRadius: BorderRadius.circular(AppRadii.pill),
          border: Border.all(
            color: _copied ? AppColors.green : AppColors.border,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              _copied ? Icons.check_rounded : Icons.copy_rounded,
              size: 14,
              color: _copied ? AppColors.green : AppColors.muted,
            ),
            const SizedBox(width: 5),
            Text(
              _copied ? 'Copied' : widget.code,
              style: tabularStyle(
                TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: _copied ? AppColors.onGreenSoft : AppColors.ink,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Drop-and-bounce once animation for newly dropped pins.
class BouncePin extends StatefulWidget {
  const BouncePin({super.key, required this.child});

  final Widget child;

  @override
  State<BouncePin> createState() => _BouncePinState();
}

class _BouncePinState extends State<BouncePin>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
  )..forward();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (AppMotion.reduced(context)) return widget.child;
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, child) {
        final t = Curves.bounceOut.transform(_ctrl.value);
        return Transform.translate(
          offset: Offset(0, (1 - t) * -22),
          child: Transform.scale(scale: 0.75 + 0.25 * t, child: child),
        );
      },
      child: widget.child,
    );
  }
}

/// Closure pill showing real delivery state (`Sending → Sent → Seen`).
enum ClosureState { sending, sent, seen, failed }

class ClosurePill extends StatelessWidget {
  const ClosurePill({super.key, required this.state});

  final ClosureState state;

  @override
  Widget build(BuildContext context) {
    final (label, icon, bg, fg) = switch (state) {
      ClosureState.sending => (
          'Sending…',
          Icons.schedule_rounded,
          AppColors.surfaceHigh,
          AppColors.muted,
        ),
      ClosureState.sent => (
          'Sent',
          Icons.check_rounded,
          AppColors.greenSoft,
          AppColors.onGreenSoft,
        ),
      ClosureState.seen => (
          'Seen',
          Icons.done_all_rounded,
          AppColors.greenSoft,
          AppColors.green,
        ),
      ClosureState.failed => (
          'Failed · retry',
          Icons.error_outline_rounded,
          AppColors.sosTint,
          AppColors.onSosTint,
        ),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppRadii.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: fg),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              color: fg,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

/// Reusable empty state card with 3D isometric illustration.
class EmptyStateCard extends StatelessWidget {
  const EmptyStateCard({
    super.key,
    required this.isoAsset,
    required this.title,
    required this.body,
    this.actionLabel,
    this.onAction,
  });

  final String isoAsset;
  final String title;
  final String body;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.surfaceLowest,
        borderRadius: BorderRadius.circular(AppRadii.lg),
        border: Border.all(color: AppColors.surfaceHigh),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          IsoArt(asset: isoAsset, size: 84),
          const SizedBox(height: 14),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: AppColors.ink,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            body,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 13.5,
              height: 1.4,
              color: AppColors.muted,
            ),
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 16),
            FilledButton(onPressed: onAction, child: Text(actionLabel!)),
          ],
        ],
      ),
    );
  }
}

/// Reusable shimmer-free low-cost loading skeleton card.
class LoadingSkeletonCard extends StatelessWidget {
  const LoadingSkeletonCard({super.key, this.height = 88});

  final double height;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surfaceLow,
        borderRadius: BorderRadius.circular(AppRadii.md),
        border: Border.all(color: AppColors.surfaceHigh),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: AppColors.surfaceHighest,
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  height: 12,
                  width: 140,
                  decoration: BoxDecoration(
                    color: AppColors.surfaceHighest,
                    borderRadius: BorderRadius.circular(6),
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  height: 10,
                  width: 200,
                  decoration: BoxDecoration(
                    color: AppColors.surfaceHigh,
                    borderRadius: BorderRadius.circular(6),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Reusable error state card with explicit retry CTA.
class ErrorStateCard extends StatelessWidget {
  const ErrorStateCard({
    super.key,
    required this.title,
    required this.body,
    this.onRetry,
  });

  final String title;
  final String body;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.sosTint,
        borderRadius: BorderRadius.circular(AppRadii.lg),
        border: Border.all(color: AppColors.orange.withValues(alpha: 0.28)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.cloud_off_rounded,
              color: AppColors.orangeDark, size: 32),
          const SizedBox(height: 10),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 15.5,
              fontWeight: FontWeight.w800,
              color: AppColors.onSosTint,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            body,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 13, color: AppColors.ink),
          ),
          if (onRetry != null) ...[
            const SizedBox(height: 14),
            OutlinedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Try again'),
            ),
          ],
        ],
      ),
    );
  }
}

/// Visual theme descriptor for the 5 morphing PinTalk lenses.
class LensSpec {
  const LensSpec({
    required this.key,
    required this.label,
    required this.shortLabel,
    required this.kicker,
    required this.heroTitle,
    required this.heroSub,
    required this.isoAsset,
    required this.heroGradient,
    required this.sheetBg,
    required this.sheetInk,
    required this.tileBg,
    required this.tileBorder,
    required this.tileMuted,
    required this.isDarkSheet,
    required this.tagBg,
    required this.tagFg,
    required this.pttWidth,
    required this.pttHeight,
    required this.pttRadius,
    required this.pttRow,
    required this.proTag,
    required this.proTitle,
    required this.proSub,
  });

  final String key;
  final String label;
  final String shortLabel;
  final String kicker;
  final String heroTitle;
  final String heroSub;
  final String isoAsset;
  final List<Color> heroGradient;
  final Color sheetBg;
  final Color sheetInk;
  final Color tileBg;
  final Color tileBorder;
  final Color tileMuted;
  final bool isDarkSheet;
  final Color tagBg;
  final Color tagFg;
  final double pttWidth;
  final double pttHeight;
  final double pttRadius;
  final bool pttRow;
  final String proTag;
  final String proTitle;
  final String proSub;

  static const core = LensSpec(
    key: 'core',
    label: 'Core',
    shortLabel: 'Core',
    kicker: 'Core ecosystem',
    heroTitle: 'Walkie-Talkie & Pins',
    heroSub: '1:1 & small circles with offline DIGIPIN & Safe Zones.',
    isoAsset: AppIso.core,
    heroGradient: [Color(0xFF0E6B5B), Color(0xFF094E42)],
    sheetBg: AppColors.cream,
    sheetInk: AppColors.ink,
    tileBg: Colors.white,
    tileBorder: AppColors.border,
    tileMuted: AppColors.inkSubtle,
    isDarkSheet: false,
    tagBg: AppColors.greenSoft,
    tagFg: AppColors.greenDark,
    pttWidth: 96,
    pttHeight: 96,
    pttRadius: 48,
    pttRow: false,
    proTag: 'Pro Safety',
    proTitle: 'Offline DIGIPIN + Family Link',
    proSub: 'Share live view without app install',
  );

  static const ops = LensSpec(
    key: 'ops',
    label: 'Operations',
    shortLabel: 'Ops',
    kicker: 'Operations lens',
    heroTitle: 'Field & Crowd Teams',
    heroSub: 'Zone check-ins, crowd levels, live incident log & dispatch.',
    isoAsset: AppIso.ops,
    heroGradient: [Color(0xFF19201D), Color(0xFF243832)],
    sheetBg: Color(0xFFF4F6F5),
    sheetInk: AppColors.ink,
    tileBg: Colors.white,
    tileBorder: AppColors.border,
    tileMuted: AppColors.inkSubtle,
    isDarkSheet: false,
    tagBg: Color(0xFFE5E7EB),
    tagFg: Color(0xFF19201D),
    pttWidth: 96,
    pttHeight: 96,
    pttRadius: 48,
    pttRow: false,
    proTag: 'Dispatch Kit',
    proTitle: 'Incident CSV + Multi-Zone Board',
    proSub: 'Export shift logs & coordinate gates',
  );

  static const cycle = LensSpec(
    key: 'cycle',
    label: 'Cycling',
    shortLabel: 'Cycle',
    kicker: 'Cycling lens',
    heroTitle: 'Group Peloton & Voice',
    heroSub: 'Hands-free PTT, gap-to-lead telemetry & regroup pings.',
    isoAsset: AppIso.cycle,
    heroGradient: [Color(0xFF0E6B5B), Color(0xFF115E59)],
    sheetBg: AppColors.cream,
    sheetInk: AppColors.ink,
    tileBg: Colors.white,
    tileBorder: AppColors.border,
    tileMuted: AppColors.inkSubtle,
    isDarkSheet: false,
    tagBg: Color(0xFFCCFBF1),
    tagFg: Color(0xFF0F766E),
    pttWidth: 122,
    pttHeight: 80,
    pttRadius: 30,
    pttRow: true,
    proTag: 'Ride Recap',
    proTitle: 'Strava-Style Story Cards',
    proSub: 'Share route stats without exact home pin',
  );

  static const moto = LensSpec(
    key: 'moto',
    label: 'Motorbike',
    shortLabel: 'Moto',
    kicker: 'Motorbike lens',
    heroTitle: 'Convoy Intercom & Hazards',
    heroSub: 'Glove-friendly dark PTT, VOX lock & live hazard alerts.',
    isoAsset: AppIso.moto,
    heroGradient: [Color(0xFF1E2421), Color(0xFF3B2822)],
    sheetBg: Color(0xFF161D1A),
    sheetInk: Color(0xFFF4F2EC),
    tileBg: Color(0xFF222C28),
    tileBorder: Color(0x14FFFFFF),
    tileMuted: Color(0xFF9BA9A2),
    isDarkSheet: true,
    tagBg: Color(0xFF19201D),
    tagFg: Color(0xFFF4F2EC),
    pttWidth: 146,
    pttHeight: 74,
    pttRadius: 26,
    pttRow: true,
    proTag: 'Touring Pack',
    proTitle: 'Glove Mode + Hazard Broadcast',
    proSub: 'Pin potholes, fog & fuel stops hands-free',
  );

  static const trek = LensSpec(
    key: 'trek',
    label: 'Run / Trek',
    shortLabel: 'Trek',
    kicker: 'Trail & Trek lens',
    heroTitle: 'Offline Breadcrumbs & Trail',
    heroSub: 'Zero-signal DIGIPIN grid, breadcrumbs & battery saver.',
    isoAsset: AppIso.trek,
    heroGradient: [Color(0xFF1E5644), Color(0xFF0D3D2F)],
    sheetBg: Color(0xFF0E2B22),
    sheetInk: Color(0xFFECFDF5),
    tileBg: Color(0xFF173D31),
    tileBorder: Color(0x246EE7B7),
    tileMuted: Color(0xFFA7F3D0),
    isDarkSheet: true,
    tagBg: Color(0xFFD1FAE5),
    tagFg: Color(0xFF065F46),
    pttWidth: 96,
    pttHeight: 96,
    pttRadius: 48,
    pttRow: false,
    proTag: 'Trail Safety',
    proTitle: 'Offline Grid + Low-Signal SOS',
    proSub: 'Breadcrumbs cached for remote climbs',
  );

  static const List<LensSpec> all = [core, ops, cycle, moto, trek];

  static LensSpec fromKey(String key) => all.firstWhere(
        (l) => l.key == key,
        orElse: () => core,
      );
}

/// Floating dark charcoal pill bottom navigation bar (exact HTML `.float-nav`).
class FloatingPillNav extends StatelessWidget {
  const FloatingPillNav({
    super.key,
    required this.selected,
    required this.onSelect,
  });

  final int selected; // 0 Home, 1 Circles, 2 Live, 3 Pins, 4 Me
  final ValueChanged<int> onSelect;

  static const _items = <(IconData, String)>[
    (Icons.home_rounded, 'Home'),
    (Icons.groups_2_rounded, 'Circles'),
    (Icons.map_rounded, 'Live'),
    (Icons.tag_rounded, 'Pins'),
    (Icons.person_outline_rounded, 'Me'),
  ];

  @override
  Widget build(BuildContext context) {
    final reduce = AppMotion.reduced(context);
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 6, 12, 12),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.callBar.withValues(alpha: 0.95),
        borderRadius: BorderRadius.circular(AppRadii.pill),
        boxShadow: const [
          BoxShadow(
            color: Color(0x470F1714),
            blurRadius: 28,
            offset: Offset(0, 12),
          ),
        ],
      ),
      child: Row(
        children: [
          for (var i = 0; i < _items.length; i++)
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  HapticFeedback.selectionClick();
                  onSelect(i);
                },
                child: AnimatedContainer(
                  duration: Duration(milliseconds: reduce ? 0 : 200),
                  curve: AppMotion.spring,
                  padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 4),
                  decoration: BoxDecoration(
                    color: selected == i ? AppColors.cream : Colors.transparent,
                    borderRadius: BorderRadius.circular(AppRadii.pill),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        _items[i].$1,
                        size: 14,
                        color: selected == i
                            ? AppColors.ink
                            : AppColors.navInactive,
                      ),
                      const SizedBox(width: 3),
                      Flexible(
                        child: Text(
                          _items[i].$2,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: selected == i
                                ? AppColors.ink
                                : AppColors.navInactive,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Gradient hero ecosystem card with floating 3D isometric icon (`.hero-eco-card`).
class EcoHeroCard extends StatelessWidget {
  const EcoHeroCard({
    super.key,
    required this.kicker,
    required this.title,
    required this.subtitle,
    required this.ctaLabel,
    required this.isoAsset,
    required this.gradient,
    required this.onTap,
    this.ctaIcon = Icons.north_east_rounded,
  });

  final String kicker;
  final String title;
  final String subtitle;
  final String ctaLabel;
  final String isoAsset;
  final List<Color> gradient;
  final VoidCallback onTap;
  final IconData ctaIcon;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 112),
      padding: const EdgeInsets.fromLTRB(16, 13, 12, 13),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: gradient,
        ),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: gradient.first.withValues(alpha: 0.28),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  kicker.toUpperCase(),
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.8,
                    color: Colors.white.withValues(alpha: 0.78),
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    height: 1.35,
                    color: Colors.white.withValues(alpha: 0.82),
                  ),
                ),
                const SizedBox(height: 9),
                TactilePress(
                  onTap: onTap,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(AppRadii.pill),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          ctaLabel,
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(width: 5),
                        Icon(ctaIcon, size: 13, color: Colors.white),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          IsoArt(asset: isoAsset, size: 86, float: true),
        ],
      ),
    );
  }
}

/// Circular Hold-for-SOS button with a 1.1s sweeping conic progress ring (`.side-circle.sos`).
class ConicSosButton extends StatefulWidget {
  const ConicSosButton({
    super.key,
    required this.onTrigger,
    this.darkSurface = false,
    this.label = 'Hold SOS',
  });

  final VoidCallback onTrigger;
  final bool darkSurface;
  final String label;

  @override
  State<ConicSosButton> createState() => _ConicSosButtonState();
}

class _ConicSosButtonState extends State<ConicSosButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );
  bool _holding = false;

  @override
  void initState() {
    super.initState();
    _ctrl.addStatusListener((status) {
      if (status == AnimationStatus.completed && mounted) {
        HapticFeedback.heavyImpact();
        setState(() => _holding = false);
        _ctrl.reset();
        widget.onTrigger();
      }
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _start() {
    HapticFeedback.mediumImpact();
    setState(() => _holding = true);
    _ctrl.forward(from: 0);
  }

  void _cancel() {
    if (!_holding) return;
    setState(() => _holding = false);
    _ctrl.reverse();
  }

  @override
  Widget build(BuildContext context) {
    final labelColor = widget.darkSurface
        ? const Color(0xFFCFD8D4)
        : AppColors.muted;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => _start(),
      onTapUp: (_) => _cancel(),
      onTapCancel: _cancel,
      child: SizedBox(
        width: 68,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedBuilder(
              animation: _ctrl,
              builder: (context, _) => SizedBox(
                width: 58,
                height: 58,
                child: CustomPaint(
                  painter: _ConicRingPainter(
                    progress: _ctrl.value,
                    color: AppColors.orange,
                  ),
                  child: Center(
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 120),
                      width: _holding ? 46 : 50,
                      height: _holding ? 46 : 50,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: _holding ? AppColors.orange : AppColors.sosTint,
                        border: Border.all(
                          color: _holding
                              ? AppColors.orange
                              : const Color(0xFFE7B7A8),
                          width: 1.5,
                        ),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x14151B18),
                            blurRadius: 8,
                            offset: Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Icon(
                        Icons.shield_outlined,
                        size: 21,
                        color: _holding ? Colors.white : AppColors.orange,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              _holding ? 'Hold…' : widget.label,
              maxLines: 1,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                color: labelColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ConicRingPainter extends CustomPainter {
  _ConicRingPainter({required this.progress, required this.color});

  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0) return;
    final rect = Offset.zero & size;
    final paint = Paint()
      ..color = color
      ..strokeWidth = 4
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(
      rect.deflate(2),
      -1.5708,
      progress * 6.283185,
      false,
      paint,
    );
  }

  @override
  bool shouldRepaint(_ConicRingPainter old) =>
      old.progress != progress || old.color != color;
}

/// Animated 12-bar live voice waveform shown while transmitting PTT/VOX.
class LiveVoiceWaveform extends StatefulWidget {
  const LiveVoiceWaveform({
    super.key,
    required this.active,
    this.color = AppColors.orange,
  });

  final bool active;
  final Color color;

  @override
  State<LiveVoiceWaveform> createState() => _LiveVoiceWaveformState();
}

class _LiveVoiceWaveformState extends State<LiveVoiceWaveform>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 560),
  );

  @override
  void initState() {
    super.initState();
    if (widget.active) _ctrl.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(LiveVoiceWaveform old) {
    super.didUpdateWidget(old);
    if (widget.active && !_ctrl.isAnimating) {
      _ctrl.repeat(reverse: true);
    } else if (!widget.active && _ctrl.isAnimating) {
      _ctrl.stop();
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.active) return const SizedBox.shrink();
    final reduce = AppMotion.reduced(context);
    return SizedBox(
      height: 18,
      child: AnimatedBuilder(
        animation: _ctrl,
        builder: (context, _) {
          return Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(12, (i) {
              final phase = ((i % 3) * 0.25 + (reduce ? 0.4 : _ctrl.value)) % 1.0;
              final h = 4 + (phase > 0.5 ? 1 - phase : phase) * 2 * 13;
              return Container(
                width: 3,
                height: h,
                margin: const EdgeInsets.symmetric(horizontal: 1.5),
                decoration: BoxDecoration(
                  color: widget.color,
                  borderRadius: BorderRadius.circular(99),
                ),
              );
            }),
          );
        },
      ),
    );
  }
}

/// Smooth curved area chart for Strava-style activity cards & weekly progress.
class SmoothAreaChart extends StatelessWidget {
  const SmoothAreaChart({
    super.key,
    required this.values,
    this.lineColor = AppColors.green,
    this.height = 96,
  });

  final List<double> values;
  final Color lineColor;
  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(
        painter: _SmoothAreaPainter(values: values, lineColor: lineColor),
      ),
    );
  }
}

class _SmoothAreaPainter extends CustomPainter {
  _SmoothAreaPainter({required this.values, required this.lineColor});

  final List<double> values;
  final Color lineColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2) return;
    final minV = values.reduce((a, b) => a < b ? a : b);
    final maxV = values.reduce((a, b) => a > b ? a : b);
    final span = (maxV - minV).abs() < 0.001 ? 1.0 : (maxV - minV);

    final pts = <Offset>[];
    for (var i = 0; i < values.length; i++) {
      final x = (i / (values.length - 1)) * size.width;
      final norm = (values[i] - minV) / span;
      final y = size.height - 10 - norm * (size.height - 20);
      pts.add(Offset(x, y));
    }

    final gridPaint = Paint()
      ..color = AppColors.border.withValues(alpha: 0.45)
      ..strokeWidth = 1;
    for (var i = 1; i <= 2; i++) {
      final gy = size.height * (i / 3);
      canvas.drawLine(Offset(0, gy), Offset(size.width, gy), gridPaint);
    }

    final line = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (var i = 0; i < pts.length - 1; i++) {
      final p0 = pts[i];
      final p1 = pts[i + 1];
      final cx = (p0.dx + p1.dx) / 2;
      line.cubicTo(cx, p0.dy, cx, p1.dy, p1.dx, p1.dy);
    }

    final fill = Path.from(line)
      ..lineTo(pts.last.dx, size.height)
      ..lineTo(pts.first.dx, size.height)
      ..close();

    canvas.drawPath(
      fill,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            lineColor.withValues(alpha: 0.24),
            lineColor.withValues(alpha: 0.02),
          ],
        ).createShader(Offset.zero & size),
    );

    canvas.drawPath(
      line,
      Paint()
        ..color = lineColor
        ..strokeWidth = 2.6
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round,
    );

    canvas.drawCircle(pts.last, 4.5, Paint()..color = lineColor);
    canvas.drawCircle(pts.last, 2.2, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(_SmoothAreaPainter old) =>
      old.values != values || old.lineColor != lineColor;
}

/// Custom-painted orange route curve for the 9:16 Story Share Studio.
class StoryRoutePainter extends CustomPainter {
  StoryRoutePainter({this.accent = const Color(0xFFFB923C)});

  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final path = Path()
      ..moveTo(w * 0.08, h * 0.78)
      ..cubicTo(w * 0.22, h * 0.12, w * 0.36, h * 0.85, w * 0.52, h * 0.42)
      ..cubicTo(w * 0.66, h * 0.08, w * 0.78, h * 0.72, w * 0.92, h * 0.26);

    canvas.drawPath(
      path,
      Paint()
        ..color = accent.withValues(alpha: 0.35)
        ..strokeWidth = 10
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = accent
        ..strokeWidth = 3.5
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round,
    );

    canvas.drawCircle(Offset(w * 0.08, h * 0.78), 5.5, Paint()..color = Colors.white);
    canvas.drawCircle(Offset(w * 0.92, h * 0.26), 7.5, Paint()..color = accent);
    canvas.drawCircle(Offset(w * 0.92, h * 0.26), 3.5, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(StoryRoutePainter old) => old.accent != accent;
}

/// Subtle ambient light wash behind major PinTalk screens (8pt daylight feel).
class AmbientBackdrop extends StatelessWidget {
  const AmbientBackdrop({
    super.key,
    required this.child,
    this.glowColor = AppColors.green,
    this.secondaryColor = AppColors.orange,
  });

  final Widget child;
  final Color glowColor;
  final Color secondaryColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.cream,
      child: Stack(
        children: [
          Positioned(
            top: -120,
            left: -80,
            child: IgnorePointer(
              child: Container(
                width: 300,
                height: 300,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      glowColor.withValues(alpha: 0.14),
                      glowColor.withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            bottom: -100,
            right: -80,
            child: IgnorePointer(
              child: Container(
                width: 260,
                height: 260,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      secondaryColor.withValues(alpha: 0.09),
                      secondaryColor.withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
            ),
          ),
          child,
        ],
      ),
    );
  }
}

/// Layered frosted glass card with crisp 1px edge highlight and soft elevation.
class GlassCard extends StatelessWidget {
  const GlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppGrid.s2),
    this.radius = 24,
    this.tint,
    this.borderColor,
    this.blur = 14,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final Color? tint;
  final Color? borderColor;
  final double blur;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: tint ?? Colors.white.withValues(alpha: 0.78),
            borderRadius: BorderRadius.circular(radius),
            border: Border.all(
              color: borderColor ?? Colors.white.withValues(alpha: 0.9),
              width: 1.2,
            ),
            boxShadow: const [
              BoxShadow(
                color: Color(0x0E151B18),
                blurRadius: 20,
                offset: Offset(0, 6),
              ),
            ],
          ),
          child: child,
        ),
      ),
    );
  }
}
