import 'dart:math';

import 'family_mode.dart';
import 'learning_item.dart';
import 'picture_word.dart';
import 'progress.dart';

enum LessonQuestionType {
  /// Hear the word, tap the matching picture. Works before the child reads.
  listenPickPicture,

  /// See a picture, tap the English word.
  pictureToWord,

  /// Read the English word, tap the picture.
  wordToPicture,

  /// Read the word, pick the Korean meaning.
  wordToMeaning,

  /// Read the Korean meaning, pick the word.
  meaningToWord,

  /// Hear the word, pick the Korean meaning.
  listenToMeaning,

  /// Read the Korean meaning, type the word.
  typeWord,
}

extension LessonQuestionTypeInfo on LessonQuestionType {
  bool get autoPlaysAudio =>
      this == LessonQuestionType.listenPickPicture ||
      this == LessonQuestionType.listenToMeaning;

  bool get usesPictures =>
      this == LessonQuestionType.listenPickPicture ||
      this == LessonQuestionType.wordToPicture;

  String get prompt => switch (this) {
    LessonQuestionType.listenPickPicture => '잘 듣고 맞는 그림을 골라요',
    LessonQuestionType.pictureToWord => '그림에 맞는 단어는?',
    LessonQuestionType.wordToPicture => '이 단어의 그림은?',
    LessonQuestionType.wordToMeaning => '알맞은 뜻을 고르세요',
    LessonQuestionType.meaningToWord => '알맞은 단어를 고르세요',
    LessonQuestionType.listenToMeaning => '듣고 뜻을 고르세요',
    LessonQuestionType.typeWord => '뜻을 보고 단어를 쓰세요',
  };
}

class LessonQuestion {
  const LessonQuestion({
    required this.type,
    required this.target,
    required this.options,
  });

  final LessonQuestionType type;
  final LearningItem target;

  /// Answer choices including [target]; empty for typing questions.
  final List<LearningItem> options;

  bool isCorrect(LearningItem choice) => choice.id == target.id;
}

class LessonPlan {
  const LessonPlan({required this.newItems, required this.questions});

  /// Words shown on an introduction card before they are quizzed.
  final List<LearningItem> newItems;
  final List<LessonQuestion> questions;

  bool get isEmpty => questions.isEmpty;
}

/// Builds short, adaptive lessons. Due reviews (scheduled by FSRS) come
/// first, a few new words are mixed in, and the number of answer choices
/// follows the learner's recent accuracy so they succeed about 85% of the
/// time — hard enough to learn, easy enough to keep going.
class LessonEngine {
  const LessonEngine();

  LessonPlan build({
    required LearnerMode mode,
    required List<LearningItem> pool,
    required Map<String, ProgressRecord> progress,
    required DateTime now,
    required double skill,
    required Random random,
    int? questionCount,
    int? maxNewItems,
  }) {
    final kid = mode == LearnerMode.kid;
    // Kids learn picture words and, from grade 3, reading words without a
    // picture (see lessonPoolFor).
    final usable = pool
        .where(
          (item) =>
              item.kind == LearningItemKind.word || (kid && item.hasPicture),
        )
        .toList(growable: false);
    final pictures = usable
        .where((item) => item.hasPicture)
        .toList(growable: false);
    if (usable.length < 2) {
      return const LessonPlan(newItems: [], questions: []);
    }
    final total = questionCount ?? (kid ? 6 : 10);
    final newLimit = maxNewItems ?? (kid ? 3 : 5);

    final due = <LearningItem>[];
    final fresh = <LearningItem>[];
    final learned = <LearningItem>[];
    for (final item in usable) {
      final record = progress[item.id];
      if (record == null || record.status == LearningStatus.newItem) {
        fresh.add(item);
      } else if (record.status == LearningStatus.suspended) {
        continue;
      } else if (record.nextReviewAt == null ||
          !record.nextReviewAt!.isAfter(now)) {
        due.add(item);
      } else {
        learned.add(item);
      }
    }
    due.sort(
      (left, right) => (progress[left.id]!.nextReviewAt ?? now).compareTo(
        progress[right.id]!.nextReviewAt ?? now,
      ),
    );
    // Higher priority first; equal priorities keep the pack's own order.
    final order = {for (final (index, item) in usable.indexed) item.id: index};
    fresh.sort((left, right) {
      final byPriority = right.priority.compareTo(left.priority);
      return byPriority != 0
          ? byPriority
          : order[left.id]!.compareTo(order[right.id]!);
    });
    // Practise the shakiest learned words when nothing is due yet.
    learned.sort(
      (left, right) => (progress[left.id]!.stability ?? 0).compareTo(
        progress[right.id]!.stability ?? 0,
      ),
    );

    final newItems = fresh.take(newLimit).toList(growable: false);
    final targets = <LearningItem>[
      ...due.take(max(0, total - newItems.length)),
    ];
    targets.addAll(newItems);
    for (final item in learned) {
      if (targets.length >= total) break;
      targets.add(item);
    }
    if (targets.isEmpty) {
      return const LessonPlan(newItems: [], questions: []);
    }

    final reviews = targets.where((item) => !newItems.contains(item)).toList()
      ..shuffle(random);
    final ordered = [...newItems, ...reviews];
    final optionCount = kid ? optionCountForSkill(skill) : 4;
    final questions = [
      for (final item in ordered)
        _questionFor(
          item: item,
          type: _typeFor(
            kid: kid,
            item: item,
            isNew: newItems.contains(item),
            skill: skill,
            random: random,
            canUsePictures: pictures.length >= 2,
          ),
          usable: usable,
          pictures: pictures,
          optionCount: optionCount,
          random: random,
        ),
    ];
    // A first lesson has only new words: ask each one again in a second,
    // slightly harder form so the lesson still feels complete.
    for (
      var index = 0;
      questions.length < total && index < newItems.length * 2;
      index++
    ) {
      final item = newItems[index % newItems.length];
      questions.add(
        _questionFor(
          item: item,
          type: kid && item.hasPicture && pictures.length >= 2
              ? LessonQuestionType.wordToPicture
              : LessonQuestionType.meaningToWord,
          usable: usable,
          pictures: pictures,
          optionCount: optionCount,
          random: random,
        ),
      );
    }
    return LessonPlan(newItems: newItems, questions: questions);
  }

