import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sprache/src/widgets/study_celebration_effect.dart';

void main() {
  testWidgets('celebration stops animating and honors motion settings', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: SizedBox.square(
          dimension: 184,
          child: StudyCelebrationEffect(
            kind: StudyCelebrationKind.attendance,
            enabled: true,
            reduceMotion: false,
          ),
        ),
      ),
    );
    expect(
      find.byKey(const Key('study-celebration-attendance')),
      findsOneWidget,
    );
    await tester.pump(const Duration(milliseconds: 1200));
    expect(tester.binding.transientCallbackCount, 0);

    await tester.pumpWidget(
      const MaterialApp(
        home: SizedBox.square(
          dimension: 184,
          child: StudyCelebrationEffect(
            kind: StudyCelebrationKind.attendance,
            enabled: true,
            reduceMotion: true,
          ),
        ),
      ),
    );
    expect(find.byKey(const Key('study-celebration-attendance')), findsNothing);
    expect(tester.binding.transientCallbackCount, 0);
  });
}
