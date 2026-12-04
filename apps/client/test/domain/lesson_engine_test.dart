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
      plan.questions
          .take(3)
          .every((q) => q.type == LessonQuestionType.listenPickPicture),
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
    expect(
      FamilySettings.fromJson(const {'mode': 'nope'}).mode,
      LearnerMode.classic,
    );
  });

  List<LearningItem> bundled(String packId) => const ContentImportParser()
      .parseJson(
        File('assets/content/$packId.json').readAsStringSync(),
        defaultLanguage: LanguageTag.english,
      )
      .items;

  test('bundled family packs import with pictures and groups', () {
    final pictureWords = bundled(kidsPackId);
    final elementary = bundled(elementaryPackId);
    final highSchool = bundled(highSchoolPackId);
    expect(pictureWords.length, greaterThanOrEqualTo(300));
    expect(pictureWords.every((item) => item.hasPicture), isTrue);
    expect(pictureWords.first.text, 'dog');
    expect(elementary.length, greaterThanOrEqualTo(500));
    expect(elementary.any((item) => item.hasPicture), isFalse);
    expect(highSchool.length, greaterThanOrEqualTo(2500));
    expect(lessonPoolFor(LearnerMode.teen, highSchool), hasLength(2808));

    // No elementary word repeats a picture word.
    final pictureTerms = pictureWords.map((item) => item.text.toLowerCase());
    expect(
      elementary.where(
        (item) => pictureTerms.contains(item.text.toLowerCase()),
      ),
      isEmpty,
    );

    // Grades widen the kid pool step by step.
    final all = [...pictureWords, ...elementary];
    final grade2 = lessonPoolFor(LearnerMode.kid, all, grade: 2);
    final grade4 = lessonPoolFor(LearnerMode.kid, all, grade: 4);
    final grade6 = lessonPoolFor(LearnerMode.kid, all, grade: 6);
    expect(grade2.length, pictureWords.length);
    expect(grade4.length, greaterThan(grade2.length));
    expect(grade6.length, all.length);
  });

  test('every bundled pack is registered as an app asset', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    for (final mode in LearnerMode.values) {
      for (final pack in bundledPacksForMode(mode)) {
        expect(
          pubspec,
          contains('assets/content/${pack.id}.json'),
          reason: pack.id,
        );
      }
    }
  });

  test('kid lessons mix reading words with picture words', () {
    final pool = [
      _word('happy', 'happy', '행복한'),
      _word('school', 'school', '학교'),
      _word('friend', 'friend', '친구'),
      ...pictures,
    ];
    final textTypes = {
      LessonQuestionType.wordToMeaning,
      LessonQuestionType.listenToMeaning,
      LessonQuestionType.meaningToWord,
      LessonQuestionType.typeWord,
    };
    var sawText = false;
    for (var seed = 0; seed < 20; seed++) {
      final plan = const LessonEngine().build(
        mode: LearnerMode.kid,
        pool: pool,
        progress: const {},
        now: now,
        skill: 0.9,
        random: Random(seed),
        questionCount: 8,
        maxNewItems: 4,
      );
      expect(plan.questions.length, lessThanOrEqualTo(8));
      for (final question in plan.questions) {
        if (question.type.usesPictures) {
          expect(question.target.hasPicture, isTrue);
          expect(question.options.every((option) => option.hasPicture), isTrue);
        }
        if (!question.target.hasPicture) {
          expect(textTypes, contains(question.type));
          sawText = true;
        }
      }
    }
    expect(sawText, isTrue);
  });
}
