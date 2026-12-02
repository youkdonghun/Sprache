import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sprache/src/app.dart';
import 'package:sprache/src/data/study_store.dart';
import 'package:sprache/src/domain/study_preferences.dart';
import 'package:sprache/src/routing/app_router.dart';
import 'package:sprache/src/services/app_clock.dart';
import 'package:sprache/src/state/app_state.dart';
import 'package:sprache/src/widgets/shura_character.dart';

void main() {
  testWidgets('a short practice does not claim an attendance day', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(() {
      debugDefaultTargetPlatformOverride = null;
      tester.view.reset();
    });
    final now = DateTime.utc(2026, 7, 30, 12);
    final store = MemoryStudyStore();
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
    final container = ProviderScope.containerOf(
      tester.element(find.byType(SpracheApp)),
    );
    final controller = container.read(appControllerProvider.notifier);
    final item = controller
        .queue(now, mode: StudyMode.meaning, itemLimit: 1)
        .single;
    container.read(appRouterProvider).go('/study?mode=meaning&limit=1');
    await tester.pumpAndSettle();
    await tester.tap(find.text(item.primaryTranslation));
    await tester.tap(find.text('정답 확인'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('다음 문제'));
    await tester.pumpAndSettle();
    await controller.flushPendingWrites();
    expect(find.text('오늘 출석 전'), findsOneWidget);
    expect(controller.state.learningDayEvents, isEmpty);
    expect(controller.state.streakDays, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('saved first lesson becomes a due review on the next day', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(() {
      debugDefaultTargetPlatformOverride = null;
      tester.view.reset();
    });

    final store = MemoryStudyStore();
    var now = DateTime.utc(2026, 7, 30, 12);

    Future<void> openApp() async {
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
    }

    await openApp();
    var container = ProviderScope.containerOf(
      tester.element(find.byType(SpracheApp)),
    );
    var controller = container.read(appControllerProvider.notifier);
    final firstItems = controller.queue(
      now,
      mode: StudyMode.meaning,
      itemLimit: 3,
    );

    container.read(appRouterProvider).go('/study?mode=meaning&limit=3');
    await tester.pumpAndSettle();
    for (var attempt = 0; attempt < firstItems.length; attempt++) {
      final prompt = tester
          .widget<Text>(find.byKey(const Key('study-question-prompt')))
          .data;
      final item = firstItems.singleWhere(
        (candidate) => candidate.text == prompt,
      );
      await tester.tap(find.text(item.primaryTranslation));
      await tester.tap(find.text('정답 확인'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('다음 문제'));
      await tester.pumpAndSettle();
    }
    expect(find.text('연속 1일'), findsOneWidget);
    await controller.flushPendingWrites();
    expect(controller.state.learningDayEvents, hasLength(1));

    await tester.pumpWidget(const SizedBox.shrink());
    now = now.add(const Duration(days: 1));
    await openApp();
    expect(find.text('복습할 표현 3개'), findsOneWidget);
    await tester.tap(find.text('복습 시작'));
    await tester.pumpAndSettle();
    controller = ProviderScope.containerOf(
      tester.element(find.byType(SpracheApp)),
    ).read(appControllerProvider.notifier);
    for (var attempt = 0; attempt < firstItems.length; attempt++) {
      expect(find.byKey(const Key('study-question-card')), findsOneWidget);
      final active = controller.state.activeStudySession!;
      final item = firstItems.singleWhere(
        (candidate) => candidate.id == active.itemIds[active.currentIndex],
      );
      if (find.byType(TextField).evaluate().isNotEmpty) {
        await tester.enterText(find.byType(TextField), item.text);
      } else {
        await tester.tap(find.text(item.primaryTranslation));
      }
      await tester.tap(find.text('정답 확인'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('다음 문제'));
      await tester.pumpAndSettle();
    }
    expect(find.text('연속 2일'), findsOneWidget);
    await controller.flushPendingWrites();
    expect(controller.state.learningDayEvents, hasLength(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('seven distinct study days grant one attendance per day', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(() {
      debugDefaultTargetPlatformOverride = null;
      tester.view.reset();
    });

    final store = MemoryStudyStore();
    var now = DateTime.utc(2026, 7, 23, 12);
    for (var day = 1; day <= 7; day++) {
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
      final container = ProviderScope.containerOf(
        tester.element(find.byType(SpracheApp)),
      );
      final controller = container.read(appControllerProvider.notifier);
      final limit = day == 1 ? 3 : 5;
      final items = controller.queue(
        now,
        mode: StudyMode.meaning,
        itemLimit: limit,
      );
      container.read(appRouterProvider).go('/study?mode=meaning&limit=$limit');
      await tester.pumpAndSettle();
      for (var attempt = 0; attempt < items.length; attempt++) {
        final prompt = tester
            .widget<Text>(find.byKey(const Key('study-question-prompt')))
            .data;
        final item = items.singleWhere((candidate) => candidate.text == prompt);
        await tester.tap(find.text(item.primaryTranslation));
        await tester.tap(find.text('정답 확인'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('다음 문제'));
        await tester.pumpAndSettle();
      }
      expect(find.text('연속 $day일'), findsOneWidget);
      if (day == 7) {
        expect(
          tester.widget<ShuraCharacter>(find.byType(ShuraCharacter)).pose,
          ShuraPose.milestone,
        );
      }
      await controller.flushPendingWrites();
      expect(controller.state.learningDayEvents, hasLength(day));
      await tester.pumpWidget(const SizedBox.shrink());
      now = now.add(const Duration(days: 1));
    }
    expect(tester.takeException(), isNull);
  });
}