  static int optionCountForSkill(double skill) {
    if (skill < 0.6) return 2;
    if (skill < 0.8) return 3;
    return 4;
  }

  /// Exponential moving average of correctness.
  static double updatedSkill(double skill, {required bool correct}) =>
      (skill * 0.85 + (correct ? 0.15 : 0)).clamp(0.0, 1.0);

  LessonQuestion _questionFor({
    required LearningItem item,
    required LessonQuestionType type,
    required List<LearningItem> usable,
    required List<LearningItem> pictures,
    required int optionCount,
    required Random random,
  }) => _question(
    item: item,
    type: type,
    // Picture choices must all have pictures.
    pool: type.usesPictures || type == LessonQuestionType.pictureToWord
        ? pictures
        : usable,
    optionCount: optionCount,
    random: random,
  );

  LessonQuestionType _typeFor({
    required bool kid,
    required LearningItem item,
    required bool isNew,
    required double skill,
    required Random random,
    required bool canUsePictures,
  }) {
    if (kid && item.hasPicture && canUsePictures) {
      if (isNew) return LessonQuestionType.listenPickPicture;
      const kidTypes = [
        LessonQuestionType.listenPickPicture,
        LessonQuestionType.wordToPicture,
        LessonQuestionType.pictureToWord,
      ];
      return kidTypes[random.nextInt(kidTypes.length)];
    }
    if (kid) {
      // Reading words: meaning first, spelling only for short words once
      // the child is answering confidently.
      if (isNew) return LessonQuestionType.wordToMeaning;
      final spellable =
          skill >= 0.85 && item.text.length <= 8 && !item.text.contains(' ');
      final kidTextTypes = [
        LessonQuestionType.wordToMeaning,
        LessonQuestionType.listenToMeaning,
        LessonQuestionType.meaningToWord,
        if (spellable) LessonQuestionType.typeWord,
      ];
      return kidTextTypes[random.nextInt(kidTextTypes.length)];
    }
    if (isNew) return LessonQuestionType.wordToMeaning;
    final teenTypes = [
      LessonQuestionType.wordToMeaning,
      LessonQuestionType.meaningToWord,
      LessonQuestionType.listenToMeaning,
      if (skill >= 0.8) LessonQuestionType.typeWord,
    ];
    return teenTypes[random.nextInt(teenTypes.length)];
  }

  LessonQuestion _question({
    required LearningItem item,
    required LessonQuestionType type,
    required List<LearningItem> pool,
    required int optionCount,
    required Random random,
  }) {
    if (type == LessonQuestionType.typeWord) {
      return LessonQuestion(type: type, target: item, options: const []);
    }
    String keyOf(LearningItem candidate) => switch (type) {
      LessonQuestionType.listenPickPicture ||
      LessonQuestionType.wordToPicture => candidate.picture ?? candidate.id,
      LessonQuestionType.wordToMeaning ||
      LessonQuestionType.listenToMeaning => candidate.primaryTranslation,
      _ => candidate.text.toLowerCase(),
    };
    final seen = {keyOf(item), item.text.toLowerCase()};
    final candidates = [...pool]..shuffle(random);
    final options = <LearningItem>[item];
    for (final candidate in candidates) {
      if (options.length >= optionCount) break;
      if (candidate.id == item.id) continue;
      final key = keyOf(candidate);
      if (seen.contains(key) || seen.contains(candidate.text.toLowerCase())) {
        continue;
      }
      seen
        ..add(key)
        ..add(candidate.text.toLowerCase());
      options.add(candidate);
    }
    options.shuffle(random);
    return LessonQuestion(type: type, target: item, options: options);
  }
}

/// Lenient comparison for typed answers: case, surrounding spaces and a
/// trailing period do not matter.
bool typedAnswerMatches(String typed, LearningItem target) {
  String normalize(String value) => value
      .trim()
      .toLowerCase()
      .replaceAll(RegExp(r'\s+'), ' ')
      .replaceAll(RegExp(r'[.!?]+$'), '');
  final answer = normalize(typed);
  if (answer.isEmpty) return false;
  return normalize(target.text) == answer;
}
