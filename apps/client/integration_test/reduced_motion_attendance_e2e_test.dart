import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:sprache/src/app.dart';
import 'package:sprache/src/config/app_config.dart';
import 'package:sprache/src/data/study_store.dart';
import 'package:sprache/src/domain/app_experience_preferences.dart';
import 'package:sprache/src/domain/study_preferences.dart';
import 'package:sprache/src/routing/app_router.dart';
import 'package:sprache/src/services/app_clock.dart';
import 'package:sprache/src/state/app_state.dart';
import 'package:sprache/src/state/connection_state.dart';
import 'package:sprache/src/widgets/shura_character.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Android reduced motion keeps the lesson and attendance clear', (
    tester,
  ) async {
    expect(defaultTargetPlatform, TargetPlatform.android);
    final now = DateTime(2026, 7, 30, 10);
    final store = MemoryStudyStore(
      preferences: const StudyPreferences(
        experience: AppExperiencePreferences(
          reduceMotion: true,
          soundEffectsEnabled: false,
          hapticsEnabled: false,
        ),
      ),
    );
    Widget buildApp() => ProviderScope(
      key: UniqueKey(),
      overrides: [
        studyStoreProvider.overrideWithValue(store),
        appClockProvider.overrideWithValue(() => now),
        appConfigProvider.overrideWithValue(
          const AppConfig(
            googleAndroidClientId: '',
            googleDesktopClientId: '',
            googleServerClientId: '',
            appEnvironment: 'test',
            mockMode: false,
          ),
        ),
      ],
      child: const SpracheApp(),
    );
    await tester.pumpWidget(buildApp());
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('start-guest-preview')), findsOneWidget);
    debugPrint('QA_PRODUCTION_GUEST_READY: start Android recording');
    await Future<void>.delayed(const Duration(seconds: 60));
    await tester.tap(find.byKey(const Key('start-guest-preview')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('home-header')), findsOneWidget);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(SpracheApp)),
    );
    final controller = container.read(appControllerProvider.notifier);
    final items = controller.queue(now, mode: StudyMode.meaning, itemLimit: 3);
    expect(items, hasLength(3));
    expect(
      tester.widget<ShuraCharacter>(find.byType(ShuraCharacter)).reduceMotion,
      isTrue,
    );
    await Future<void>.delayed(const Duration(seconds: 2));
    container.read(appRouterProvider).go('/study?mode=meaning&limit=3');
    await tester.pumpAndSettle();
    for (var index = 0; index < items.length; index++) {
      final session = controller.state.activeStudySession!;
      final item = items.singleWhere(
        (candidate) => candidate.id == session.itemIds[session.currentIndex],
      );
      await tester.tap(find.text(item.primaryTranslation));
      await tester.tap(find.text('정답 확인'));
      await tester.pumpAndSettle();
      await Future<void>.delayed(const Duration(seconds: 2));
      await tester.tap(find.text('다음 문제'));
      await tester.pumpAndSettle();
    }
    await controller.flushPendingWrites();
    expect(find.text('연속 1일'), findsOneWidget);
    expect(controller.state.learningDayEvents, hasLength(1));
    expect(controller.state.totalXp, 40);
    expect(find.text('출석 +10 XP'), findsOneWidget);
    expect(
      tester.widget<ShuraCharacter>(find.byType(ShuraCharacter)).reduceMotion,
      isTrue,
    );
    for (var second = 0; second < 12; second++) {
      await Future<void>.delayed(const Duration(seconds: 1));
      await tester.pump();
    }
    await tester.pumpWidget(buildApp());
    await tester.pumpAndSettle();
    final restarted = ProviderScope.containerOf(
      tester.element(find.byType(SpracheApp)),
    ).read(appControllerProvider.notifier);
    expect(find.byKey(const Key('home-header')), findsOneWidget);
    expect(restarted.state.learningDayEvents, hasLength(1));
    expect(restarted.state.totalXp, 40);
    expect(restarted.state.learnerAccessStage, LearnerAccessStage.localLearner);
    debugPrint('QA_PRODUCTION_HOME_RESTORED: stop Android recording');
    for (var second = 0; second < 20; second++) {
      await Future<void>.delayed(const Duration(seconds: 1));
      await tester.pump();
    }
    expect(tester.takeException(), isNull);
  }, timeout: const Timeout(Duration(minutes: 4)));
}
