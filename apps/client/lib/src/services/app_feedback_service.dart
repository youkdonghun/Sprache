import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:audioplayers/audioplayers.dart';

import '../domain/app_experience_preferences.dart';
import '../domain/device_preferences.dart';

enum AppFeedbackCue { success, error, selection, combo, stamp, complete }

typedef AppExperiencePreferencesReader = AppExperiencePreferences Function();
typedef AppFeedbackEmitter = Future<void> Function(AppFeedbackCue cue);
typedef DeviceVoicePreferencesReader = DeviceVoicePreferences Function();
typedef AppFeedbackStrengthEmitter =
    Future<void> Function(AppFeedbackCue cue, DeviceFeedbackStrength strength);

/// Delivers optional, best-effort interaction feedback.
///
/// Preferences are read for every cue so a long-lived service immediately
/// follows setting changes. Emitters are injectable to keep platform feedback
/// out of business logic and make behavior deterministic in tests.
class AppFeedbackService {
  const AppFeedbackService({
    required this.readPreferences,
    this.readDevicePreferences,
    this.emitHaptic,
    this.emitSound,
    this.emitHapticWithStrength,
    this.emitSoundWithStrength,
  });

  final AppExperiencePreferencesReader readPreferences;
  final DeviceVoicePreferencesReader? readDevicePreferences;
  final AppFeedbackEmitter? emitHaptic;
  final AppFeedbackEmitter? emitSound;
  final AppFeedbackStrengthEmitter? emitHapticWithStrength;
  final AppFeedbackStrengthEmitter? emitSoundWithStrength;

  Future<void> success() => emit(AppFeedbackCue.success);

  Future<void> error() => emit(AppFeedbackCue.error);

  Future<void> selection() => emit(AppFeedbackCue.selection);

  Future<void> combo() => emit(AppFeedbackCue.combo);

  Future<void> stamp() => emit(AppFeedbackCue.stamp);

  Future<void> complete() => emit(AppFeedbackCue.complete);

  Future<void> emit(AppFeedbackCue cue) async {
    final preferences = readPreferences();
    final devicePreferences =
        readDevicePreferences?.call() ?? const DeviceVoicePreferences();
    final hapticStrength = devicePreferences.hapticStrength;
    final soundStrength = devicePreferences.soundStrength;
    await Future.wait([
      if (preferences.hapticsEnabled &&
          hapticStrength != DeviceFeedbackStrength.off)
        _emitSafely(
          'haptic',
          () => emitHapticWithStrength != null
              ? emitHapticWithStrength!(cue, hapticStrength)
              : emitHaptic != null
              ? emitHaptic!(cue)
              : _emitSystemHaptic(cue, hapticStrength),
        ),
      if (preferences.soundEffectsEnabled &&
          soundStrength != DeviceFeedbackStrength.off)
        _emitSafely(
          'sound',
          () => emitSoundWithStrength != null
              ? emitSoundWithStrength!(cue, soundStrength)
              : emitSound != null
              ? emitSound!(cue)
              : _emitSystemSound(cue, soundStrength),
        ),
    ]);
  }
}

Future<void> _emitSafely(String channel, Future<void> Function() emit) async {
  try {
    await emit();
  } on Object catch (error) {
    debugPrint('App $channel feedback failed: $error');
  }
}

Future<void> _emitSystemHaptic(
  AppFeedbackCue cue,
  DeviceFeedbackStrength strength,
) {
  return switch ((cue, strength)) {
    (_, DeviceFeedbackStrength.off) => Future.value(),
    (_, DeviceFeedbackStrength.light) => HapticFeedback.selectionClick(),
    (AppFeedbackCue.selection, DeviceFeedbackStrength.normal) =>
      HapticFeedback.selectionClick(),
    (AppFeedbackCue.success, DeviceFeedbackStrength.normal) =>
      HapticFeedback.mediumImpact(),
    (AppFeedbackCue.error, DeviceFeedbackStrength.normal) =>
      HapticFeedback.selectionClick(),
    (AppFeedbackCue.stamp, DeviceFeedbackStrength.normal) =>
      HapticFeedback.lightImpact(),
    (
      AppFeedbackCue.combo || AppFeedbackCue.complete,
      DeviceFeedbackStrength.normal,
    ) =>
      HapticFeedback.mediumImpact(),
    (AppFeedbackCue.selection, DeviceFeedbackStrength.strong) =>
      HapticFeedback.mediumImpact(),
    (AppFeedbackCue.error, DeviceFeedbackStrength.strong) =>
      HapticFeedback.mediumImpact(),
    (_, DeviceFeedbackStrength.strong) => HapticFeedback.heavyImpact(),
  };
}

Future<void> _emitSystemSound(
  AppFeedbackCue cue,
  DeviceFeedbackStrength strength,
) async {
  if (strength == DeviceFeedbackStrength.off) return;
  if (cue == AppFeedbackCue.selection) {
    await SystemSound.play(SystemSoundType.click);
    return;
  }
  final asset = switch (cue) {
    AppFeedbackCue.success => 'sounds/correct.wav',
    AppFeedbackCue.error => 'sounds/encourage.wav',
    AppFeedbackCue.combo => 'sounds/combo.wav',
    AppFeedbackCue.stamp => 'sounds/stamp.wav',
    AppFeedbackCue.complete => 'sounds/complete.wav',
    AppFeedbackCue.selection => 'sounds/correct.wav',
  };
  final player = AudioPlayer();
  try {
    await player.setVolume(switch (strength) {
      DeviceFeedbackStrength.off => 0,
      DeviceFeedbackStrength.light => 0.28,
      DeviceFeedbackStrength.normal => 0.45,
      DeviceFeedbackStrength.strong => 0.65,
    });
    await player.play(AssetSource(asset));
    await player.onPlayerComplete.first.timeout(const Duration(seconds: 2));
  } finally {
    await player.dispose();
  }
}
