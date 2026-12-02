import 'dart:math' as math;

import 'package:flutter/material.dart';

enum MallyongPose {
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

extension MallyongPoseAsset on MallyongPose {
  String get asset => switch (this) {
    MallyongPose.idle => 'mallyong-master-v1.png',
    MallyongPose.welcome => 'mallyong-welcome-v1.png',
    MallyongPose.thinking => 'mallyong-thinking-v1.png',
    MallyongPose.correct => 'mallyong-correct-v1.png',
    MallyongPose.encourage => 'mallyong-encourage-v1.png',
    MallyongPose.combo => 'mallyong-combo-v1.png',
    MallyongPose.praise => 'mallyong-praise-v1.png',
    MallyongPose.sticker => 'mallyong-sticker-v1.png',
    MallyongPose.lessonComplete => 'mallyong-lesson-complete-v1.png',
    MallyongPose.dailyComplete => 'mallyong-daily-complete-v1.png',
    MallyongPose.milestone => 'mallyong-milestone-v1.png',
    MallyongPose.returning => 'mallyong-returning-v1.png',
  };

  String get description => switch (this) {
    MallyongPose.idle => '말룡이 기다리고 있어요',
    MallyongPose.welcome => '말룡이 반갑게 인사해요',
    MallyongPose.thinking => '말룡이 함께 생각해요',
    MallyongPose.correct => '말룡이 정답을 기뻐해요',
    MallyongPose.encourage => '말룡이 다시 해 보자고 격려해요',
    MallyongPose.combo => '말룡이 만세를 외쳐요',
    MallyongPose.praise => '말룡이 참 잘했어요 도장을 들어요',
    MallyongPose.sticker => '말룡이 별 스티커를 건네요',
    MallyongPose.lessonComplete => '말룡이 레슨 완료를 축하해요',
    MallyongPose.dailyComplete => '말룡이 오늘 출석을 기록해요',
    MallyongPose.milestone => '말룡이 연속 학습 기념 메달을 들어요',
    MallyongPose.returning => '삐친 말룡이 회초리를 내려 들고 기다려요',
  };
}

/// Whole-body pose changes and movement. The same state stays readable when
/// motion is reduced, and backgrounding stops the repeating idle animation.
class MallyongCharacter extends StatefulWidget {
  const MallyongCharacter({
    super.key,
    required this.pose,
    this.width = 120,
    this.height = 120,
    this.reduceMotion = false,
  });

  final MallyongPose pose;
  final double width;
  final double height;
  final bool reduceMotion;

  @override
  State<MallyongCharacter> createState() => _MallyongCharacterState();
}

class _MallyongCharacterState extends State<MallyongCharacter>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _motion;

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
  void didUpdateWidget(covariant MallyongCharacter oldWidget) {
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
      _motion.stop();
    }
  }

  void _play() {
    if (widget.reduceMotion) {
      _motion.stop();
      _motion.value = 1;
    } else if (widget.pose == MallyongPose.idle ||
        widget.pose == MallyongPose.thinking) {
      _motion.repeat(reverse: true);
    } else {
      _motion.forward(from: 0);
    }
  }

  @override
  void dispose() {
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
              MallyongPose.combo ||
              MallyongPose.lessonComplete ||
              MallyongPose.milestone => true,
              _ => false,
            };
            final rise = lively ? -13 * math.sin(math.pi * t) : -3 * t;
            final angle = widget.reduceMotion
                ? 0.0
                : switch (widget.pose) {
                    MallyongPose.returning => -0.045 * math.sin(math.pi * t),
                    MallyongPose.praise ||
                    MallyongPose.sticker => 0.06 * math.sin(math.pi * t),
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
                  'assets/mascot/${widget.pose.asset}',
                  key: ValueKey(widget.pose),
                  fit: BoxFit.contain,
                  errorBuilder: (context, error, stackTrace) => Image.asset(
                    'assets/mascot/mallyong-master-v1.png',
                    fit: BoxFit.contain,
                  ),
                ),
              ),
              if (widget.pose == MallyongPose.praise)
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
