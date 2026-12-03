import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../state/family_state.dart';

enum LessonSound {
  correct,
  correct2,
  correct3,
  wrong,
  complete,
  pop,
  sticker,
  tap,
}

/// The rising chime for a correct answer at the given combo length.
LessonSound correctSoundForCombo(int combo) {
  if (combo >= 5) return LessonSound.correct3;
  if (combo >= 3) return LessonSound.correct2;
  return LessonSound.correct;
}

typedef LessonSoundPlayer = Future<void> Function(LessonSound sound);

/// Short lesson sound effects plus a matching haptic tap.
///
/// Each effect has its own small [AudioPool] so overlapping effects (the
/// completion fanfare and the sticker sparkle, for example) never cut each
/// other off. A parent switch turns sound off; haptics stay. Audio failures
/// (missing plugin, muted device, tests) are ignored: sound is a bonus,
/// never a reason for a lesson to stop.
class LessonSoundService {
  LessonSoundService({bool Function()? isEnabled, LessonSoundPlayer? player})
    : _isEnabled = isEnabled ?? _alwaysOn,
      _player = player;

  final bool Function() _isEnabled;
  final LessonSoundPlayer? _player;
  final _pools = <LessonSound, Future<AudioPool>>{};
  bool _disposed = false;

  static bool _alwaysOn() => true;

  bool get enabled => _isEnabled();

  /// Loads the effects a lesson needs before the first tap.
  void preload() {
    if (_player != null || !enabled) return;
    for (final sound in LessonSound.values) {
      unawaited(_pool(sound).then<void>((_) {}, onError: (Object _) {}));
    }
  }

  Future<void> play(LessonSound sound) async {
    if (_disposed) return;
    unawaited(_haptic(sound));
    if (!enabled) return;
    final player = _player;
    if (player != null) {
      await player(sound);
      return;
    }
    try {
      final pool = await _pool(sound);
      if (_disposed) return;
      await pool.start(volume: sound == LessonSound.tap ? 0.6 : 1);
    } catch (_) {
      // Sound effects are optional.
    }
  }

  Future<AudioPool> _pool(LessonSound sound) => _pools.putIfAbsent(
    sound,
    () => AudioPool.createFromAsset(
      path: 'sounds/${sound.name}.wav',
      maxPlayers: 2,
    ),
  );

  Future<void> _haptic(LessonSound sound) async {
    try {
      switch (sound) {
        case LessonSound.correct ||
            LessonSound.correct2 ||
            LessonSound.correct3 ||
            LessonSound.sticker:
          await HapticFeedback.lightImpact();
        case LessonSound.wrong:
          await HapticFeedback.mediumImpact();
        case LessonSound.complete || LessonSound.pop:
          await HapticFeedback.heavyImpact();
        case LessonSound.tap:
          await HapticFeedback.selectionClick();
      }
    } catch (_) {}
  }

  Future<void> dispose() async {
    _disposed = true;
    for (final pool in _pools.values) {
      try {
        await (await pool).dispose();
      } catch (_) {}
    }
    _pools.clear();
  }
}

final lessonSoundServiceProvider = Provider<LessonSoundService>((ref) {
  final service = LessonSoundService(
    isEnabled: () => ref.read(familyControllerProvider).settings.soundEnabled,
  );
  ref.onDispose(() => unawaited(service.dispose()));
  return service;
});
