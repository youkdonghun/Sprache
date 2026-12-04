import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sprache/src/app.dart';
import 'package:sprache/src/data/study_store.dart';
import 'package:sprache/src/domain/family_mode.dart';
import 'package:sprache/src/domain/language.dart';
import 'package:sprache/src/domain/learning_item.dart';
import 'package:sprache/src/domain/picture_word.dart';
import 'package:sprache/src/import/content_import_parser.dart';
import 'package:sprache/src/routing/app_router.dart';
import 'package:sprache/src/services/lesson_sound_service.dart';
import 'package:sprache/src/services/tts_service.dart';
import 'package:sprache/src/state/app_state.dart';
import 'package:sprache/src/state/device_preferences_state.dart';
import 'package:sprache/src/state/family_state.dart';

class _FakeTts implements TtsPlatformAdapter {
  final spoken = <String>[];

  /// When set, speech does not finish until the test completes it.
  Completer<void>? hold;

  @override
  Future<List<Object?>> loadVoices() async => const [];

  @override
  Future<void> setLanguage(String locale) async {}

  @override
  Future<void> setSpeechRate(double rate) async {}

  @override
  Future<void> setVoice(Map<String, String> voice) async {}

  @override
  Future<void> speak(String text) async {
    spoken.add(text);
    final pending = hold;
    if (pending != null) await pending.future;
  }

  @override
  Future<void> stop() async {}
}

class _Harness {
  _Harness(this.container, this.tts, this.sounds);

  final ProviderContainer container;
  final _FakeTts tts;
  final List<LessonSound> sounds;

  List<LearningItem> get items =>
      container.read(appControllerProvider.notifier).courseItems;
}

Future<_Harness> _pumpApp(
  WidgetTester tester,
  MemoryStudyStore store, {
  bool reduceMotion = true,
  bool soundOn = true,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(400, 860);
  addTearDown(tester.view.reset);
  if (reduceMotion) {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
  }
  final tts = _FakeTts();
  final sounds = <LessonSound>[];
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        studyStoreProvider.overrideWithValue(store),
        lessonSoundServiceProvider.overrideWith(
          (ref) => LessonSoundService(
            isEnabled: () =>
                ref.read(familyControllerProvider).settings.soundEnabled,
            player: (sound) async => sounds.add(sound),
          ),
        ),
        deviceTtsServiceProvider.overrideWithValue(TtsService(platform: tts)),
      ],
      child: const SpracheApp(),
    ),
  );
  if (reduceMotion) {
    await tester.pumpAndSettle();
  } else {
    for (var index = 0; index < 10; index++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }
  final container = ProviderScope.containerOf(
    tester.element(find.byType(SpracheApp)),
  );
  return _Harness(container, tts, sounds);
}

/// A device that already chose [mode] and has its word packs installed.
/// Kid devices default to grade 2 (picture words only) unless [grade] says
/// otherwise.
Future<MemoryStudyStore> _familyStore(
  LearnerMode mode, {
  String name = '',
  FamilySettings? settings,
  int grade = 2,
}) async {
  final packs = bundledPacksForMode(mode);
  final items = [
    for (final pack in packs)
      ...const ContentImportParser()
          .parseJson(
            File('assets/content/${pack.id}.json').readAsStringSync(),
            defaultLanguage: LanguageTag.english,
          )
          .items,
  ];
  final store = MemoryStudyStore();
  await store.saveCustomItems(items);
  await store.saveFamilySettings(
    (settings ?? const FamilySettings()).copyWith(
      mode: mode,
      learnerName: name,
      grade: grade,
      installedPackIds: {for (final pack in packs) pack.installKey},
    ),
  );
  return store;
}

