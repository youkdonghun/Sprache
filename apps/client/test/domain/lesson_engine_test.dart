import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:sprache/src/domain/family_mode.dart';
import 'package:sprache/src/domain/language.dart';
import 'package:sprache/src/domain/learning_item.dart';
import 'package:sprache/src/domain/lesson_engine.dart';
import 'package:sprache/src/domain/picture_word.dart';
import 'package:sprache/src/domain/progress.dart';
import 'package:sprache/src/import/content_import_parser.dart';
import 'package:sprache/src/state/family_state.dart';

LearningItem _word(String id, String text, String meaning, {String? emoji}) =>
    LearningItem(
      id: id,
      kind: LearningItemKind.word,
      learningLanguage: LanguageTag.english,
      text: text,
      translations: [meaning],
      acceptedAnswers: [meaning],
      tags: [if (emoji != null) pictureTag(emoji)],
    );

void main() {
  final now = DateTime.utc(2026, 12, 4, 9);
  final pictures = [
    _word('dog', 'dog', '개', emoji: '🐶'),
    _word('cat', 'cat', '고양이', emoji: '🐱'),
    _word('apple', 'apple', '사과', emoji: '🍎'),
    _word('sun', 'sun', '해', emoji: '☀️'),
    _word('car', 'car', '자동차', emoji: '🚗'),
    _word('book', 'book', '책', emoji: '📚'),
    _word('plain', 'plain', '평범한'),
  ];

  test('kid lessons only use picture words and introduce three new ones', () {
    final plan = const LessonEngine().build(
      mode: LearnerMode.kid,
      pool: pictures,
      progress: const {},
      now: now,
      skill: 0.75,
      random: Random(1),
    );

    expect(plan.newItems, hasLength(3));
    expect(plan.questions, hasLength(6));
    expect(plan.questions.every((q) => q.target.hasPicture), isTrue);
    expect(
      plan.questions.take(3).every(
        (q) => q.type == LessonQuestionType.listenPickPicture,
      ),
      isTrue,
    );
    for (final question in plan.questions) {
      expect(question.options.where(question.isCorrect), hasLength(1));
      final pictureKeys = question.options.map((o) => o.picture).toSet();
      expect(pictureKeys, hasLength(question.options.length));
    }
  });

  test('due reviews come before new words', () {
    final progress = {
      'cat': ProgressRecord(
        itemId: 'cat',
        status: LearningStatus.review,
        currentIntervalDays: 2,
        nextReviewAt: now.subtract(const Duration(hours: 1)),
      ),
    };
    final plan = const LessonEngine().build(
      mode: LearnerMode.kid,
      pool: pictures,
      progress: progress,
      now: now,
      skill: 0.9,
      random: Random(2),
    );

    expect(plan.questions.map((q) => q.target.id), contains('cat'));
    expect(plan.newItems.map((item) => item.id), isNot(contains('cat')));
  });

  test('choices adapt to recent accuracy', () {
    expect(LessonEngine.optionCountForSkill(0.4), 2);
    expect(LessonEngine.optionCountForSkill(0.7), 3);
    expect(LessonEngine.optionCountForSkill(0.95), 4);
    expect(LessonEngine.updatedSkill(0.5, correct: true), greaterThan(0.5));
    expect(LessonEngine.updatedSkill(0.5, correct: false), lessThan(0.5));
  });

  test('teen lessons use meanings and allow typed answers', () {
    final plan = const LessonEngine().build(
      mode: LearnerMode.teen,
      pool: pictures,
      progress: const {},
      now: now,
      skill: 0.9,
      random: Random(3),
    );
    expect(plan.newItems, hasLength(5));
    expect(plan.questions.first.type, LessonQuestionType.wordToMeaning);
    expect(typedAnswerMatches('  Dog. ', pictures.first), isTrue);
    expect(typedAnswerMatches('dogs', pictures.first), isFalse);
  });

  test('stickers favour ones the child does not own yet', () {
    final owned = {for (final sticker in stickerPool.skip(1)) sticker: 1};
    final earned = awardStickers(
      owned: owned,
      perfect: false,
      random: Random(4),
    );
    expect(earned, hasLength(1));
    expect(
      awardStickers(owned: const {}, perfect: true, random: Random(5)),
      hasLength(2),
    );
  });

  test('family settings survive a JSON round trip', () {
    final settings = FamilySettings(
      mode: LearnerMode.teen,
      learnerName: '민준',
      dailyLessonGoal: 4,
      examDate: DateTime(2027, 11, 18),
      stickers: const {'🦁': 2},
      skill: 0.6,
      lessonDay: DateTime(2026, 12, 4),
      lessonsToday: 2,
      installedPackIds: const {highSchoolPackId},
    );
    final restored = FamilySettings.fromJson(settings.toJson());
    expect(restored.mode, LearnerMode.teen);
    expect(restored.learnerName, '민준');
    expect(restored.dailyLessonGoal, 4);
    expect(restored.stickers, {'🦁': 2});
    expect(restored.lessonsDoneOn(DateTime(2026, 12, 4, 20)), 2);
    expect(restored.lessonsDoneOn(DateTime(2026, 12, 5)), 0);
    expect(restored.daysUntilExam(DateTime(2027, 11, 8)), 10);
    expect(restored.installedPackIds, contains(highSchoolPackId));
    expect(FamilySettings.fromJson(const {'mode': 'nope'}).mode,
        LearnerMode.classic);
  });

  test('bundled family packs import with pictures and groups', () {
    for (final (packId, mode, minimum) in [
      (kidsPackId, LearnerMode.kid, 150),
      (highSchoolPackId, LearnerMode.teen, 2500),
    ]) {
      final raw = File('assets/content/$packId.json').readAsStringSync();
      final items = const ContentImportParser()
          .parseJson(raw, defaultLanguage: LanguageTag.english)
          .items;
      expect(items.length, greaterThanOrEqualTo(minimum), reason: packId);
      final pool = lessonPoolFor(mode, items);
      expect(pool.length, items.length, reason: packId);
      if (mode == LearnerMode.kid) {
        expect(items.every((item) => item.hasPicture), isTrue);
        expect(items.first.text, 'dog');
      }
    }
  });
}
