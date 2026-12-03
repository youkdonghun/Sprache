import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

enum LessonSound { correct, wrong, complete, sticker }

/// Short lesson sound effects plus a matching haptic tap. Audio failures
/// (missing plugin, muted device, tests) are ignored: sound is a bonus, never
/// a reason for a lesson to stop.
class LessonSoundService {
  LessonSoundService({this.enabled = true});

  final bool enabled;
  AudioPlayer? _player;

  Future<void> play(LessonSound sound) async {
    unawaited(_haptic(sound));
    if (!enabled) return;
    try {
      final player = _player ??= AudioPlayer()
        ..setReleaseMode(ReleaseMode.stop);
      await player.stop();
      await player.play(
        AssetSource('sounds/${sound.name}.wav'),
        mode: PlayerMode.lowLatency,
      );
    } catch (_) {
      // Sound effects are optional.
    }
  }

  Future<void> _haptic(LessonSound sound) async {
    try {
      switch (sound) {
        case LessonSound.correct:
        case LessonSound.sticker:
          await HapticFeedback.lightImpact();
        case LessonSound.wrong:
          await HapticFeedback.mediumImpact();
        case LessonSound.complete:
          await HapticFeedback.heavyImpact();
      }
    } catch (_) {}
  }

  Future<void> dispose() async {
    try {
      await _player?.dispose();
    } catch (_) {}
    _player = null;
  }
}

final lessonSoundServiceProvider = Provider<LessonSoundService>((ref) {
  final service = LessonSoundService();
  ref.onDispose(() => unawaited(service.dispose()));
  return service;
});
