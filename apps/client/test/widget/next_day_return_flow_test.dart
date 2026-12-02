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

void main() {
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
    expect(find.text('연속 1일'), findsOneWidget);
    await controller.flushPendingWrites();

    await tester.pumpWidget(const SizedBox.shrink());
    now = now.add(const Duration(days: 1));
    await openApp();
    expect(find.text('복습할 표현 1개'), findsOneWidget);
    await tester.tap(find.text('복습 시작'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('study-question-card')), findsOneWidget);
    await tester.enterText(find.byType(TextField), item.text);
    await tester.tap(find.text('정답 확인'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('다음 문제'));
    await tester.pumpAndSettle();
    expect(find.text('연속 2일'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
