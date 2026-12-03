enum LearningStatus { newItem, learning, review, mastered, suspended }

enum ReviewRating { again, hard, good, easy }

/// FSRS card phase persisted next to the legacy status so a learning or
/// relearning step survives an app restart.
enum FsrsPhase { learning, review, relearning }

class ProgressRecord {
  const ProgressRecord({
    required this.itemId,
    this.status = LearningStatus.newItem,
    this.correctCount = 0,
    this.wrongCount = 0,
    this.lapseCount = 0,
    this.currentIntervalDays = 0,
    this.nextReviewAt,
    this.lastStudiedAt,
    this.lastResult,
    this.stability,
    this.difficulty,
    this.fsrsPhase,
    this.fsrsStep,
  });

  final String itemId;
  final LearningStatus status;
  final int correctCount;
  final int wrongCount;
  final int lapseCount;
  final int currentIntervalDays;
  final DateTime? nextReviewAt;
  final DateTime? lastStudiedAt;
  final ReviewRating? lastResult;

  /// FSRS memory stability in days. Null for records that were never
  /// scheduled by FSRS (new items or progress from older app versions).
  final double? stability;

  /// FSRS item difficulty between 1 and 10.
  final double? difficulty;
  final FsrsPhase? fsrsPhase;
  final int? fsrsStep;

  int get attempts => correctCount + wrongCount;
  double get accuracy => attempts == 0 ? 0 : correctCount / attempts;

  ProgressRecord copyWith({
    LearningStatus? status,
    int? correctCount,
    int? wrongCount,
    int? lapseCount,
    int? currentIntervalDays,
    DateTime? nextReviewAt,
    DateTime? lastStudiedAt,
    ReviewRating? lastResult,
    double? stability,
    double? difficulty,
    FsrsPhase? fsrsPhase,
    Object? fsrsStep = _notProvided,
  }) {
    return ProgressRecord(
      itemId: itemId,
      status: status ?? this.status,
      correctCount: correctCount ?? this.correctCount,
      wrongCount: wrongCount ?? this.wrongCount,
      lapseCount: lapseCount ?? this.lapseCount,
      currentIntervalDays: currentIntervalDays ?? this.currentIntervalDays,
      nextReviewAt: nextReviewAt ?? this.nextReviewAt,
      lastStudiedAt: lastStudiedAt ?? this.lastStudiedAt,
      lastResult: lastResult ?? this.lastResult,
      stability: stability ?? this.stability,
      difficulty: difficulty ?? this.difficulty,
      fsrsPhase: fsrsPhase ?? this.fsrsPhase,
      fsrsStep: identical(fsrsStep, _notProvided)
          ? this.fsrsStep
          : fsrsStep as int?,
    );
  }
}

const Object _notProvided = Object();
