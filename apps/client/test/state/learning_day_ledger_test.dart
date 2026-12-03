import 'package:flutter_test/flutter_test.dart';
import 'package:sprache/src/data/study_store.dart';
import 'package:sprache/src/data/elementary_english_content.dart';
import 'package:sprache/src/domain/study_history.dart';
import 'package:sprache/src/domain/study_subject.dart';
import 'package:sprache/src/state/app_state.dart';

void main() {
  StudySessionSummary completed(
    String id,
    DateTime day, {
    int count = 3,
    String courseId = 'ko-en',
  }) {
    final ids = List.generate(count, (index) => '$id-$index');
    return StudySessionSummary(
      sessionId: id,
      courseId: courseId,
      startedAt: day.subtract(const Duration(minutes: 3)),
      endedAt: day,
      correctCount: count,
      wrongCount: 0,
      earnedXp: count * 10,
      itemIds: ids,
      finalCorrectItemIds: ids.toSet(),
    );
  }

  test(
    'completed first lesson persists one attendance day after restart',
    () async {
      final store = MemoryStudyStore();
      final controller = AppController(store);
      await Future<void>.delayed(Duration.zero);
      final day = DateTime.now();
      await controller.finishSession(completed('first-lesson', day));
      await controller.finishSession(completed('first-lesson', day));
      expect(controller.state.learningDayEvents, hasLength(1));
      expect(controller.state.streakDays, 1);
      expect(controller.state.totalXp, 10);
      controller.dispose();

      final restarted = AppController(store);
      await Future<void>.delayed(Duration.zero);
      expect(restarted.state.learningDayEvents, hasLength(1));
      expect(restarted.state.streakDays, 1);
      expect(restarted.state.totalXp, 10);
      restarted.dispose();
    },
  );

  test('two offline devices grant same-day attendance XP only once', () async {
    final day = DateTime(2026, 12, 3, 12);
    final left = AppController(MemoryStudyStore());
    final right = AppController(MemoryStudyStore());
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    left.recordAnswer(
      item: left.selectedItems.first,
      correct: true,
      studiedAt: day,
      exerciseType: 'meaning',
    );
    right.recordAnswer(
      item: right.selectedItems.first,
      correct: true,
      studiedAt: day,
      exerciseType: 'meaning',
    );
    await left.finishSession(completed('left-lesson', day));
    await right.finishSession(completed('right-lesson', day));
    expect(left.state.totalXp, 20);
    expect(right.state.totalXp, 20);

    final leftSnapshot = left.exportSyncSnapshot();
    final rightSnapshot = right.exportSyncSnapshot();
    await left.mergeRemoteSnapshot(rightSnapshot, markDriveConnected: false);
    await right.mergeRemoteSnapshot(leftSnapshot, markDriveConnected: false);
    expect(left.state.totalXp, 30);
    expect(right.state.totalXp, 30);
    expect(
      left.state.learningDayEvents.map((event) => event.learningDate).toSet(),
      hasLength(1),
    );
    expect(
      right.state.learningDayEvents.map((event) => event.learningDate).toSet(),
      hasLength(1),
    );
    await left.mergeRemoteSnapshot(
      right.exportSyncSnapshot(),
      markDriveConnected: false,
    );
    expect(left.state.totalXp, 30);
    left.dispose();
    right.dispose();
  });

  test(
    'two courses on one date keep both sessions and one attendance grant',
    () async {
      final day = DateTime(2026, 12, 3, 10);
      final controller = AppController(MemoryStudyStore());
      await Future<void>.delayed(Duration.zero);
      await controller.finishSession(completed('english', day));
      await controller.finishSession(
        completed(
          'elementary',
          day.add(const Duration(hours: 1)),
          count: 5,
          courseId: elementaryEnglishSubject.courseId,
        ),
      );
      expect(controller.state.recentSessions, hasLength(2));
      expect(
        controller.state.learningDayEvents
            .map((event) => event.learningDate)
            .toSet(),
        hasLength(1),
      );
      expect(controller.state.totalXp, 10);
      controller.dispose();
    },
  );

  test('a lesson ending after midnight awards the completion date', () async {
    final endedAt = DateTime(2026, 12, 4, 0, 2);
    final controller = AppController(MemoryStudyStore());
    await Future<void>.delayed(Duration.zero);
    final session = completed('midnight', endedAt);
    expect(session.startedAt.day, 3);
    await controller.finishSession(session);
    expect(
      controller.state.learningDayEvents.single.learningDate,
      '2026-12-04',
    );
    expect(controller.state.totalXp, 10);
    controller.dispose();
  });

  test(
    'two offline devices merge distinct learning dates without max streak',
    () async {
      final yesterday = DateTime.now().subtract(const Duration(days: 1));
      final today = DateTime.now();
      final left = AppController(MemoryStudyStore());
      final right = AppController(MemoryStudyStore());
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      await left.finishSession(completed('yesterday', yesterday));
      await right.finishSession(completed('today', today));

      final remote = right.exportSyncSnapshot();
      await left.mergeRemoteSnapshot(remote, markDriveConnected: false);
      expect(left.state.learningDayEvents, hasLength(2));
      expect(left.state.streakDays, 2);
      expect(left.state.longestStreakDays, 2);
      expect(left.state.totalXp, 20);
      await left.mergeRemoteSnapshot(remote, markDriveConnected: false);
      expect(left.state.learningDayEvents, hasLength(2));
      left.dispose();
      right.dispose();
    },
  );

  test('elementary track selection survives restart', () async {
    final store = MemoryStudyStore();
    await store.saveCustomItems(elementaryEnglishContent);
    final controller = AppController(store);
    await Future<void>.delayed(Duration.zero);
    controller.selectSubject(elementaryEnglishSubjectId);
    expect(controller.selectedItems, hasLength(1000));
    expect(controller.coursePath.units, hasLength(34));
    expect(
      controller.selectedItems.first.courseId,
      elementaryEnglishSubject.courseId,
    );
    expect(controller.selectedItems.first.courseId, isNot('ko-en'));
    await controller.flushPendingWrites();
    controller.dispose();

    final restarted = AppController(store);
    await Future<void>.delayed(Duration.zero);
    expect(restarted.state.activeSubjectId, elementaryEnglishSubjectId);
    expect(restarted.selectedItems, hasLength(1000));
    restarted.dispose();
  });
}
