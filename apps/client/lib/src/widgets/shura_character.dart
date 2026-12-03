import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

enum ShuraPose {
  idle,
  welcome,
  thinking,
  correct,
  encourage,
  combo,
  praise,
  sticker,
  lessonComplete,
  dailyComplete,
  milestone,
  returning,
}

extension ShuraPoseAsset on ShuraPose {
  String get asset => switch (this) {
    ShuraPose.idle => 'shura-master-v1.png',
    ShuraPose.welcome => 'shura-welcome-v1.png',
    ShuraPose.thinking => 'shura-thinking-v1.png',
    ShuraPose.correct => 'shura-correct-v1.png',
    ShuraPose.encourage => 'shura-encourage-v1.png',
    ShuraPose.combo => 'shura-combo-v1.png',
    ShuraPose.praise => 'shura-praise-v1.png',
    ShuraPose.sticker => 'shura-sticker-v1.png',
    ShuraPose.lessonComplete => 'shura-lesson-complete-v1.png',
    ShuraPose.dailyComplete => 'shura-daily-complete-v1.png',
    ShuraPose.milestone => 'shura-milestone-v1.png',
    ShuraPose.returning => 'shura-returning-v1.png',
  };

  String get description => switch (this) {
    ShuraPose.idle => '슈라가 기다리고 있어요',
    ShuraPose.welcome => '슈라가 반갑게 인사해요',
    ShuraPose.thinking => '슈라가 함께 생각해요',
    ShuraPose.correct => '슈라가 정답을 기뻐해요',
    ShuraPose.encourage => '슈라가 다시 해 보자고 격려해요',
    ShuraPose.combo => '슈라가 만세를 외쳐요',
    ShuraPose.praise => '슈라가 참 잘했어요 도장을 들어요',
    ShuraPose.sticker => '슈라가 별 스티커를 건네요',
    ShuraPose.lessonComplete => '슈라가 레슨 완료를 축하해요',
    ShuraPose.dailyComplete => '슈라가 오늘 출석을 기록해요',
    ShuraPose.milestone => '슈라가 연속 학습 기념 메달을 들어요',
    ShuraPose.returning => '삐친 슈라가 회초리를 내려 들고 기다려요',
  };
}

/// Whole-body pose changes and movement. The same state stays readable when
/// motion is reduced, and backgrounding stops the repeating idle animation.
class ShuraCharacter extends StatefulWidget {
  // One decoded size is shared by the small answer pose and the larger
  // completion pose. The source PNGs are much larger than either display.
  static const int imageCacheWidth = 512;

  const ShuraCharacter({
    super.key,
    required this.pose,
    this.width = 120,
    this.height = 120,
    this.reduceMotion = false,
    this.cacheWidth,
  });

  final ShuraPose pose;
  final double width;
  final double height;
  final bool reduceMotion;
  final int? cacheWidth;

  @override
  State<ShuraCharacter> createState() => _ShuraCharacterState();
}

class _ShuraCharacterState extends State<ShuraCharacter>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _motion;
  Timer? _idlePulseTimer;
  int _motionGeneration = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _motion = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 650),
    );
    _play();
  }

  @override
  void didUpdateWidget(covariant ShuraCharacter oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.pose != widget.pose ||
        oldWidget.reduceMotion != widget.reduceMotion) {
      _play();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _play();
    } else {
      _idlePulseTimer?.cancel();
      _motionGeneration++;
      _motion.stop();
    }
  }

  void _play() {
    _idlePulseTimer?.cancel();
    final generation = ++_motionGeneration;
    if (widget.reduceMotion) {
      _motion.stop();
      _motion.value = 1;
    } else if (widget.pose == ShuraPose.idle ||
        widget.pose == ShuraPose.thinking) {
      _pulse(generation);
      _idlePulseTimer = Timer.periodic(const Duration(seconds: 4), (_) {
        if (mounted && generation == _motionGeneration) _pulse(generation);
      });
    } else {
      _motion.forward(from: 0);
    }
  }

  void _pulse(int generation) {
    _motion.forward(from: 0).whenCompleteOrCancel(() {
      if (mounted && generation == _motionGeneration) _motion.reverse();
    });
  }

  @override
  void dispose() {
    _idlePulseTimer?.cancel();
    _motionGeneration++;
    WidgetsBinding.instance.removeObserver(this);
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: widget.pose.description,
      image: true,
      child: SizedBox(
        width: widget.width,
        height: widget.height,
        child: AnimatedBuilder(
          animation: _motion,
          builder: (context, child) {
            final t = widget.reduceMotion ? 1.0 : _motion.value;
            final lively = switch (widget.pose) {
              ShuraPose.combo ||
              ShuraPose.lessonComplete ||
              ShuraPose.milestone => true,
              _ => false,
            };
            final rise = lively ? -13 * math.sin(math.pi * t) : -3 * t;
            final angle = widget.reduceMotion
                ? 0.0
                : switch (widget.pose) {
                    ShuraPose.returning => -0.045 * math.sin(math.pi * t),
                    ShuraPose.praise ||
                    ShuraPose.sticker => 0.06 * math.sin(math.pi * t),
                    _ => 0.025 * math.sin(math.pi * t),
                  };
            return Transform.translate(
              offset: Offset(0, rise),
              child: Transform.rotate(
                angle: angle,
                child: Transform.scale(
                  scale: lively ? 1 + 0.07 * math.sin(math.pi * t) : 1,
                  child: child,
                ),
              ),
            );
          },
          child: Stack(
            children: [
              Positioned.fill(
                child: Image.asset(
                  'assets/shura/${widget.pose.asset}',
                  key: ValueKey(widget.pose),
                  fit: BoxFit.contain,
                  cacheWidth: widget.cacheWidth,
                  errorBuilder: (context, error, stackTrace) => Image.asset(
                    'assets/shura/shura-master-v1.png',
                    fit: BoxFit.contain,
                    cacheWidth: widget.cacheWidth,
                  ),
                ),
              ),
              if (widget.pose == ShuraPose.praise)
                Positioned(
                  right: widget.width * 0.025,
                  top: widget.height * 0.205,
                  width: widget.width * 0.235,
                  height: widget.height * 0.16,
                  child: const FittedBox(
                    fit: BoxFit.contain,
                    child: Text(
                      '참\n잘했어요',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Color(0xFFC3292E),
                        fontWeight: FontWeight.w900,
                        height: 1.0,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
