import 'app_state.dart';
import '../domain/learning_day_policy.dart';

extension AppStateDailyView on AppState {
  int currentStreakDaysAt(DateTime localDate) {
    if (learningDayEvents.isNotEmpty) {
      return const LearningDayPolicy()
          .summarize(learningDayEvents, today: localDate)
          .currentDays;
    }
    final last = lastStudyDate;
    if (last == null) return 0;
    final today = DateTime.utc(localDate.year, localDate.month, localDate.day);
    final studied = DateTime.utc(last.year, last.month, last.day);
    final elapsed = today.difference(studied).inDays;
    return elapsed >= 0 && elapsed <= 1 ? streakDays : 0;
  }

  int activeCourseDailyXpAt(DateTime localDate) {
    final lastDate = lastStudyDate;
    if (lastDate != null &&
        (lastDate.year != localDate.year ||
            lastDate.month != localDate.month ||
            lastDate.day != localDate.day)) {
      return 0;
    }
    return activeCourseDailyXp;
  }
}
