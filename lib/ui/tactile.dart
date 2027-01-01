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
