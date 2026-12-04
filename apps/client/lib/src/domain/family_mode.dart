import 'dart:math';

/// Who uses this device. Each child has their own device, so the mode is a
/// device-local setting and never syncs through Drive.
enum LearnerMode {
  /// The full original app with every tool.
  classic,

  /// Elementary school: pictures, sound, short lessons and stickers.
  kid,

  /// High school: vocabulary goals, exam countdown and FSRS reviews.
  teen,
}

class FamilySettings {
  const FamilySettings({
    this.mode = LearnerMode.classic,
    this.learnerName = '',
    this.dailyLessonGoal = 2,
    this.examDate,
    this.stickers = const {},
    this.skill = 0.75,
    this.lessonDay,
    this.lessonsToday = 0,
    this.installedPackIds = const {},
    this.soundEnabled = true,
    this.buddy = defaultBuddy,
    this.grade = defaultKidGrade,
  });

  factory FamilySettings.fromJson(Map<String, Object?> json) {
    final mode = LearnerMode.values
        .where((value) => value.name == json['mode'])
        .firstOrNull;
    final rawStickers = json['stickers'];
    final stickers = <String, int>{
      if (rawStickers is Map)
        for (final entry in rawStickers.entries)
          if (entry.key is String &&
              entry.value is num &&
              (entry.value as num) > 0 &&
              (entry.key as String).runes.length <= 8)
            entry.key as String: min((entry.value as num).toInt(), 9999),
    };
    final rawPacks = json['installedPackIds'];
    return FamilySettings(
      mode: mode ?? LearnerMode.classic,
      learnerName: _safeName(json['learnerName']),
      dailyLessonGoal: switch (json['dailyLessonGoal']) {
        final num goal => goal.toInt().clamp(1, 10),
        _ => 2,
      },
      examDate: switch (json['examDate']) {
        final String value => DateTime.tryParse(value),
        _ => null,
      },
      stickers: Map.unmodifiable(stickers),
      skill: switch (json['skill']) {
        final num value when value.isFinite => value.toDouble().clamp(0, 1),
        _ => 0.75,
      },
      lessonDay: switch (json['lessonDay']) {
        final String value => DateTime.tryParse(value),
        _ => null,
      },
      lessonsToday: switch (json['lessonsToday']) {
        final num value => max(0, value.toInt()),
        _ => 0,
      },
      installedPackIds: {
        if (rawPacks is List)
          for (final id in rawPacks)
            if (id is String && id.length <= 120) id,
      },
      soundEnabled: json['soundEnabled'] is bool
          ? json['soundEnabled']! as bool
          : true,
      grade: switch (json['grade']) {
        final num value => value.toInt().clamp(1, 6),
        _ => defaultKidGrade,
      },
      buddy: switch (json['buddy']) {
        final String value
            when value.isNotEmpty &&
                (value == defaultBuddy || stickerPool.contains(value)) =>
          value,
        _ => defaultBuddy,
      },
    );
  }

  final LearnerMode mode;
  final String learnerName;

  /// Lessons per day the learner aims for (kid: 1–3 is typical).
  final int dailyLessonGoal;

  /// Optional exam day for the high school countdown.
  final DateTime? examDate;

  /// Collected stickers: emoji → how many times it was earned.
  final Map<String, int> stickers;

  /// Recent accuracy (exponential moving average, 0–1). Lessons adapt their
  /// difficulty so the learner keeps succeeding about 85% of the time.
  final double skill;
  final DateTime? lessonDay;
  final int lessonsToday;
  final Set<String> installedPackIds;

  /// Parent-controlled lesson sound effects (haptics stay on).
  final bool soundEnabled;

  /// The child's chosen companion: [defaultBuddy] or a collected sticker.
  final String buddy;

  /// Elementary school grade (1–6). Grades 3+ add reading and spelling
  /// words to the picture words and lengthen lessons.
  final int grade;

  bool get isFamilyMode => mode != LearnerMode.classic;

  int get stickerCount => stickers.values.fold(0, (sum, count) => sum + count);

  int lessonsDoneOn(DateTime now) {
    final day = lessonDay;
    if (day == null) return 0;
    return day.year == now.year && day.month == now.month && day.day == now.day
        ? lessonsToday
        : 0;
  }

