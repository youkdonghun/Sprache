import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sprache/src/app.dart';
import 'package:sprache/src/data/study_store.dart';
import 'package:sprache/src/data/elementary_english_content.dart';
import 'package:sprache/src/domain/course_path.dart';
import 'package:sprache/src/domain/learning_item.dart';
import 'package:sprache/src/domain/progress.dart';
import 'package:sprache/src/domain/study_preferences.dart';
import 'package:sprache/src/domain/study_subject.dart';
import 'package:sprache/src/routing/app_router.dart';
import 'package:sprache/src/screens/study_screen.dart';
import 'package:sprache/src/services/app_clock.dart';
import 'package:sprache/src/services/tts_service.dart';
import 'package:sprache/src/state/app_state.dart';
import 'package:sprache/src/widgets/elementary_picture_cue.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'one thousand stable, distinct words have usable answer and audio modes',
    () {
      expect(elementaryEnglishContent, hasLength(1000));
      expect(
        elementaryEnglishContent.map((item) => item.id).toSet(),
        hasLength(1000),
      );
      expect(
        elementaryEnglishContent.map((item) => item.text).toSet(),
        hasLength(1000),
      );
      for (final item in elementaryEnglishContent) {
        expect(item.effectiveSubjectId, elementaryEnglishSubjectId);
        expect(item.primaryTranslation.trim(), isNotEmpty);
        expect(item.capabilities, contains(ExerciseCapability.recognition));
        expect(item.capabilities, contains(ExerciseCapability.production));
        expect(item.capabilities, contains(ExerciseCapability.listening));
      }
    },
  );

  test('dedicated course keeps twelve themed units before expansion', () {
    final path = const CoursePathBuilder().build(
      items: elementaryEnglishContent,
      progress: const {},
    );
    expect(path.units, hasLength(34));
    expect(
      path.units.take(12).every((unit) => unit.items.length == 10),
      isTrue,
    );
    expect(
      path.units.skip(12).every((unit) => unit.items.length == 40),
      isTrue,
    );
    expect(path.units.first.title, '인사와 사람');
    expect(path.units[5].title, '동물');
    expect(path.units[12].title, '기초 확장 1');
    expect(
      path.units.expand((unit) => unit.items).map((item) => item.id).toSet(),
      hasLength(1000),
    );
  });

  test('reviewed introductory and expansion words have picture cues', () {
    expect(
      elementaryEnglishContent
          .take(120)
          .where((item) => elementaryPictureSymbol(item) != null),
      hasLength(120),
    );
    expect(
      elementaryEnglishContent.where(
        (item) =>
            item.example?.isNotEmpty == true &&
            item.exampleTranslation?.isNotEmpty == true,
      ),
      hasLength(201),
    );
    expect(elementaryPictureSymbol(elementaryEnglishContent[120]), isNull);
    expect(
      elementaryEnglishContent
          .skip(120)
          .where((item) => elementaryPictureSymbol(item) != null),
      hasLength(344),
    );
    final bat = elementaryEnglishContent.singleWhere(
      (item) => item.text == 'bat',
    );
    expect(bat.primaryTranslation, '박쥐');
    expect(elementaryPictureSymbol(bat), '🦇');
    final aunt = elementaryEnglishContent.singleWhere(
      (item) => item.text == 'aunt',
    );
    expect(elementaryPictureSymbol(aunt), isNull);
    expect(
      elementaryEnglishContent
          .take(120)
          .where(
            (item) =>
                item.example?.isNotEmpty == true &&
                item.exampleTranslation?.isNotEmpty == true,
          ),
      hasLength(120),
    );
  });

  test('reviewed child senses survive regeneration with stable item IDs', () {
    const corrected = {
      'ankle': '발목',
      'along': '~을 따라',
      'balloon': '풍선',
      'cave': '동굴',
      'cushion': '방석',
      'desert': '사막',
      'plant': '심다',
      'shoulder': '어깨',
      'space': '우주',
      'stone': '돌',
      'style': '스타일',
      'supermarket': '슈퍼마켓',
      'touch': '만지다',
      'waiter': '식당 종업원',
      'wall': '벽',
      'well': '잘',
      'alright': '알겠어요',
    };
    for (final entry in corrected.entries) {
      final item = elementaryEnglishContent.singleWhere(
        (candidate) => candidate.text == entry.key,
      );
      expect(item.primaryTranslation, entry.value, reason: item.id);
    }
    expect(elementaryEnglishContent.first.id, 'elementary-en-0001');
    expect(elementaryEnglishContent.last.id, 'elementary-en-1000');
    for (final word in const [
      'a',
      'above',
      'and',
      'between',
      'the',
      'under',
      'will',
    ]) {
      final item = elementaryEnglishContent.singleWhere(
        (candidate) => candidate.text == word,
      );
      expect(item.example, isNotEmpty, reason: word);
      expect(item.exampleTranslation, isNotEmpty, reason: word);
    }
  });

  test('every reviewed picture is bundled as an image asset', () async {
    for (final item in elementaryEnglishContent.where(
      (item) => elementaryPictureSymbol(item) != null,
    )) {
      final path = elementaryPictureAsset(item);
      expect(path, isNotNull, reason: item.text);
      final bytes = await rootBundle.load(path!);
      expect(bytes.lengthInBytes, greaterThan(100), reason: item.text);
    }
  });

  test('finishing a unit does not require long-term mastery', () {
    final progress = {
      for (final item in elementaryEnglishContent.take(8))
        item.id: ProgressRecord(
          itemId: item.id,
          status: LearningStatus.learning,
          correctCount: 1,
        ),
    };
    final path = const CoursePathBuilder().build(
      items: elementaryEnglishContent,
      progress: progress,
    );
    expect(path.units.first.completed, isTrue);
    expect(path.units.first.masteryCheckpoint.achieved, isFalse);
    expect(path.recommendedUnit.index, 1);
  });

  testWidgets('empty elementary course offers the free download', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          studyStoreProvider.overrideWithValue(
            MemoryStudyStore(
              preferences: const StudyPreferences(
                onboardingCompleted: true,
                activeSubjectId: elementaryEnglishSubjectId,
              ),
            ),
          ),
        ],
        child: const SpracheApp(),
      ),
    );
    await tester.pumpAndSettle();
    final container = ProviderScope.containerOf(
      tester.element(find.byType(SpracheApp)),
    );
    container.read(appRouterProvider).go('/path');
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('download-elementary-course')), findsOneWidget);
    expect(find.byKey(const Key('course-path-scroll')), findsNothing);
  });

  testWidgets(
    'elementary path builds nearby units and still reaches the last unit',
    (tester) async {
      final store = MemoryStudyStore(
        preferences: const StudyPreferences(
          onboardingCompleted: true,
          activeSubjectId: elementaryEnglishSubjectId,
        ),
      );
      await store.saveCustomItems(elementaryEnglishContent);
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(() {
        debugDefaultTargetPlatformOverride = null;
        tester.view.reset();
      });
      await tester.pumpWidget(
        ProviderScope(
          overrides: [studyStoreProvider.overrideWithValue(store)],
          child: const SpracheApp(),
        ),
      );
      await tester.pumpAndSettle();
      final container = ProviderScope.containerOf(
        tester.element(find.byType(SpracheApp)),
      );
      final controller = container.read(appControllerProvider.notifier);
      final path = controller.coursePath;
      expect(identical(path, controller.coursePath), isTrue);
      container.read(appRouterProvider).go('/path');
      await tester.pumpAndSettle();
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
    },
  );

  testWidgets(
    'picture helps meaning study without revealing listening answers',
    (tester) async {
      final speech = _SilentTtsAdapter();
      final store = MemoryStudyStore(
        preferences: const StudyPreferences(
          onboardingCompleted: true,
          activeSubjectId: elementaryEnglishSubjectId,
        ),
      );
      await store.saveCustomItems(elementaryEnglishContent);
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(() {
        debugDefaultTargetPlatformOverride = null;
        tester.view.reset();
      });
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            studyStoreProvider.overrideWithValue(store),
            appClockProvider.overrideWithValue(() => DateTime(2026, 7, 30)),
            studyTtsServiceProvider.overrideWithValue(
              TtsService(platform: speech),
            ),
          ],
          child: const SpracheApp(),
        ),
      );
      await tester.pumpAndSettle();
      final container = ProviderScope.containerOf(
        tester.element(find.byType(SpracheApp)),
      );
      container
          .read(appControllerProvider.notifier)
          .selectSubject(elementaryEnglishSubjectId);
      final router = container.read(appRouterProvider);
      router.go('/study?mode=meaning&unit=0&limit=1');
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('elementary-picture-cue')), findsOneWidget);
      router.go('/study?mode=listening&unit=0&limit=1');
      await tester.pumpAndSettle();
      await tester.tap(find.text('끝내고 새로 시작'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('elementary-picture-cue')), findsNothing);
      speech.failSpeech = true;
      await tester.tap(find.text('발음 듣기'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('study-speech-error')), findsOneWidget);
      expect(find.textContaining('글자 단서:'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}

class _SilentTtsAdapter implements TtsPlatformAdapter {
  bool failSpeech = false;

  @override
  Future<List<Object?>> loadVoices() async => const [];

  @override
  Future<void> setLanguage(String locale) async {}

  @override
  Future<void> setVoice(Map<String, String> voice) async {}

  @override
  Future<void> setSpeechRate(double rate) async {}

  @override
  Future<void> speak(String text) async {
    if (failSpeech) throw StateError('simulated speech failure');
  }

  @override
  Future<void> stop() async {}
}
