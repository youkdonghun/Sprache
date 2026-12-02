import 'package:flutter_test/flutter_test.dart';
import 'package:sprache/src/domain/learning_day_policy.dart';
import 'package:sprache/src/domain/study_history.dart';

void main() {
  const policy = LearningDayPolicy();

  StudySessionSummary session(String id, DateTime day, int count) {
    final ids = List.generate(count, (index) => '$id-$index');
    return StudySessionSummary(
      sessionId: id,
      courseId: 'ko-en',
      startedAt: day.subtract(const Duration(minutes: 4)),
      endedAt: day,
      correctCount: count,
      wrongCount: 0,
      earnedXp: count * 10,
      itemIds: ids,
      finalCorrectItemIds: ids.toSet(),
    );
  }

  test('first lesson needs three completed items; later lessons need five', () {
    final day = DateTime.utc(2026, 12, 2, 9);
    expect(policy.qualifies(session('a', day, 2), firstLesson: true), isFalse);
    expect(policy.qualifies(session('b', day, 3), firstLesson: true), isTrue);
    expect(policy.qualifies(session('c', day, 3), firstLesson: false), isFalse);
    expect(policy.qualifies(session('d', day, 5), firstLesson: false), isTrue);
  });

  test('multiple sessions on one day yield one day and stable event IDs', () {
    final first = policy.eventFor(
      session('first', DateTime.utc(2026, 12, 1, 9), 3),
      firstLesson: true,
    );
    final second = policy.eventFor(
      session('second', DateTime.utc(2026, 12, 1, 11), 5),
      firstLesson: false,
    );
    final merged = policy.merge([first, second], [first]);
    expect(merged, hasLength(2));
    final summary = policy.summarize(merged, today: DateTime(2026, 12, 1));
    expect(summary.currentDays, 1);
    expect(summary.longestDays, 1);
    expect(summary.completedToday, isTrue);
  });

  test('a gap resets current streak without erasing longest streak', () {
    final events = <LearningDayEvent>[
      for (final day in [1, 2, 3, 5])
        LearningDayEvent(
          eventId: 'lesson:$day',
          learningDate: '2026-12-0$day',
          occurredAtUtc: DateTime.utc(2026, 12, day),
          timeZoneId: 'UTC',
          policyVersion: 1,
        ),
    ];
    final current = policy.summarize(events, today: DateTime.utc(2026, 12, 5));
    expect(current.currentDays, 1);
    expect(current.longestDays, 3);
    expect(
      policy.summarize(events, today: DateTime.utc(2026, 12, 8)).currentDays,
      0,
    );
  });
}
