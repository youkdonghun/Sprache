import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/study_store.dart';
import '../domain/family_mode.dart';
import '../domain/language.dart';
import '../domain/learning_group.dart';
import '../domain/learning_item.dart';
import '../domain/lesson_engine.dart';
import '../domain/picture_word.dart';
import '../import/content_import_parser.dart';
import 'app_state.dart';

/// Picture words for elementary learners (bundled + published on GitHub).
const kidsPackId = 'sprache-en-kids-picture-words-2026-12';
const kidsPackGroup = '어린이 그림 단어';

/// Curated reading and spelling words for elementary grades 3–6.
const elementaryPackId = 'sprache-en-elementary-core-2026-12';
const elementaryPackGroup = '초등 필수 영단어';
const elementaryLowerLevel = '초등 3-4학년';
const elementaryUpperLevel = '초등 5-6학년';

/// NGSL-based core vocabulary for high school learners.
const highSchoolPackId = 'sprache-en-highschool-ngsl-2026-12';
const highSchoolPackGroup = '고등 필수 영단어';

/// A word pack bundled with the app. Raising [revision] makes devices that
/// installed an older copy import the new words once (existing words and
/// their progress are kept).
class BundledPack {
  const BundledPack(this.id, this.revision);

  final String id;
  final int revision;

  String get installKey => revision <= 1 ? id : '$id@$revision';
}

List<BundledPack> bundledPacksForMode(LearnerMode mode) => switch (mode) {
  LearnerMode.kid => const [
    BundledPack(kidsPackId, 2),
    BundledPack(elementaryPackId, 1),
  ],
  LearnerMode.teen => const [BundledPack(highSchoolPackId, 1)],
  LearnerMode.classic => const [],
};

/// The first bundled pack for [mode] (kept for callers that need one id).
String packIdForMode(LearnerMode mode) {
  final packs = bundledPacksForMode(mode);
  return packs.isEmpty ? '' : packs.first.id;
}

class FamilyState {
  const FamilyState({
    this.settings = const FamilySettings(),
    this.loaded = false,
    this.classicUnlocked = false,
    this.installingPack = false,
  });

  final FamilySettings settings;
  final bool loaded;

  /// A parent opened the full app on a child's device for this session.
  final bool classicUnlocked;
  final bool installingPack;

  bool get showsFamilyHome => settings.isFamilyMode && !classicUnlocked;

  FamilyState copyWith({
    FamilySettings? settings,
    bool? loaded,
    bool? classicUnlocked,
    bool? installingPack,
  }) => FamilyState(
    settings: settings ?? this.settings,
    loaded: loaded ?? this.loaded,
    classicUnlocked: classicUnlocked ?? this.classicUnlocked,
    installingPack: installingPack ?? this.installingPack,
  );
}

class FamilyController extends StateNotifier<FamilyState> {
  FamilyController(this._store, this._ref, {this.loadAsset})
    : super(const FamilyState()) {
    unawaited(_load());
  }

  final StudyStore _store;
  final Ref _ref;
  final Future<String> Function(String path)? loadAsset;
  final _random = Random();

  Future<void> _load() async {
    try {
      final settings = await _store.loadFamilySettings();
      if (mounted) state = state.copyWith(settings: settings, loaded: true);
    } catch (_) {
      if (mounted) state = state.copyWith(loaded: true);
    }
  }

  void _save(FamilySettings settings) {
    state = state.copyWith(settings: settings);
    unawaited(_store.saveFamilySettings(settings).catchError((Object _) {}));
  }

  /// Switches this device to [mode] and installs the matching word pack.
  Future<void> chooseMode(LearnerMode mode, {String? learnerName}) async {
    _save(
      state.settings.copyWith(
        mode: mode,
        learnerName: learnerName ?? state.settings.learnerName,
        dailyLessonGoal: mode == LearnerMode.teen ? 3 : 2,
      ),
    );
    state = state.copyWith(classicUnlocked: false);
    if (mode == LearnerMode.classic) return;
    _ref
        .read(appControllerProvider.notifier)
        .selectLanguage(LanguageTag.english);
    await ensurePackInstalled(mode);
  }

  void setLearnerName(String name) =>
      _save(state.settings.copyWith(learnerName: name.trim()));

  void setDailyLessonGoal(int goal) =>
      _save(state.settings.copyWith(dailyLessonGoal: goal.clamp(1, 10)));

  void setExamDate(DateTime? date) =>
      _save(state.settings.copyWith(examDate: date));

