import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sprache/src/data/elementary_english_content.dart';
import 'package:sprache/src/domain/course_path.dart';
import 'package:sprache/src/domain/learning_item.dart';
import 'package:sprache/src/domain/progress.dart';
import 'package:sprache/src/domain/study_subject.dart';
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

  test('first twelve themes have a picture cue for every word', () {
    expect(
      elementaryEnglishContent
          .take(120)
          .where((item) => elementaryPictureSymbol(item) != null),
      hasLength(120),
    );
    expect(elementaryPictureSymbol(elementaryEnglishContent[120]), isNull);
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

  test('every introductory picture is bundled as an image asset', () async {
    for (final item in elementaryEnglishContent.take(120)) {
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
}
