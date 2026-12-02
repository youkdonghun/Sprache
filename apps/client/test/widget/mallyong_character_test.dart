import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sprache/src/widgets/mallyong_character.dart';

void main() {
  testWidgets('every pose has a bundled image and fits a narrow screen', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    for (final pose in MallyongPose.values) {
      final bytes = await rootBundle.load('assets/mascot/${pose.asset}');
      expect(bytes.lengthInBytes, greaterThan(1000), reason: pose.name);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: MallyongCharacter(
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
      expect(find.byType(MallyongCharacter), findsOneWidget);
    }
  });
}
