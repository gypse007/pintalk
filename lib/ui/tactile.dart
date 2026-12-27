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
        duration: Duration(milliseconds: reduce ? 0 : 120),
        curve: Curves.easeOutCubic,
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

/// Hold-to-confirm SOS button so field teams never trigger a false alarm.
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
  late final AnimationController _fill = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        HapticFeedback.heavyImpact();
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
    HapticFeedback.mediumImpact();
    _fill.forward(from: 0);
  }

  void _cancel() {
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
          return ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: Stack(
              children: [
                Container(
                  height: 36,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: AppColors.orange.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: AppColors.orange.withValues(alpha: 0.55),
                      width: 1.5,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.emergency_rounded,
                        size: 16,
                        color: AppColors.orange,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        progress > 0.05 ? 'KEEP HOLDING…' : widget.label,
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
                          color: AppColors.orange.withValues(alpha: 0.28),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
