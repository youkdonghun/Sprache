import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sprache/src/widgets/shura_character.dart';

void main() {
  testWidgets('answer poses stay within a small decoded image budget', (
    tester,
  ) async {
    final cache = PaintingBinding.instance.imageCache;
    cache.clear();
    await tester.pumpWidget(const MaterialApp(home: SizedBox.shrink()));
    final context = tester.element(find.byType(MaterialApp));
    await tester.runAsync(() async {
      for (final pose in [
        ShuraPose.correct,
        ShuraPose.encourage,
        ShuraPose.combo,
        ShuraPose.praise,
        ShuraPose.sticker,
        ShuraPose.lessonComplete,
        ShuraPose.milestone,
      ]) {
        await precacheImage(
          ResizeImage(
            AssetImage('assets/shura/${pose.asset}'),
            width: ShuraCharacter.imageCacheWidth,
          ),
          context,
        );
      }
    });
    expect(cache.currentSizeBytes, lessThan(16 * 1024 * 1024));
    cache.clear();
  });

  testWidgets('every pose has a bundled image and fits a narrow screen', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    for (final pose in ShuraPose.values) {
      final bytes = await rootBundle.load('assets/shura/${pose.asset}');
      expect(bytes.lengthInBytes, greaterThan(1000), reason: pose.name);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: ShuraCharacter(
                pose: pose,
                width: 160,
                height: 160,
                reduceMotion: true,
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull, reason: pose.name);
      expect(find.byType(ShuraCharacter), findsOneWidget);
    }
  });

  testWidgets('idle pose moves in short pulses and settles between them', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(child: ShuraCharacter(pose: ShuraPose.idle)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final image = find.byType(Image).first;
    final restingPosition = tester.getTopLeft(image);

    await tester.pump(const Duration(seconds: 4));
    await tester.pump(const Duration(milliseconds: 325));
    expect(tester.getTopLeft(image).dy, lessThan(restingPosition.dy));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(image).dy, closeTo(restingPosition.dy, 0.1));
  });
}
