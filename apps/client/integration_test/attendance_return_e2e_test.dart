import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:sprache/src/app.dart';
import 'package:sprache/src/data/study_store.dart';
import 'package:sprache/src/domain/study_preferences.dart';
import 'package:sprache/src/routing/app_router.dart';
import 'package:sprache/src/services/app_clock.dart';
import 'package:sprache/src/state/app_state.dart';
import 'package:sprache/src/widgets/shura_character.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Android first lesson, return review, and seventh attendance', (
    tester,
  ) async {
    expect(defaultTargetPlatform, TargetPlatform.android);
    final frameTimes = <FrameTiming>[];
    void collectFrames(List<FrameTiming> frames) => frameTimes.addAll(frames);
    SchedulerBinding.instance.addTimingsCallback(collectFrames);
    final store = MemoryStudyStore();
    var now = DateTime(2026, 7, 23, 10);

    Future<AppController> openApp() async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            studyStoreProvider.overrideWithValue(store),
            appClockProvider.overrideWithValue(() => now),
          ],
          child: const SpracheApp(),
        ),
      );
      await tester.pumpAndSettle();
      return ProviderScope.containerOf(
        tester.element(find.byType(SpracheApp)),
      ).read(appControllerProvider.notifier);
    }

    Future<void> hold([int seconds = 2]) =>
        Future<void>.delayed(Duration(seconds: seconds));

    Future<void> finishMeaning(AppController controller, int limit) async {
      final items = controller.queue(
        now,
        mode: StudyMode.meaning,
        itemLimit: limit,
      );
      expect(items, hasLength(limit));
      final router = ProviderScope.containerOf(
        tester.element(find.byType(SpracheApp)),
      ).read(appRouterProvider);
      router.go('/study?mode=meaning&limit=$limit');
      await tester.pumpAndSettle();
      for (var index = 0; index < items.length; index++) {
        final active = controller.state.activeStudySession!;
        final item = items.singleWhere(
          (candidate) => candidate.id == active.itemIds[active.currentIndex],
        );
        await tester.tap(find.text(item.primaryTranslation));
        await tester.tap(find.text('정답 확인'));
        await tester.pumpAndSettle();
        await hold(1);
        await tester.tap(find.text('다음 문제'));
        await tester.pumpAndSettle();
      }
      await controller.flushPendingWrites();
    }

    Future<void> finishReview(AppController controller) async {
      await tester.tap(find.text('복습 시작'));
      await tester.pumpAndSettle();
      final active = controller.state.activeStudySession!;
      final ids = active.itemIds;
      final items = controller.selectedItems
          .where((item) => ids.contains(item.id))
          .toList();
      for (var index = 0; index < ids.length; index++) {
        final session = controller.state.activeStudySession!;
        final item = items.singleWhere(
          (candidate) => candidate.id == session.itemIds[session.currentIndex],
        );
        if (find.byType(TextField).evaluate().isNotEmpty) {
          await tester.enterText(find.byType(TextField), item.text);
        } else {
          await tester.tap(find.text(item.primaryTranslation));
        }
        await tester.tap(find.text('정답 확인'));
        await tester.pumpAndSettle();
        await hold(1);
        await tester.tap(find.text('다음 문제'));
        await tester.pumpAndSettle();
      }
      await controller.flushPendingWrites();
    }

    var controller = await openApp();
    debugPrint('QA_READY: start Android screen recording now');
    await hold(25);
    await finishMeaning(controller, 3);
    expect(find.text('연속 1일'), findsOneWidget);
    expect(controller.state.learningDayEvents, hasLength(1));
    await hold(3);

    await tester.pumpWidget(const SizedBox.shrink());
    now = now.add(const Duration(days: 1));
    controller = await openApp();
    expect(find.text('복습할 표현 3개'), findsOneWidget);
    await hold(3);
    await finishReview(controller);
    expect(find.text('연속 2일'), findsOneWidget);
    expect(controller.state.learningDayEvents, hasLength(2));
    await hold(3);
    ProviderScope.containerOf(
      tester.element(find.byType(SpracheApp)),
    ).read(appRouterProvider).go('/stats');
    await tester.pumpAndSettle();
    await hold(3);

    for (var day = 3; day <= 7; day++) {
      await tester.pumpWidget(const SizedBox.shrink());
      now = now.add(const Duration(days: 1));
      controller = await openApp();
      await finishMeaning(controller, 5);
      expect(controller.state.learningDayEvents, hasLength(day));
      expect(find.text('연속 $day일'), findsOneWidget);
      if (day == 7) {
        expect(
          tester.widget<ShuraCharacter>(find.byType(ShuraCharacter)).pose,
          ShuraPose.milestone,
        );
      }
      await hold(day == 7 ? 5 : 2);
    }
    final earnedXp = controller.state.totalXp;
    final returnAction = find.byKey(const Key('completion-return'));
    await tester.ensureVisible(returnAction);
    await tester.tap(returnAction);
    await tester.pumpAndSettle();
    expect(controller.state.learningDayEvents, hasLength(7));
    await hold(2);
    await tester.pumpWidget(const SizedBox.shrink());
    controller = await openApp();
    expect(controller.state.learningDayEvents, hasLength(7));
    expect(controller.state.totalXp, earnedXp);
    await hold(3);
    SchedulerBinding.instance.removeTimingsCallback(collectFrames);
    final durations =
        frameTimes
            .map((frame) => frame.totalSpan.inMicroseconds / 1000)
            .toList()
          ..sort();
    if (durations.isNotEmpty) {
      final builds =
          frameTimes
              .map((frame) => frame.buildDuration.inMicroseconds / 1000)
              .toList()
            ..sort();
      final rasters =
          frameTimes
              .map((frame) => frame.rasterDuration.inMicroseconds / 1000)
              .toList()
            ..sort();
      final p95Index = ((durations.length - 1) * 0.95).round();
      debugPrint(
        'QA_JOURNEY_FRAMES_COUNT=${durations.length} '
        'QA_JOURNEY_P95_MS=${durations[p95Index]} '
        'QA_JOURNEY_BUILD_P95_MS=${builds[p95Index]} '
        'QA_JOURNEY_RASTER_P95_MS=${rasters[p95Index]} '
        'QA_JOURNEY_OVER_16_7_MS=${durations.where((ms) => ms > 16.7).length}',
      );
    }
    expect(tester.takeException(), isNull);
  }, timeout: const Timeout(Duration(minutes: 6)));
}
