import 'package:flutter_test/flutter_test.dart';
import 'package:sprache/src/data/study_store.dart';
import 'package:sprache/src/domain/study_history.dart';
import 'package:sprache/src/domain/study_subject.dart';
import 'package:sprache/src/state/app_state.dart';

void main() {
  StudySessionSummary completed(String id, DateTime day) {
    final ids = List.generate(3, (index) => '$id-$index');
    return StudySessionSummary(
      sessionId: id,
      courseId: 'ko-en',
      startedAt: day.subtract(const Duration(minutes: 3)),
      endedAt: day,
      correctCount: 3,
      wrongCount: 0,
      earnedXp: 30,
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
      controller.dispose();

      final restarted = AppController(store);
      await Future<void>.delayed(Duration.zero);
      expect(restarted.state.learningDayEvents, hasLength(1));
      expect(restarted.state.streakDays, 1);
      restarted.dispose();
    },
  );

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
      await left.mergeRemoteSnapshot(remote, markDriveConnected: false);
      expect(left.state.learningDayEvents, hasLength(2));
      left.dispose();
      right.dispose();
    },
  );

  test('elementary track selection survives restart', () async {
    final store = MemoryStudyStore();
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
