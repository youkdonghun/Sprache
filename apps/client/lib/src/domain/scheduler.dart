import 'dart:math';

import 'package:fsrs/fsrs.dart' as fsrs;

import 'progress.dart';

/// Spaced-repetition scheduler backed by FSRS (open-spaced-repetition/dart-fsrs,
/// MIT). Each item keeps its own stability and difficulty, so words a learner
/// finds hard come back sooner than words they already know.
///
/// Progress written by older app versions only has an interval in days; the
/// first FSRS review seeds stability from that interval so nobody loses their
/// existing review schedule.
class ReviewScheduler {
  ReviewScheduler({
    double desiredRetention = 0.9,
    int maximumIntervalDays = 365,
  }) : _scheduler = fsrs.Scheduler(
         desiredRetention: desiredRetention,
         maximumInterval: maximumIntervalDays,
         // Deterministic intervals keep previews, tests and sync merges stable.
         enableFuzzing: false,
       );

  final fsrs.Scheduler _scheduler;

  ProgressRecord apply({
    required ProgressRecord current,
    required ReviewRating rating,
    required DateTime studiedAt,
  }) {
    final reviewedAtUtc = studiedAt.toUtc();
    final reviewed = _scheduler
        .reviewCard(
          _cardFor(current, reviewedAtUtc),
          _ratingFor(rating),
          reviewDateTime: reviewedAtUtc,
        )
        .card;
    final due = studiedAt.isUtc ? reviewed.due : reviewed.due.toLocal();
    final interval = max(0, reviewed.due.difference(reviewedAtUtc).inDays);
    final phase = switch (reviewed.state) {
      fsrs.State.learning => FsrsPhase.learning,
      fsrs.State.review => FsrsPhase.review,
      fsrs.State.relearning => FsrsPhase.relearning,
    };

    if (rating == ReviewRating.again) {
      return current.copyWith(
        status: LearningStatus.learning,
        wrongCount: current.wrongCount + 1,
        lapseCount: current.lapseCount + 1,
        currentIntervalDays: interval,
        nextReviewAt: due,
        lastStudiedAt: studiedAt,
        lastResult: rating,
        stability: reviewed.stability,
        difficulty: reviewed.difficulty,
        fsrsPhase: phase,
        fsrsStep: reviewed.step,
      );
    }

    final correctCount = current.correctCount + 1;
    final attempts = correctCount + current.wrongCount;
    final accuracy = attempts == 0 ? 0 : correctCount / attempts;
    final status = phase != FsrsPhase.review
        ? LearningStatus.learning
        : interval >= 60 && accuracy >= 0.9
        ? LearningStatus.mastered
        : LearningStatus.review;

    return current.copyWith(
      status: status,
      correctCount: correctCount,
      currentIntervalDays: interval,
      nextReviewAt: due,
      lastStudiedAt: studiedAt,
      lastResult: rating,
      stability: reviewed.stability,
      difficulty: reviewed.difficulty,
      fsrsPhase: phase,
      fsrsStep: reviewed.step,
    );
  }

  /// Probability (0–1) that the learner still remembers the item now.
  /// New items report 0.
  double retrievability(ProgressRecord record, DateTime now) {
    if (record.stability == null && record.currentIntervalDays <= 0) return 0;
    return _scheduler.getCardRetrievability(
      _cardFor(record, now.toUtc()),
      currentDateTime: now.toUtc(),
    );
  }

  fsrs.Card _cardFor(ProgressRecord record, DateTime nowUtc) {
    final due = record.nextReviewAt?.toUtc() ?? nowUtc;
    final lastReview = record.lastStudiedAt?.toUtc();
    if (record.stability != null && record.difficulty != null) {
      final state = switch (record.fsrsPhase) {
        FsrsPhase.review || null => fsrs.State.review,
        FsrsPhase.learning => fsrs.State.learning,
        FsrsPhase.relearning => fsrs.State.relearning,
      };
      return fsrs.Card(
        cardId: 0,
        state: state,
        step: state == fsrs.State.review ? null : (record.fsrsStep ?? 0),
        stability: record.stability,
        difficulty: record.difficulty,
        due: due,
        lastReview: lastReview,
      );
    }
    if (record.currentIntervalDays > 0) {
      // Legacy progress: treat the stored interval as the memory stability.
      return fsrs.Card(
        cardId: 0,
        state: fsrs.State.review,
        stability: record.currentIntervalDays.toDouble(),
        difficulty: 5,
        due: due,
        lastReview:
            lastReview ??
            due.subtract(Duration(days: record.currentIntervalDays)),
      );
    }
    return fsrs.Card(cardId: 0, due: nowUtc);
  }

  static fsrs.Rating _ratingFor(ReviewRating rating) => switch (rating) {
    ReviewRating.again => fsrs.Rating.again,
    ReviewRating.hard => fsrs.Rating.hard,
    ReviewRating.good => fsrs.Rating.good,
    ReviewRating.easy => fsrs.Rating.easy,
  };
}

/// Turns an automatically graded answer into an FSRS rating so young
/// learners never have to judge "hard" or "easy" themselves.
ReviewRating ratingFromAnswer({
  required bool correct,
  required Duration responseTime,
  bool usedHint = false,
}) {
  if (!correct) return ReviewRating.again;
  if (usedHint || responseTime > const Duration(seconds: 8)) {
    return ReviewRating.hard;
  }
  if (responseTime < const Duration(milliseconds: 2500)) {
    return ReviewRating.easy;
  }
  return ReviewRating.good;
}