  void unlockClassic() => state = state.copyWith(classicUnlocked: true);

  void returnToFamilyHome() => state = state.copyWith(classicUnlocked: false);

  void recordAnswerSkill({required bool correct}) => _save(
    state.settings.copyWith(
      skill: LessonEngine.updatedSkill(state.settings.skill, correct: correct),
    ),
  );

  void setSoundEnabled(bool enabled) =>
      _save(state.settings.copyWith(soundEnabled: enabled));

  void setBuddy(String buddy) {
    if (buddy != defaultBuddy && !state.settings.stickers.containsKey(buddy)) {
      return;
    }
    _save(state.settings.copyWith(buddy: buddy));
  }

  /// Counts a finished lesson and returns what it earned.
  LessonReward finishLesson({required bool perfect, required DateTime now}) {
    final settings = state.settings;
    final firstToday = settings.lessonsDoneOn(now) == 0;
    final earned = settings.mode == LearnerMode.kid
        ? awardStickers(
            owned: settings.stickers,
            perfect: perfect,
            random: _random,
          )
        : const <String>[];
    final stickers = {...settings.stickers};
    final newStickers = <String>{
      for (final sticker in earned)
        if (!stickers.containsKey(sticker)) sticker,
    };
    for (final sticker in earned) {
      stickers[sticker] = (stickers[sticker] ?? 0) + 1;
    }
    final today = DateTime(now.year, now.month, now.day);
    _save(
      settings.copyWith(
        stickers: Map.unmodifiable(stickers),
        lessonDay: today,
        lessonsToday: settings.lessonsDoneOn(now) + 1,
      ),
    );
    return LessonReward(
      stickers: earned,
      newStickers: newStickers,
      firstLessonToday: firstToday,
    );
  }

  void setGrade(int grade) =>
      _save(state.settings.copyWith(grade: grade.clamp(1, 6)));

  /// Imports the bundled packs for [mode] that this device has not installed
  /// at their current revision. Safe to call repeatedly.
  Future<void> ensurePackInstalled(LearnerMode mode) async {
    if (state.installingPack) return;
    final missing = bundledPacksForMode(mode)
        .where(
          (pack) => !state.settings.installedPackIds.contains(pack.installKey),
        )
        .toList(growable: false);
    if (missing.isEmpty) return;
    final app = _ref.read(appControllerProvider.notifier);
    state = state.copyWith(installingPack: true);
    try {
      for (final pack in missing) {
        final raw = await (loadAsset ?? rootBundle.loadString)(
          'assets/content/${pack.id}.json',
        );
        final items = await compute(_parseBundledPack, raw);
        // Keeps existing words (and their progress); adds the new ones.
        await app.importItems(items);
        _save(
          state.settings.copyWith(
            installedPackIds: {
              ...state.settings.installedPackIds,
              pack.installKey,
            },
          ),
        );
      }
    } finally {
      if (mounted) state = state.copyWith(installingPack: false);
    }
  }
}

List<LearningItem> _parseBundledPack(String raw) => const ContentImportParser()
    .parseJson(raw, defaultLanguage: LanguageTag.english)
    .items;

/// Items a lesson draws from for the current mode. Kid lessons always use
/// picture words; from grade 3 they add the elementary reading words, and
/// from grade 5 the upper-grade words too.
List<LearningItem> lessonPoolFor(
  LearnerMode mode,
  List<LearningItem> items, {
  int grade = defaultKidGrade,
}) {
  switch (mode) {
    case LearnerMode.kid:
      final levels = {
        if (grade >= 3) elementaryLowerLevel,
        if (grade >= 5) elementaryUpperLevel,
      };
      return items
          .where(
            (item) =>
                item.hasPicture ||
                (item.kind == LearningItemKind.word &&
                    item.tags.any(levels.contains)),
          )
          .toList(growable: false);
    case LearnerMode.teen:
      final tag = learningGroupTag(highSchoolPackGroup);
      final pack = items
          .where(
            (item) =>
                item.kind == LearningItemKind.word && item.tags.contains(tag),
          )
          .toList(growable: false);
      return pack.isNotEmpty
          ? pack
          : items
                .where((item) => item.kind == LearningItemKind.word)
                .toList(growable: false);
    case LearnerMode.classic:
      return items;
  }
}

final familyControllerProvider =
    StateNotifierProvider<FamilyController, FamilyState>(
      (ref) => FamilyController(ref.watch(studyStoreProvider), ref),
    );
