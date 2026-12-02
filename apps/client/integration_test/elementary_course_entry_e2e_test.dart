import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:sprache/src/app.dart';
import 'package:sprache/src/config/app_config.dart';
import 'package:sprache/src/data/study_store.dart';
import 'package:sprache/src/domain/study_preferences.dart';
import 'package:sprache/src/domain/study_subject.dart';
import 'package:sprache/src/routing/app_router.dart';
import 'package:sprache/src/state/app_state.dart';
import 'package:sprache/src/state/connection_state.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('elementary course opens with visible progress and lazy units', (
    tester,
  ) async {
    expect(defaultTargetPlatform, TargetPlatform.android);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          studyStoreProvider.overrideWithValue(
            MemoryStudyStore(
              preferences: const StudyPreferences(
                onboardingCompleted: true,
                guestPreviewStarted: true,
              ),
            ),
          ),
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
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('home-header')), findsOneWidget);

    await tester.tap(find.byKey(const Key('shell-mobile-subject-switcher')));
    await tester.pumpAndSettle();
    final subject = find.byKey(const Key('shell-subject-elementary:en'));
    await tester.ensureVisible(subject);
    await tester.pumpAndSettle();
    final switchTime = Stopwatch()..start();
    await tester.tap(subject);
    await tester.pump();
    expect(find.byKey(const Key('subject-switch-loading')), findsOneWidget);
    await tester.pumpAndSettle();
    switchTime.stop();
    debugPrint('QA_ELEMENTARY_SWITCH_MS=${switchTime.elapsedMilliseconds}');

    final container = ProviderScope.containerOf(
      tester.element(find.byType(SpracheApp)),
    );
    expect(
      container.read(appControllerProvider).activeSubjectId,
      elementaryEnglishSubjectId,
    );
    container.read(appRouterProvider).go('/path');
    final pathTime = Stopwatch()..start();
    await tester.pumpAndSettle();
    pathTime.stop();
    debugPrint('QA_ELEMENTARY_PATH_MS=${pathTime.elapsedMilliseconds}');
    expect(find.text('슈라의 초등 기초 영어'), findsOneWidget);
    expect(find.text('초등 기초 · 34개 단원'), findsOneWidget);
    expect(find.byKey(const Key('course-unit-33')), findsNothing);
    await tester.scrollUntilVisible(
      find.byKey(const Key('course-unit-33')),
      600,
      scrollable: find.descendant(
        of: find.byKey(const Key('course-path-scroll')),
        matching: find.byType(Scrollable),
      ),
    );
    expect(find.byKey(const Key('course-unit-33')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
