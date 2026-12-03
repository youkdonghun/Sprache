import 'dart:math' as math;

import 'package:flutter/material.dart';

enum StudyCelebrationKind { answer, combo, completion, attendance, milestone }

/// A short, paint-only burst around the mascot. It owns no image or audio
/// resources and stops producing frames when the one-shot tween finishes.
class StudyCelebrationEffect extends StatelessWidget {
  const StudyCelebrationEffect({
    super.key,
    required this.kind,
    required this.enabled,
    required this.reduceMotion,
  });

  final StudyCelebrationKind kind;
  final bool enabled;
  final bool reduceMotion;

  @override
  Widget build(BuildContext context) {
    if (!enabled || reduceMotion) return const SizedBox.shrink();
    final colors = Theme.of(context).colorScheme;
    final duration = switch (kind) {
      StudyCelebrationKind.answer => const Duration(milliseconds: 400),
      StudyCelebrationKind.combo => const Duration(milliseconds: 650),
      StudyCelebrationKind.completion => const Duration(milliseconds: 900),
      StudyCelebrationKind.attendance => const Duration(milliseconds: 1100),
      StudyCelebrationKind.milestone => const Duration(milliseconds: 1500),
    };
    return RepaintBoundary(
      child: TweenAnimationBuilder<double>(
        key: Key('study-celebration-${kind.name}'),
        tween: Tween(begin: 0, end: 1),
        duration: duration,
        curve: Curves.easeOutCubic,
        builder: (context, progress, _) => CustomPaint(
          painter: _BurstPainter(
            progress: progress,
            kind: kind,
            colors: [
              colors.primary,
              colors.tertiary,
              const Color(0xFFF7B733),
              const Color(0xFF7BDDCB),
            ],
          ),
          child: const SizedBox.expand(),
        ),
      ),
    );
  }
}

class _BurstPainter extends CustomPainter {
  const _BurstPainter({
    required this.progress,
    required this.kind,
    required this.colors,
  });

  final double progress;
  final StudyCelebrationKind kind;
  final List<Color> colors;

  @override
  void paint(Canvas canvas, Size size) {
    final particleCount = switch (kind) {
      StudyCelebrationKind.answer => 6,
      StudyCelebrationKind.combo => 10,
      StudyCelebrationKind.completion => 12,
      StudyCelebrationKind.attendance => 14,
      StudyCelebrationKind.milestone => 18,
    };
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) * 0.46;
    final fade = (1 - progress).clamp(0.0, 1.0);
    if (fade == 0) return;
    for (var i = 0; i < particleCount; i++) {
      final angle = (i + 0.35) * math.pi * 2 / particleCount;
      final direction = Offset(math.cos(angle), math.sin(angle));
      final travel = radius * (0.32 + (i % 3) * 0.08) * progress;
      final position = center + direction * (radius * 0.58 + travel);
      final paint = Paint()
        ..color = colors[i % colors.length].withValues(alpha: fade)
        ..strokeCap = StrokeCap.round;
      if (i.isEven) {
        paint.strokeWidth = kind == StudyCelebrationKind.answer ? 2 : 3;
        canvas.drawLine(
          position - direction * (4 + 3 * fade),
          position + direction * (4 + 3 * fade),
          paint,
        );
      } else {
        canvas.drawCircle(position, (2.5 + i % 3) * fade, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _BurstPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.kind != kind ||
      oldDelegate.colors != colors;
}
