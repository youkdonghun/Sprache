import 'dart:math';

import 'package:flutter/material.dart';

/// A one-shot confetti burst drawn with a single CustomPainter, so the
/// celebration costs one repaint per frame and no extra dependencies.
class ConfettiBurst extends StatefulWidget {
  const ConfettiBurst({
    super.key,
    this.pieces = 70,
    this.duration = const Duration(milliseconds: 2200),
    this.seed,
  });

  final int pieces;
  final Duration duration;
  final int? seed;

  @override
  State<ConfettiBurst> createState() => _ConfettiBurstState();
}

class _ConfettiBurstState extends State<ConfettiBurst>
    with SingleTickerProviderStateMixin {
  // Created eagerly: a lazy controller would first be built in dispose()
  // when reduced motion skipped painting, and creating a ticker on a
  // deactivated element throws.
  late final AnimationController _controller;
  late final List<_Piece> _pieces;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.duration)
      ..forward();
    _pieces = _generate();
  }

  List<_Piece> _generate() {
    final random = Random(widget.seed);
    const colors = [
      Color(0xFFFF6B6B),
      Color(0xFFFFC93C),
      Color(0xFF4ECDC4),
      Color(0xFF5B8DEF),
      Color(0xFFB57EDC),
      Color(0xFF58CC02),
    ];
    return List.generate(widget.pieces, (_) {
      final angle = -pi / 2 + (random.nextDouble() - 0.5) * pi * 0.9;
      final speed = 0.55 + random.nextDouble() * 0.75;
      return _Piece(
        dx: cos(angle) * speed,
        dy: sin(angle) * speed,
        spin: (random.nextDouble() - 0.5) * 12,
        size: 6 + random.nextDouble() * 7,
        color: colors[random.nextInt(colors.length)],
        round: random.nextBool(),
      );
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      return const SizedBox.shrink();
    }
    return IgnorePointer(
      child: RepaintBoundary(
        child: CustomPaint(
          painter: _ConfettiPainter(_controller, _pieces),
          size: Size.infinite,
        ),
      ),
    );
  }
}

class _Piece {
  const _Piece({
    required this.dx,
    required this.dy,
    required this.spin,
    required this.size,
    required this.color,
    required this.round,
  });

  final double dx;
  final double dy;
  final double spin;
  final double size;
  final Color color;
  final bool round;
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter(this.progress, this.pieces) : super(repaint: progress);

  final Animation<double> progress;
  final List<_Piece> pieces;

  @override
  void paint(Canvas canvas, Size size) {
    final t = progress.value;
    if (t >= 1) return;
    final origin = Offset(size.width / 2, size.height * 0.55);
    final scale = size.shortestSide;
    final paint = Paint();
    for (final piece in pieces) {
      final x = origin.dx + piece.dx * scale * t;
      final y = origin.dy + piece.dy * scale * t + 0.9 * scale * t * t;
      paint.color = piece.color.withValues(alpha: (1 - t).clamp(0, 1));
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(piece.spin * t);
      if (piece.round) {
        canvas.drawCircle(Offset.zero, piece.size / 2, paint);
      } else {
        canvas.drawRect(
          Rect.fromCenter(
            center: Offset.zero,
            width: piece.size,
            height: piece.size * 0.55,
          ),
          paint,
        );
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter oldDelegate) => false;
}
