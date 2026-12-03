import 'package:flutter_test/flutter_test.dart';
import 'package:sprache/src/domain/progress.dart';
import 'package:sprache/src/domain/scheduler.dart';

void main() {
  final scheduler = ReviewScheduler();
  final now = DateTime.utc(2026, 7, 27, 9);

  test('again keeps a new item in short-term learning and adds a lapse', () {
    const current = ProgressRecord(itemId: 'item');
    final result = scheduler.apply(
      current: current,
      rating: ReviewRating.again,
      studiedAt: now,
    );

    expect(result.status, LearningStatus.learning);
    expect(result.lapseCount, 1);
    expect(result.wrongCount, 1);
    expect(result.fsrsPhase, FsrsPhase.learning);
    expect(result.nextReviewAt!.isAfter(now), isTrue);
    expect(
      result.nextReviewAt!.difference(now),
      lessThanOrEqualTo(const Duration(minutes: 10)),
    );
    expect(result.stability, isNotNull);
    expect(result.difficulty, isNotNull);
  });

  test('good answers graduate an item and grow the interval', () {
    var record = const ProgressRecord(itemId: 'item');
    var studiedAt = now;
    final intervals = <int>[];
    for (var review = 0; review < 5; review++) {
      record = scheduler.apply(
        current: record,
        rating: ReviewRating.good,
        studiedAt: studiedAt,
      );
      intervals.add(record.currentIntervalDays);
      studiedAt = record.nextReviewAt!;
    }

    expect(
      record.status,
      isIn([LearningStatus.review, LearningStatus.mastered]),
    );
    expect(record.fsrsPhase, FsrsPhase.review);
    final reviewIntervals = intervals.where((days) => days > 0).toList();
    expect(reviewIntervals.length, greaterThanOrEqualTo(3));
    for (var index = 1; index < reviewIntervals.length; index++) {
      expect(reviewIntervals[index], greaterThan(reviewIntervals[index - 1]));
    }
  });

  test('hard items come back sooner than easy items', () {
    const seed = ProgressRecord(
      itemId: 'item',
      status: LearningStatus.review,
      correctCount: 3,
      currentIntervalDays: 10,
    );
    final hard = scheduler.apply(
      current: seed,
      rating: ReviewRating.hard,
      studiedAt: now,
    );
    final easy = scheduler.apply(
      current: seed,
      rating: ReviewRating.easy,
      studiedAt: now,
    );

    expect(hard.nextReviewAt!.isBefore(easy.nextReviewAt!), isTrue);
  });

  test('legacy progress without FSRS memory keeps its schedule scale', () {
    final current = ProgressRecord(
      itemId: 'item',
      status: LearningStatus.review,
      correctCount: 10,
      currentIntervalDays: 30,
      lastStudiedAt: now.subtract(const Duration(days: 30)),
      nextReviewAt: now,
    );
    final result = scheduler.apply(
      current: current,
      rating: ReviewRating.good,
      studiedAt: now,
    );

    expect(result.currentIntervalDays, greaterThanOrEqualTo(60));
    expect(result.status, LearningStatus.mastered);
    expect(result.stability, greaterThan(30));
  });

  test('intervals never exceed the configured maximum', () {
    final shortScheduler = ReviewScheduler(maximumIntervalDays: 20);
    final result = shortScheduler.apply(
      current: const ProgressRecord(
        itemId: 'item',
        status: LearningStatus.review,
        correctCount: 20,
        currentIntervalDays: 200,
      ),
      rating: ReviewRating.easy,
      studiedAt: now,
    );

    expect(result.currentIntervalDays, lessThanOrEqualTo(20));
  });

  test('retrievability drops as time passes', () {
    final learned = scheduler.apply(
      current: const ProgressRecord(
        itemId: 'item',
        status: LearningStatus.review,
        currentIntervalDays: 5,
      ),
      rating: ReviewRating.good,
      studiedAt: now,
    );

    final soon = scheduler.retrievability(
      learned,
      now.add(const Duration(days: 1)),
    );
    final later = scheduler.retrievability(
      learned,
      now.add(const Duration(days: 60)),
    );
    expect(soon, greaterThan(later));
    expect(scheduler.retrievability(const ProgressRecord(itemId: 'x'), now), 0);
  });

  test('automatic ratings reward quick confident answers', () {
    expect(
      ratingFromAnswer(correct: false, responseTime: Duration.zero),
      ReviewRating.again,
    );
    expect(
      ratingFromAnswer(correct: true, responseTime: const Duration(seconds: 1)),
      ReviewRating.easy,
    );
    expect(
      ratingFromAnswer(correct: true, responseTime: const Duration(seconds: 4)),
      ReviewRating.good,
    );
    expect(
      ratingFromAnswer(
        correct: true,
        responseTime: const Duration(seconds: 12),
      ),
      ReviewRating.hard,
    );
    expect(
      ratingFromAnswer(
        correct: true,
        responseTime: const Duration(seconds: 1),
        usedHint: true,
      ),
      ReviewRating.hard,
    );
  });
}
