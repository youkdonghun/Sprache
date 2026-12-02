import 'package:flutter_test/flutter_test.dart';
import 'package:sprache/src/domain/progress.dart';
import 'package:sprache/src/domain/scheduler.dart';

void main() {
  const scheduler = ReviewScheduler();
  final now = DateTime.utc(2026, 7, 27, 9);

  test('again schedules an item ten minutes later and adds a lapse', () {
    const current = ProgressRecord(itemId: 'item');
    final result = scheduler.apply(
      current: current,
      rating: ReviewRating.again,
      studiedAt: now,
    );

    expect(result.status, LearningStatus.learning);
    expect(result.lapseCount, 1);
    expect(result.nextReviewAt, now.add(const Duration(minutes: 10)));
  });

  test('good starts at one day and grows the interval by 2.2', () {
    const current = ProgressRecord(itemId: 'item');
    final first = scheduler.apply(
      current: current,
      rating: ReviewRating.good,
      studiedAt: now,
    );
    final second = scheduler.apply(
      current: first,
      rating: ReviewRating.good,
      studiedAt: first.nextReviewAt!,
    );

    expect(first.currentIntervalDays, 1);
    expect(second.currentIntervalDays, 2);
  });

  test('high accuracy with a sixty-day interval becomes mastered', () {
    final current = ProgressRecord(
      itemId: 'item',
      status: LearningStatus.review,
      correctCount: 10,
      currentIntervalDays: 30,
      lastStudiedAt: DateTime.utc(2026, 6, 27, 9),
      nextReviewAt: DateTime.utc(2026, 7, 27, 9),
    );
    final result = scheduler.apply(
      current: current,
      rating: ReviewRating.good,
      studiedAt: now,
    );

    expect(result.currentIntervalDays, 66);
    expect(result.status, LearningStatus.mastered);
  });

  test('twenty same-day successes cannot manufacture long-term mastery', () {
    var progress = const ProgressRecord(itemId: 'item');
    for (var i = 0; i < 20; i++) {
      progress = scheduler.apply(
        current: progress,
        rating: ReviewRating.good,
        studiedAt: now.add(Duration(minutes: i)),
      );
    }
    expect(progress.currentIntervalDays, 1);
    expect(progress.status, LearningStatus.review);
    expect(progress.nextReviewAt, now.add(const Duration(days: 1)));
  });

  test('midnight does not count as delayed recall', () {
    final first = scheduler.apply(
      current: const ProgressRecord(itemId: 'item'),
      rating: ReviewRating.good,
      studiedAt: DateTime.utc(2026, 7, 27, 23, 59),
    );
    final second = scheduler.apply(
      current: first,
      rating: ReviewRating.good,
      studiedAt: DateTime.utc(2026, 7, 28, 0, 1),
    );
    expect(second.currentIntervalDays, 1);
    expect(second.nextReviewAt, first.nextReviewAt);
  });

  test('a lapse followed by a quick success schedules later recall', () {
    final failed = scheduler.apply(
      current: const ProgressRecord(itemId: 'item'),
      rating: ReviewRating.again,
      studiedAt: now,
    );
    final recovered = scheduler.apply(
      current: failed,
      rating: ReviewRating.good,
      studiedAt: now.add(const Duration(minutes: 15)),
    );
    expect(recovered.currentIntervalDays, 1);
    expect(
      recovered.nextReviewAt,
      now.add(const Duration(minutes: 15, days: 1)),
    );
  });
}
