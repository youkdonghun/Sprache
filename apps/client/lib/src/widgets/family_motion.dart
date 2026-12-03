import 'dart:math';

import 'package:flutter/material.dart';

/// Motion helpers for the family screens. Every effect turns itself off when
/// the platform or the app asks for reduced motion, leaving only colour and
/// text changes.
bool motionAllowed(BuildContext context) =>
    !(MediaQuery.maybeDisableAnimationsOf(context) ?? false);

/// A chunky button surface that sinks [depth] pixels while pressed and loses
/// its bottom shadow, like a physical key.
class PressableSurface extends StatefulWidget {
  const PressableSurface({
    super.key,
    required this.child,
    required this.color,
    required this.shadowColor,
    required this.onTap,
    this.borderColor,
    this.borderWidth = 0,
    this.radius = 18,
    this.depth = 4,
    this.semanticsLabel,
  });

  final Widget child;
  final Color color;
  final Color shadowColor;
  final Color? borderColor;
  final double borderWidth;
  final double radius;
  final double depth;
  final VoidCallback? onTap;
  final String? semanticsLabel;

  @override
  State<PressableSurface> createState() => _PressableSurfaceState();
}

class _PressableSurfaceState extends State<PressableSurface> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (widget.onTap == null || _pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final motion = motionAllowed(context);
    final sunk = _pressed && motion ? widget.depth : 0.0;
    final shadow = motion ? widget.depth - sunk : widget.depth;
    final enabled = widget.onTap != null;
    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.semanticsLabel,
      excludeSemantics: widget.semanticsLabel != null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _setPressed(true),
        onTapUp: (_) => _setPressed(false),
        onTapCancel: () => _setPressed(false),
        onTap: widget.onTap,
        child: AnimatedContainer(
          key: const Key('pressable-surface'),
          duration: const Duration(milliseconds: 80),
          curve: Curves.easeOut,
          transform: Matrix4.translationValues(0, sunk, 0),
          margin: EdgeInsets.only(bottom: widget.depth - sunk),
          decoration: BoxDecoration(
            color: widget.color,
            borderRadius: BorderRadius.circular(widget.radius),
            border: widget.borderColor == null || widget.borderWidth == 0
                ? null
                : Border.all(
                    color: widget.borderColor!,
                    width: widget.borderWidth,
                  ),
            boxShadow: [
              if (shadow > 0)
                BoxShadow(color: widget.shadowColor, offset: Offset(0, shadow)),
            ],
          ),
          child: widget.child,
        ),
      ),
    );
  }
}

enum AnswerFeedback { none, bounce, shake, pulse }

/// Plays a one-shot reaction whenever [feedback] changes: a springy bounce
/// for a right answer, a small side-to-side shake for a wrong one, and a
/// gentle pulse to point at the right answer after a miss.
class AnswerReaction extends StatelessWidget {
  const AnswerReaction({
    super.key,
    required this.feedback,
    required this.child,
  });

  final AnswerFeedback feedback;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (feedback == AnswerFeedback.none || !motionAllowed(context)) {
      return child;
    }
    final delay = feedback == AnswerFeedback.pulse ? 0.5 : 0.0;
    return TweenAnimationBuilder<double>(
      key: ValueKey(feedback),
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: (300 / (1 - delay)).round()),
      builder: (context, raw, child) {
        final t = ((raw - delay) / (1 - delay)).clamp(0.0, 1.0);
        switch (feedback) {
          case AnswerFeedback.bounce:
            return Transform.scale(scale: 1 + 0.12 * sin(pi * t), child: child);
          case AnswerFeedback.pulse:
            return Transform.scale(scale: 1 + 0.06 * sin(pi * t), child: child);
          case AnswerFeedback.shake:
            return Transform.translate(
              offset: Offset(8 * sin(t * pi * 6) * (1 - t), 0),
              child: child,
            );
          case AnswerFeedback.none:
            return child!;
        }
      },
      child: child,
    );
  }
}

/// A looping animation helper; stops when motion is reduced or when the
/// widget is hidden (TickerMode off).
class _Looping extends StatefulWidget {
  const _Looping({
    required this.period,
    required this.builder,
    required this.child,
    this.enabled = true,
  });

  final Duration period;
  final bool enabled;
  final Widget Function(double t, Widget child) builder;
  final Widget child;

  @override
  State<_Looping> createState() => _LoopingState();
}

class _LoopingState extends State<_Looping>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget.period,
  );

  void _sync(bool run) {
    if (run && !_controller.isAnimating) {
      _controller.repeat();
    } else if (!run && _controller.isAnimating) {
      _controller.stop();
      _controller.value = 0;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync(widget.enabled && motionAllowed(context));
  }

  @override
  void didUpdateWidget(_Looping oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync(widget.enabled && motionAllowed(context));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: AnimatedBuilder(
      animation: _controller,
      builder: (context, child) => widget.builder(_controller.value, child!),
      child: widget.child,
    ),
  );
}

/// Floats gently up and down (the buddy on the home screen).
class Bobbing extends StatelessWidget {
  const Bobbing({super.key, required this.child, this.distance = 6});

  final Widget child;
  final double distance;

  @override
  Widget build(BuildContext context) => _Looping(
    period: const Duration(seconds: 2),
    builder: (t, child) => Transform.translate(
      offset: Offset(0, -distance * (0.5 - 0.5 * cos(2 * pi * t))),
      child: child,
    ),
    child: child,
  );
}

/// A slow "breathing" scale that invites a tap (the start button).
class Breathing extends StatelessWidget {
  const Breathing({super.key, required this.child, this.enabled = true});

  final Widget child;
  final bool enabled;

  @override
  Widget build(BuildContext context) => _Looping(
    enabled: enabled,
    period: const Duration(milliseconds: 1600),
    builder: (t, child) => Transform.scale(
      key: const Key('breathing-scale'),
      scale: 1 + 0.04 * (0.5 - 0.5 * cos(2 * pi * t)),
      child: child,
    ),
    child: child,
  );
}

/// Rocks side to side with a pause, like a present that wants opening.
class Wiggle extends StatelessWidget {
  const Wiggle({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => _Looping(
    period: const Duration(milliseconds: 1400),
    builder: (t, child) {
      final active = t < 0.45 ? t / 0.45 : 0.0;
      return Transform.rotate(
        angle: 0.12 * sin(active * pi * 4) * (1 - active),
        child: child,
      );
    },
    child: child,
  );
}

/// Scales a child in with an overshoot the first time it appears.
class PopIn extends StatelessWidget {
  const PopIn({
    super.key,
    required this.child,
    this.delay = Duration.zero,
    this.duration = const Duration(milliseconds: 650),
  });

  final Widget child;
  final Duration delay;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    if (!motionAllowed(context)) return child;
    final total = delay + duration;
    final start = delay.inMilliseconds / total.inMilliseconds;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: total,
      builder: (context, raw, child) {
        final t = ((raw - start) / (1 - start)).clamp(0.0, 1.0);
        return Transform.scale(
          scale: Curves.elasticOut.transform(t),
          child: child,
        );
      },
      child: child,
    );
  }
}
