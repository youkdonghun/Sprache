import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sprache/src/app.dart';
import 'package:sprache/src/data/study_store.dart';
import 'package:sprache/src/domain/family_mode.dart';
import 'package:sprache/src/domain/language.dart';
import 'package:sprache/src/import/content_import_parser.dart';
import 'package:sprache/src/domain/picture_word.dart';
import 'package:sprache/src/routing/app_router.dart';
import 'package:sprache/src/services/lesson_sound_service.dart';
import 'package:sprache/src/services/tts_service.dart';
import 'package:sprache/src/state/app_state.dart';
import 'package:sprache/src/state/device_preferences_state.dart';
import 'package:sprache/src/state/family_state.dart';

class _SilentTts implements TtsPlatformAdapter {
  final spoken = <String>[];

  @override
  Future<List<Object?>> loadVoices() async => const [];

  @override
  Future<void> setLanguage(String locale) async {}

  @override
  Future<void> setSpeechRate(double rate) async {}

  @override
  Future<void> setVoice(Map<String, String> voice) async {}

  @override
  Future<void> speak(String text) async => spoken.add(text);

  @override
  Future<void> stop() async {}
}

Future<ProviderContainer> _pumpApp(
  WidgetTester tester,
  MemoryStudyStore store,
  _SilentTts tts,
) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(400, 860);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        studyStoreProvider.overrideWithValue(store),
        lessonSoundServiceProvider.overrideWithValue(
          LessonSoundService(enabled: false),
        ),
        deviceTtsServiceProvider.overrideWithValue(TtsService(platform: tts)),
      ],
      child: const SpracheApp(),
    ),
  );
  await tester.pumpAndSettle();
  return ProviderScope.containerOf(tester.element(find.byType(SpracheApp)));
}

/// A device that already chose [mode] and has its word pack installed.
Future<MemoryStudyStore> _familyStore(
  LearnerMode mode, {
  String name = '',
}) async {
  final packId = packIdForMode(mode);
  final items = const ContentImportParser()
      .parseJson(
        File('assets/content/$packId.json').readAsStringSync(),
        defaultLanguage: LanguageTag.english,
      )
      .items;
  final store = MemoryStudyStore();
  await store.saveCustomItems(items);
  await store.saveFamilySettings(
    FamilySettings(mode: mode, learnerName: name, installedPackIds: {packId}),
  );
  return store;
}

void main() {
  testWidgets('classic devices keep the full app and offer family mode', (
    tester,
  ) async {
    final container = await _pumpApp(tester, MemoryStudyStore(), _SilentTts());
    expect(find.byKey(const Key('family-start-lesson')), findsNothing);
    container.read(appRouterProvider).go('/settings');
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('family-mode-entry')), findsOneWidget);
  });

  testWidgets('a kid device shows the picture lesson flow end to end', (
    tester,
  ) async {
    final store = await _familyStore(LearnerMode.kid, name: '하린');
    final tts = _SilentTts();
    final container = await _pumpApp(tester, store, tts);

    expect(find.text('하린, 오늘도 같이 공부해요!'), findsOneWidget);
    expect(find.text('나의 단어 여행'), findsOneWidget);
    final pictureWords = container
        .read(appControllerProvider.notifier)
        .courseItems
        .where((item) => item.hasPicture)
        .length;
    expect(pictureWords, greaterThanOrEqualTo(150));

    await tester.tap(find.byKey(const Key('family-start-lesson')));
    await tester.pumpAndSettle();
    expect(find.text('새 단어를 만나요!'), findsOneWidget);

    // Walk through the three introduction cards.
    for (var index = 0; index < 3; index++) {
      final next = find.byType(FilledButton).last;
      await tester.tap(next);
      await tester.pumpAndSettle();
    }
    expect(find.text('잘 듣고 맞는 그림을 골라요'), findsOneWidget);

    // Answer every question by tapping the picture of the spoken word until
    // the lesson ends.
    final items = container.read(appControllerProvider.notifier).courseItems;
    for (var guard = 0; guard < 20; guard++) {
      if (find.text('계속하기').evaluate().isNotEmpty) break;
      final spoken = tts.spoken.isEmpty ? '' : tts.spoken.last;
      final target = items.firstWhere(
        (item) => item.text == spoken,
        orElse: () => items.first,
      );
      final option = find.bySemanticsLabel('그림 ${target.text}');
      final textOption = find.bySemanticsLabel(target.text);
      if (option.evaluate().isNotEmpty) {
        await tester.tap(option.first);
      } else if (textOption.evaluate().isNotEmpty) {
        await tester.tap(textOption.first);
      } else {
        // Picture-to-word: the picture is shown, find its word.
        final shown = items.firstWhere(
          (item) =>
              item.picture != null &&
              find.text(item.picture!).evaluate().isNotEmpty &&
              find.bySemanticsLabel(item.text).evaluate().isNotEmpty,
        );
        await tester.tap(find.bySemanticsLabel(shown.text).first);
      }
      await tester.pump(const Duration(milliseconds: 1200));
      await tester.pumpAndSettle();
    }

    expect(find.text('계속하기'), findsOneWidget);
    expect(find.textContaining('스티커'), findsWidgets);
    final family = container.read(familyControllerProvider).settings;
    expect(family.lessonsDoneOn(DateTime.now()), 1);
    expect(family.stickerCount, greaterThanOrEqualTo(1));
    final progress = container.read(appControllerProvider).progress;
    expect(
      progress.values.where((record) => record.stability != null),
      isNotEmpty,
    );

    await tester.tap(find.text('계속하기'));
    await tester.pumpAndSettle();
    expect(find.text('나의 단어 여행'), findsOneWidget);
  });

  testWidgets('the kid settings tab needs a grown-up answer', (tester) async {
    final store = await _familyStore(LearnerMode.kid);
    await _pumpApp(tester, store, _SilentTts());

    await tester.tap(find.text('보호자'));
    await tester.pumpAndSettle();
    expect(find.text('보호자 확인'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('parent-gate-answer')), '1');
    await tester.tap(find.text('확인'));
    await tester.pumpAndSettle();
    expect(find.text('보호자 설정'), findsNothing);
  });

  testWidgets('a teen device shows the word goal home and a meaning lesson', (
    tester,
  ) async {
    final store = await _familyStore(LearnerMode.teen, name: '서준');
    await _pumpApp(tester, store, _SilentTts());

    expect(find.text('서준, 오늘의 단어 학습'), findsOneWidget);
    expect(find.textContaining('/ 2808 단어 학습'), findsOneWidget);
    await tester.tap(find.byKey(const Key('family-start-lesson')));
    await tester.pumpAndSettle();
    expect(find.text('새 단어'), findsOneWidget);
    for (var index = 0; index < 5; index++) {
      await tester.tap(find.byType(FilledButton).last);
      await tester.pumpAndSettle();
    }
    expect(find.text('알맞은 뜻을 고르세요'), findsOneWidget);
  });
}