Future<void> _settle(WidgetTester tester) async {
  for (var index = 0; index < 30; index++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// Opens a lesson and taps through the new-word cards.
Future<void> _startKidLesson(WidgetTester tester, _Harness harness) async {
  harness.container.read(appRouterProvider).push('/lesson');
  await _settle(tester);
  for (var index = 0; index < 3; index++) {
    final next = find.textContaining('다음').evaluate().isNotEmpty
        ? find.textContaining('다음')
        : find.text('문제 풀러 가기!');
    await tester.tap(next.last);
    await _settle(tester);
  }
}

/// The word the current kid question asks for.
LearningItem _currentTarget(WidgetTester tester, _Harness harness) {
  final items = harness.items.where((item) => item.hasPicture).toList();
  final spoken = harness.tts.spoken.isEmpty ? '' : harness.tts.spoken.last;
  final heard = items.where((item) => item.text == spoken);
  final listening = find.text('잘 듣고 맞는 그림을 골라요').evaluate().isNotEmpty;
  final wordShown = find.text('이 단어의 그림은?').evaluate().isNotEmpty;
  if ((listening || wordShown) && heard.isNotEmpty) return heard.first;
  // Picture-to-word: the stimulus is the only 110px picture.
  return items.firstWhere(
    (item) => find
        .byWidgetPredicate(
          (widget) =>
              widget is Text &&
              widget.data == item.picture &&
              widget.style?.fontSize == 110,
        )
        .evaluate()
        .isNotEmpty,
  );
}

Finder _optionFor(LearningItem item) {
  final picture = find.bySemanticsLabel('그림 ${item.text}');
  if (picture.evaluate().isNotEmpty) return picture.first;
  return find.bySemanticsLabel(item.text).last;
}

Finder _wrongOption(LearningItem target) =>
    find.bySemanticsLabel(RegExp(r'^그림 ')).evaluate().isNotEmpty
    ? find
          .bySemanticsLabel(RegExp('^그림 (?!${RegExp.escape(target.text)}\$)'))
          .first
    : find.byWidgetPredicate((widget) => false);

double _progressValue(WidgetTester tester) =>
    tester
        .widget<LinearProgressIndicator>(
          find.byKey(const Key('lesson-progress')),
        )
        .value ??
    0;

void main() {
  testWidgets('classic devices keep the full app and offer family mode', (
    tester,
  ) async {
    final harness = await _pumpApp(tester, MemoryStudyStore());
    expect(find.byKey(const Key('family-start-lesson')), findsNothing);
    harness.container.read(appRouterProvider).go('/settings');
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('family-mode-entry')), findsOneWidget);
  });

  testWidgets('a kid device shows the picture lesson flow end to end', (
    tester,
  ) async {
    final store = await _familyStore(LearnerMode.kid, name: '하린');
    final harness = await _pumpApp(tester, store);

    expect(find.text('하린, 오늘도 같이 공부해요!'), findsOneWidget);
    expect(find.byKey(const Key('home-buddy')), findsOneWidget);
    expect(find.text('나의 단어 여행'), findsOneWidget);

    await tester.tap(find.byKey(const Key('family-start-lesson')));
    await _settle(tester);
    expect(find.text('새 단어를 만나요!'), findsOneWidget);
    harness.container.read(appRouterProvider).pop();
    await _settle(tester);

    await _startKidLesson(tester, harness);
    expect(find.text('잘 듣고 맞는 그림을 골라요'), findsOneWidget);

    for (var guard = 0; guard < 20; guard++) {
      if (find.byKey(const Key('gift-box')).evaluate().isNotEmpty ||
          find.text('계속하기').evaluate().isNotEmpty) {
        break;
      }
      await tester.tap(_optionFor(_currentTarget(tester, harness)));
      await _settle(tester);
    }

    expect(find.text('계속하기'), findsOneWidget);
    // Reduced motion shows the sticker at once instead of a gift box.
    expect(find.byKey(const Key('reward-sticker-0')), findsOneWidget);
    expect(find.byKey(const Key('streak-banner')), findsOneWidget);
    expect(harness.sounds, contains(LessonSound.complete));
    expect(harness.sounds, contains(LessonSound.correct2));
    final family = harness.container.read(familyControllerProvider).settings;
    expect(family.lessonsDoneOn(DateTime.now()), 1);
    expect(family.stickerCount, greaterThanOrEqualTo(2)); // perfect lesson
    final progress = harness.container.read(appControllerProvider).progress;
    expect(
      progress.values.where((record) => record.stability != null),
      isNotEmpty,
    );

    await tester.tap(find.text('계속하기'));
    await _settle(tester);
    expect(find.text('나의 단어 여행'), findsOneWidget);
  });

  testWidgets('the progress bar never shrinks and retries are capped', (
    tester,
  ) async {
    final store = await _familyStore(LearnerMode.kid);
    final harness = await _pumpApp(tester, store);
    await _startKidLesson(tester, harness);

    var previous = _progressValue(tester);
    var answered = 0;
    for (var guard = 0; guard < 40; guard++) {
      if (find.text('계속하기').evaluate().isNotEmpty) break;
      final target = _currentTarget(tester, harness);
      final wrong = _wrongOption(target);
      await tester.tap(
        wrong.evaluate().isNotEmpty ? wrong : _optionFor(target),
      );
      await _settle(tester);
      answered++;
      final current = _progressValue(tester);
      expect(current, greaterThanOrEqualTo(previous));
      previous = current;
      final next = find.text('계속');
      if (next.evaluate().isNotEmpty) {
        await tester.tap(next.last);
        await _settle(tester);
      }
    }

    expect(find.text('계속하기'), findsOneWidget);
    // Six questions, each asked at most three times.
    expect(answered, lessThanOrEqualTo(18));
    expect(find.text('🏆'), findsNothing);
  });

  testWidgets('a right answer waits for the word to finish before moving on', (
    tester,
  ) async {
    final store = await _familyStore(LearnerMode.kid);
    final harness = await _pumpApp(tester, store);
    await _startKidLesson(tester, harness);

    // From now on the voice keeps talking until the test lets it finish.
    final hold = Completer<void>();
    harness.tts.hold = hold;
    await tester.tap(_optionFor(_currentTarget(tester, harness)));
    await _settle(tester); // first word already finished: moves on
    expect(find.textContaining('🎉'), findsNothing);

    await tester.tap(_optionFor(_currentTarget(tester, harness)));
    await tester.pump(const Duration(milliseconds: 1700));
    // Past the 0.9 s minimum but the word is still being spoken.
    expect(find.textContaining('🎉'), findsOneWidget);

    harness.tts.hold = null;
    hold.complete();
    await _settle(tester);
    expect(find.textContaining('🎉'), findsNothing);
  });

  testWidgets('answer buttons sink while pressed unless motion is reduced', (
    tester,
  ) async {
    for (final reduce in [false, true]) {
      final store = await _familyStore(LearnerMode.kid);
      final harness = await _pumpApp(tester, store, reduceMotion: reduce);
      await _startKidLesson(tester, harness);

      final option = _optionFor(_currentTarget(tester, harness));
      final surface = find
          .descendant(
            of: option,
            matching: find.byKey(const Key('pressable-surface')),
          )
          .first;
      final gesture = await tester.startGesture(tester.getCenter(option));
      await tester.pump(const Duration(milliseconds: 120));
      final transform = tester.widget<AnimatedContainer>(surface).transform!;
      expect(transform.getTranslation().y, reduce ? 0 : 4);
      await gesture.cancel();
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('the gift box hides stickers until it is opened', (tester) async {
    final store = await _familyStore(LearnerMode.kid);
    final harness = await _pumpApp(tester, store, reduceMotion: false);
    await _startKidLesson(tester, harness);

    for (var guard = 0; guard < 20; guard++) {
      if (find.byKey(const Key('gift-box')).evaluate().isNotEmpty) break;
      await tester.tap(_optionFor(_currentTarget(tester, harness)));
      await _settle(tester);
    }

    expect(find.byKey(const Key('gift-box')), findsOneWidget);
    expect(find.byKey(const Key('reward-sticker-0')), findsNothing);
    await tester.tap(find.byKey(const Key('gift-box')));
    await _settle(tester);
    expect(find.byKey(const Key('reward-sticker-0')), findsOneWidget);
    expect(
      harness.sounds,
      containsAllInOrder([LessonSound.pop, LessonSound.sticker]),
    );
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('turning sound off silences effects', (tester) async {
    final store = await _familyStore(
      LearnerMode.kid,
      settings: const FamilySettings(soundEnabled: false),
    );
    final harness = await _pumpApp(tester, store);
    await _startKidLesson(tester, harness);
    await tester.tap(_optionFor(_currentTarget(tester, harness)));
    await _settle(tester);
    expect(harness.sounds, isEmpty);
  });

  testWidgets('the kid settings tab needs a grown-up answer', (tester) async {
    final store = await _familyStore(LearnerMode.kid);
    await _pumpApp(tester, store);

    await tester.tap(find.text('보호자'));
    await tester.pumpAndSettle();
    expect(find.text('보호자 확인'), findsOneWidget);
    final question = tester
        .widgetList<Text>(find.byType(Text))
        .map((text) => text.data ?? '')
        .firstWhere((text) => text.contains('×'));
    final left = int.parse(question.split('×').first.trim());
    expect(left, inInclusiveRange(12, 29));
    await tester.enterText(find.byKey(const Key('parent-gate-answer')), '1');
    await tester.tap(find.text('확인'));
    await tester.pumpAndSettle();
    expect(find.text('보호자 설정'), findsNothing);
  });

  testWidgets('a teen device shows the word goal home and a meaning lesson', (
    tester,
  ) async {
    final store = await _familyStore(LearnerMode.teen, name: '서준');
    await _pumpApp(tester, store);

    expect(find.text('서준, 오늘의 단어 학습'), findsOneWidget);
    expect(find.textContaining('/ 2808 단어 학습'), findsOneWidget);
    await tester.tap(find.byKey(const Key('family-start-lesson')));
    await tester.pumpAndSettle();
    expect(find.text('새 단어'), findsOneWidget);
    for (var index = 0; index < 5; index++) {
      final next = find.text('다음').evaluate().isNotEmpty
          ? find.text('다음')
          : find.text('문제 시작');
      await tester.tap(next);
      await tester.pumpAndSettle();
    }
    expect(find.text('알맞은 뜻을 고르세요'), findsOneWidget);
  });

  testWidgets('a 4th grader gets reading words and longer lessons', (
    tester,
  ) async {
    final store = await _familyStore(LearnerMode.kid, grade: 4);
    final harness = await _pumpApp(tester, store);

    // 345 picture words + 274 grade 3–4 reading words; no grade 5–6 words.
    expect(find.textContaining('/ 619 단어 학습'), findsOneWidget);
    harness.container.read(appRouterProvider).push('/lesson');
    await _settle(tester);
    var intros = 0;
    for (var guard = 0; guard < 6; guard++) {
      final next = find.textContaining('다음').evaluate().isNotEmpty
          ? find.textContaining('다음')
          : find.text('문제 풀러 가기!');
      if (next.evaluate().isEmpty) break;
      intros++;
      await tester.tap(next.last);
      await _settle(tester);
    }
    expect(intros, 4);
  });

  test('sound, buddy and rewards survive settings JSON', () {
    const settings = FamilySettings(
      soundEnabled: false,
      buddy: '🦁',
      stickers: {'🦁': 1},
    );
    final restored = FamilySettings.fromJson(settings.toJson());
    expect(restored.soundEnabled, isFalse);
    expect(restored.buddy, '🦁');
    expect(
      FamilySettings.fromJson(const {'buddy': 'not-a-sticker'}).buddy,
      defaultBuddy,
    );
    expect(correctSoundForCombo(1), LessonSound.correct);
    expect(correctSoundForCombo(3), LessonSound.correct2);
    expect(correctSoundForCombo(6), LessonSound.correct3);
  });
}