  /// Whole days left until [examDate], or null without an exam.
  int? daysUntilExam(DateTime now) {
    final exam = examDate;
    if (exam == null) return null;
    final today = DateTime(now.year, now.month, now.day);
    final target = DateTime(exam.year, exam.month, exam.day);
    return target.difference(today).inDays;
  }

  FamilySettings copyWith({
    LearnerMode? mode,
    String? learnerName,
    int? dailyLessonGoal,
    Object? examDate = _keep,
    Map<String, int>? stickers,
    double? skill,
    DateTime? lessonDay,
    int? lessonsToday,
    Set<String>? installedPackIds,
    bool? soundEnabled,
    String? buddy,
    int? grade,
  }) {
    return FamilySettings(
      mode: mode ?? this.mode,
      learnerName: learnerName ?? this.learnerName,
      dailyLessonGoal: dailyLessonGoal ?? this.dailyLessonGoal,
      examDate: identical(examDate, _keep)
          ? this.examDate
          : examDate as DateTime?,
      stickers: stickers ?? this.stickers,
      skill: skill ?? this.skill,
      lessonDay: lessonDay ?? this.lessonDay,
      lessonsToday: lessonsToday ?? this.lessonsToday,
      installedPackIds: installedPackIds ?? this.installedPackIds,
      soundEnabled: soundEnabled ?? this.soundEnabled,
      buddy: buddy ?? this.buddy,
      grade: (grade ?? this.grade).clamp(1, 6),
    );
  }

  Map<String, Object?> toJson() => {
    'mode': mode.name,
    'learnerName': learnerName,
    'dailyLessonGoal': dailyLessonGoal,
    if (examDate != null) 'examDate': examDate!.toIso8601String(),
    'stickers': stickers,
    'skill': skill,
    if (lessonDay != null) 'lessonDay': lessonDay!.toIso8601String(),
    'lessonsToday': lessonsToday,
    'installedPackIds': installedPackIds.toList()..sort(),
    'soundEnabled': soundEnabled,
    'buddy': buddy,
    'grade': grade,
  };
}

const Object _keep = Object();

const defaultBuddy = '🐰';

const defaultKidGrade = 3;

/// What a finished lesson gave the learner.
class LessonReward {
  const LessonReward({
    required this.stickers,
    required this.newStickers,
    required this.firstLessonToday,
  });

  final List<String> stickers;

  /// Stickers the child did not own before this lesson.
  final Set<String> newStickers;

  /// True for the day's first lesson, used for the streak banner.
  final bool firstLessonToday;
}

String _safeName(Object? value) {
  if (value is! String) return '';
  final trimmed = value.trim();
  return trimmed.runes.length <= 20
      ? trimmed
      : String.fromCharCodes(trimmed.runes.take(20));
}

/// Stickers a lesson can award. Plain, widely supported emoji only so they
/// render on older Android phones.
const stickerPool = [
  '🦁',
  '🐯',
  '🐼',
  '🐨',
  '🐸',
  '🐵',
  '🦊',
  '🐰',
  '🐻',
  '🐷',
  '🐙',
  '🦄',
  '🐬',
  '🐳',
  '🦋',
  '🐞',
  '🐢',
  '🦖',
  '🐧',
  '🦉',
  '🍓',
  '🍉',
  '🍩',
  '🍦',
  '🍭',
  '🎈',
  '🚀',
  '⚽',
  '🎸',
  '🌈',
  '⭐',
  '🌻',
  '🍄',
  '🎁',
  '👑',
  '💎',
  '🏆',
  '🎨',
  '🧸',
  '🎯',
];

/// Picks the stickers for a finished lesson: one for finishing, a bonus one
/// for a perfect lesson. Unseen stickers are favoured so the book fills up.
List<String> awardStickers({
  required Map<String, int> owned,
  required bool perfect,
  required Random random,
}) {
  final count = perfect ? 2 : 1;
  final unseen = stickerPool.where((sticker) => !owned.containsKey(sticker));
  final result = <String>[];
  for (var index = 0; index < count; index++) {
    final candidates = unseen
        .where((sticker) => !result.contains(sticker))
        .toList(growable: false);
    final pool = candidates.isNotEmpty && random.nextDouble() < 0.8
        ? candidates
        : stickerPool;
    result.add(pool[random.nextInt(pool.length)]);
  }
  return result;
}
