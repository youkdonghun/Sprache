import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:sprache/src/data/database/app_database.dart';
import 'package:sprache/src/data/study_store.dart';
import 'package:sprache/src/domain/active_study_session.dart';
import 'package:sprache/src/domain/progress.dart';
import 'package:sprache/src/domain/scheduler.dart';
import 'package:sprache/src/domain/study_history.dart';
import 'package:sprache/src/domain/study_preferences.dart';

void main() {
  test('Drift preserves completed session lineage metadata', () async {
    final database = AppDatabase(NativeDatabase.memory());
    final store = DriftStudyStore(database);
    final startedAt = DateTime.utc(2026, 7, 28, 9);
    final active =
        ActiveStudySession.started(
              sessionId: 'root',
              courseId: 'ko-en',
              mode: StudyMode.mixed,
              unitIndex: null,
              itemIds: const ['a', 'b'],
              startedAt: startedAt,
            )
            .pause(startedAt.add(const Duration(minutes: 1)))
            .resume(startedAt.add(const Duration(minutes: 2)))
            .derive(
              newSessionId: 'branch',
              nextOrigin: StudySessionOrigin.wrongAnswers,
              selectedItemIds: const ['a'],
              startedAt: startedAt.add(const Duration(minutes: 3)),
            );
    final summary = StudySessionSummary(
      sessionId: active.sessionId,
      courseId: active.courseId,
      startedAt: active.startedAt,
      endedAt: active.startedAt.add(const Duration(minutes: 2)),
      correctCount: 1,
      wrongCount: 0,
      earnedXp: 10,
      origin: active.origin,
      rootSessionId: active.lineageRootId,
      parentSessionId: active.parentSessionId,
      generation: active.generation,
      pauseCount: active.pauseCount,
      resumeCount: active.resumeCount,
      journey: active.journey,
    );

    try {
      await store.saveStudySession(summary);
      final restored = (await store.loadRecentSessions()).single;

      expect(restored.origin, StudySessionOrigin.wrongAnswers);
      expect(restored.rootSessionId, 'root');
      expect(restored.parentSessionId, 'root');
      expect(restored.generation, 1);
      expect(restored.pauseCount, 1);
      expect(restored.resumeCount, 1);
      expect(restored.journey, hasLength(4));
    } finally {
      await database.close();
    }
  });

  test('schema v1 database migrates and keeps legacy session rows', () async {
    final directory = await Directory.systemTemp.createTemp(
      'sprache-session-migration-',
    );
    final file = File('${directory.path}/legacy.sqlite');
    final startedAt = DateTime.utc(2026, 7, 27, 8);

    try {
      final currentDatabase = AppDatabase(NativeDatabase(file));
      final currentStore = DriftStudyStore(currentDatabase);
      await currentStore.saveStudySession(
        StudySessionSummary(
          sessionId: 'legacy-session',
          courseId: 'ko-en',
          startedAt: startedAt,
          endedAt: startedAt.add(const Duration(minutes: 3)),
          correctCount: 2,
          wrongCount: 1,
          earnedXp: 25,
        ),
      );
      await currentDatabase.close();

      final migratedDatabase = AppDatabase(
        NativeDatabase(
          file,
          setup: (database) {
            database.execute(
              'ALTER TABLE study_sessions DROP COLUMN metadata_json',
            );
            _dropFsrsColumns(database);
            database.execute('PRAGMA user_version = 1');
          },
        ),
      );
      final migratedStore = DriftStudyStore(migratedDatabase);
      final restored = (await migratedStore.loadRecentSessions()).single;

      expect(migratedDatabase.schemaVersion, AppDatabase.currentSchemaVersion);
      expect(restored.sessionId, 'legacy-session');
      expect(restored.correctCount, 2);
      expect(restored.origin, StudySessionOrigin.fresh);
      await migratedDatabase.close();
    } finally {
      if (directory.existsSync()) {
        await directory.delete(recursive: true);
      }
    }
  });

  test('schema v2 database gains FSRS memory columns', () async {
    final directory = await Directory.systemTemp.createTemp(
      'sprache-fsrs-migration-',
    );
    final file = File('${directory.path}/v2.sqlite');
    final studiedAt = DateTime.utc(2026, 12, 1, 8);

    try {
      final currentDatabase = AppDatabase(NativeDatabase(file));
      await DriftStudyStore(currentDatabase).saveProfile(
        StoredProfile.empty().copyWithProgress({
          'legacy': ProgressRecord(
            itemId: 'legacy',
            status: LearningStatus.review,
            correctCount: 3,
            currentIntervalDays: 6,
            nextReviewAt: studiedAt.add(const Duration(days: 6)),
            lastStudiedAt: studiedAt,
          ),
        }),
      );
      await currentDatabase.close();

      final migratedDatabase = AppDatabase(
        NativeDatabase(
          file,
          setup: (database) {
            _dropFsrsColumns(database);
            database.execute('PRAGMA user_version = 2');
          },
        ),
      );
      try {
        final store = DriftStudyStore(migratedDatabase);
        final legacy = (await store.loadProfile()).progress['legacy']!;
        expect(legacy.currentIntervalDays, 6);
        expect(legacy.stability, isNull);

        final reviewed = ReviewScheduler().apply(
          current: legacy,
          rating: ReviewRating.good,
          studiedAt: studiedAt.add(const Duration(days: 6)),
        );
        final profile = await store.loadProfile();
        await store.saveProfile(
          profile.copyWithProgress(
            {...profile.progress, 'legacy': reviewed},
            changed: {'legacy'},
          ),
        );
        final restored = (await store.loadProfile()).progress['legacy']!;
        expect(migratedDatabase.schemaVersion, 3);
        expect(restored.stability, reviewed.stability);
        expect(restored.difficulty, reviewed.difficulty);
        expect(restored.fsrsPhase, FsrsPhase.review);
        expect(restored.currentIntervalDays, greaterThan(6));
      } finally {
        await migratedDatabase.close();
      }
    } finally {
      if (directory.existsSync()) {
        await directory.delete(recursive: true);
      }
    }
  });
}

void _dropFsrsColumns(Database database) {
  for (final column in const [
    'stability',
    'difficulty',
    'fsrs_phase',
    'fsrs_step',
  ]) {
    database.execute('ALTER TABLE progress DROP COLUMN $column');
  }
}

extension on StoredProfile {
  StoredProfile copyWithProgress(
    Map<String, ProgressRecord> progress, {
    Set<String>? changed,
  }) => StoredProfile(
    selectedLanguage: selectedLanguage,
    totalXp: totalXp,
    streakDays: streakDays,
    dailyXp: dailyXp,
    badges: badges,
    driveConnected: driveConnected,
    progress: progress,
    replicaId: replicaId,
    changedProgressItemIds: changed,
  );
}
