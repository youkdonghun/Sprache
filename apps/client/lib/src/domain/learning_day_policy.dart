import 'study_history.dart';
import 'study_preferences.dart';

bool isLearningStreakMilestone(int days) =>
    days == 30 || (days >= 7 && days % 7 == 0);

class LearningDayEvent {
  const LearningDayEvent({
    required this.eventId,
    required this.learningDate,
    required this.occurredAtUtc,
    required this.timeZoneId,
    required this.policyVersion,
  });

  final String eventId;
  final String learningDate;
  final DateTime occurredAtUtc;
  final String timeZoneId;
  final int policyVersion;

  Map<String, Object?> toJson() => {
    'eventId': eventId,
    'learningDate': learningDate,
    'occurredAtUtc': occurredAtUtc.toUtc().toIso8601String(),
    'timeZoneId': timeZoneId,
    'policyVersion': policyVersion,
  };

  static LearningDayEvent? tryParse(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['eventId'];
    final day = raw['learningDate'];
    final at = DateTime.tryParse(raw['occurredAtUtc']?.toString() ?? '');
    final zone = raw['timeZoneId'];
    final version = raw['policyVersion'];
    if (id is! String ||
        id.isEmpty ||
        day is! String ||
        !_isDay(day) ||
        at == null ||
        zone is! String ||
        zone.isEmpty ||
        version is! int ||
        version < 0 ||
        version > 1) {
      return null;
    }
    return LearningDayEvent(
      eventId: id,
      learningDate: day,
      occurredAtUtc: at.toUtc(),
      timeZoneId: zone,
      policyVersion: version,
    );
  }
}

class StreakSummary {
  const StreakSummary({
    required this.currentDays,
    required this.longestDays,
    required this.completedToday,
    required this.lastLearningDate,
  });

  final int currentDays;
  final int longestDays;
  final bool completedToday;
  final String? lastLearningDate;
}

class LearningDayPolicy {
  const LearningDayPolicy();

  bool qualifies(StudySessionSummary session, {required bool firstLesson}) {
    if (!session.recordProgress || session.attempts == 0) return false;
    final distinct = session.itemIds.toSet().length;
    if (distinct == 0) return false;
    final completed =
        session.finalCorrectItemIds.length +
        session.wrongItemIds.difference(session.finalCorrectItemIds).length;
    // Wrong answers still count as learning when the learner reached the end.
    if (completed < distinct) return false;
    if (firstLesson) return distinct >= 3;
    if (session.mode == StudyMode.review || session.backlogRecovery) {
      return distinct >= 3 || completed == distinct;
    }
    return distinct >= 5;
  }

  LearningDayEvent eventFor(
    StudySessionSummary session, {
    required bool firstLesson,
    int policyVersion = 1,
  }) {
    if (!qualifies(session, firstLesson: firstLesson)) {
      throw ArgumentError('Session does not qualify for a learning day.');
    }
    final local = session.endedAt.toLocal();
    return LearningDayEvent(
      eventId: 'lesson:${session.sessionId}',
      learningDate: dayKey(local),
      occurredAtUtc: session.endedAt.toUtc(),
      timeZoneId: local.timeZoneName,
      policyVersion: policyVersion,
    );
  }

  List<LearningDayEvent> merge(
    Iterable<LearningDayEvent> left,
    Iterable<LearningDayEvent> right,
  ) {
    final byId = <String, LearningDayEvent>{};
    for (final event in [...left, ...right]) {
      final old = byId[event.eventId];
      if (old == null || event.occurredAtUtc.isBefore(old.occurredAtUtc)) {
        byId[event.eventId] = event;
      }
    }
    return byId.values.toList()..sort((a, b) => a.eventId.compareTo(b.eventId));
  }

  StreakSummary summarize(
    Iterable<LearningDayEvent> events, {
    required DateTime today,
  }) {
    final days = events.map((event) => event.learningDate).toSet().toList()
      ..sort();
    if (days.isEmpty) {
      return const StreakSummary(
        currentDays: 0,
        longestDays: 0,
        completedToday: false,
        lastLearningDate: null,
      );
    }
    var longest = 0;
    var run = 0;
    String? previous;
    for (final day in days) {
      run = previous != null && _nextDay(previous) == day ? run + 1 : 1;
      if (run > longest) longest = run;
      previous = day;
    }
    final todayKey = dayKey(today);
    final latest = days.last;
    final active = latest == todayKey || latest == _previousDay(todayKey);
    return StreakSummary(
      currentDays: active ? run : 0,
      longestDays: longest,
      completedToday: days.contains(todayKey),
      lastLearningDate: latest,
    );
  }

  static String dayKey(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';
}

bool _isDay(String value) {
  final date = DateTime.tryParse(value);
  return RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(value) &&
      date != null &&
      LearningDayPolicy.dayKey(date) == value;
}

String _nextDay(String value) => LearningDayPolicy.dayKey(
  DateTime.parse('${value}T00:00:00Z').add(const Duration(days: 1)),
);

String _previousDay(String value) => LearningDayPolicy.dayKey(
  DateTime.parse('${value}T00:00:00Z').subtract(const Duration(days: 1)),
);
