import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../domain/family_mode.dart';
import '../../domain/language.dart';
import '../../domain/learning_item.dart';
import '../../domain/lesson_engine.dart';
import '../../domain/picture_word.dart';
import '../../domain/progress.dart';
import '../../domain/scheduler.dart';
import '../../domain/study_history.dart';
import '../../services/lesson_sound_service.dart';
import '../../state/app_state.dart';
import '../../state/device_preferences_state.dart';
import '../../state/family_state.dart';
import '../../widgets/confetti_burst.dart';
import '../../widgets/family_motion.dart';
import 'family_theme.dart';

/// A short Duolingo-style lesson: meet a few new words, then answer one-tap
/// questions. Missed words come back (at most twice, with reshuffled
/// choices) before the lesson ends, and every first answer is graded
/// automatically into an FSRS review.
class LessonScreen extends ConsumerStatefulWidget {
  const LessonScreen({super.key, this.random});

  final Random? random;

  @override
  ConsumerState<LessonScreen> createState() => _LessonScreenState();
}

enum _Phase { intro, question, finished }

/// One question in the running queue. [slot] is the position in the
/// original plan, so retries of a missed word share its progress slot.
class _Entry {
  const _Entry(this.question, this.slot);

  final LessonQuestion question;
  final int slot;
}

/// Combo lengths that get a celebration.
const _comboMilestones = {3, 5, 8};
const _maxRetriesPerSlot = 2;

class _LessonScreenState extends ConsumerState<LessonScreen> {
  late final Random _random = widget.random ?? Random();
  late final LearnerMode _mode;
  late final DateTime _startedAt;
  late final int _startXp;
  late final LessonPlan _plan;
  late final List<_Entry> _queue;
  late final int _originalCount;

  _Phase _phase = _Phase.intro;
  int _introIndex = 0;
  int _introTaps = 0;
  int _position = 0;
  int _answeredCount = 0;
  LearningItem? _chosen;
  bool? _correct;
  int _combo = 0;
  int _bestCombo = 0;
  int _miniConfetti = 0;
  final _resolvedSlots = <int>{};
  final _retries = <int, int>{};
  final _recorded = <String>{};
  final _firstTryCorrect = <String>{};
  final _wrongItemIds = <String>{};
  DateTime _questionShownAt = DateTime.now();
  Future<void> _currentSpeech = Future<void>.value();
  int _advanceGeneration = 0;
  final _timers = <Timer>[];
  final _typedController = TextEditingController();

  LessonReward? _reward;
  bool _boxOpened = false;
  bool _showStreakBanner = false;

  bool get _kid => _mode == LearnerMode.kid;
  LessonQuestion get _question => _queue[_position].question;
  double get _progress =>
      _originalCount == 0 ? 0 : _resolvedSlots.length / _originalCount;

  @override
  void initState() {
    super.initState();
    final family = ref.read(familyControllerProvider).settings;
    final app = ref.read(appControllerProvider);
    final controller = ref.read(appControllerProvider.notifier);
    _mode = family.mode == LearnerMode.classic ? LearnerMode.teen : family.mode;
    _startedAt = DateTime.now();
    _startXp = app.totalXp;
    _plan = const LessonEngine().build(
      mode: _mode,
      pool: lessonPoolFor(_mode, controller.courseItems, grade: family.grade),
      progress: app.progress,
      now: _startedAt,
      skill: family.skill,
      random: _random,
      // Older children get slightly longer lessons with more new words.
      questionCount: _mode == LearnerMode.kid && family.grade >= 3 ? 8 : null,
      maxNewItems: _mode == LearnerMode.kid && family.grade >= 3 ? 4 : null,
    );
    _queue = [
      for (final (index, question) in _plan.questions.indexed)
        _Entry(question, index),
    ];
    _originalCount = _queue.length;
    _phase = _plan.newItems.isEmpty ? _Phase.question : _Phase.intro;
    ref.read(lessonSoundServiceProvider).preload();
    WidgetsBinding.instance.addPostFrameCallback((_) => _onStepShown());
  }

  @override
  void dispose() {
    _cancelTimers();
    _typedController.dispose();
    super.dispose();
  }

  void _cancelTimers() {
    for (final timer in _timers) {
      timer.cancel();
    }
    _timers.clear();
  }

  void _after(Duration delay, VoidCallback action) {
    _timers.add(
      Timer(delay, () {
        if (mounted) action();
      }),
    );
  }

  void _sound(LessonSound sound) =>
      unawaited(ref.read(lessonSoundServiceProvider).play(sound));

  Future<void> _speak(String text) {
    final speech = ref
        .read(deviceTtsServiceProvider)
        .speak(
          language: LanguageTag.english,
          text: text,
          rate: _kid ? 0.38 : 0.45,
        )
        .then<void>((_) {}, onError: (Object _) {});
    _currentSpeech = speech;
    return speech;
  }

  void _onStepShown() {
    if (!mounted || _plan.isEmpty) return;
    if (_phase == _Phase.intro) {
      unawaited(_speak(_plan.newItems[_introIndex].text));
    } else if (_phase == _Phase.question) {
      _questionShownAt = DateTime.now();
      if (_question.type.autoPlaysAudio ||
          _question.type == LessonQuestionType.wordToPicture) {
        unawaited(_speak(_question.target.text));
      }
    }
  }

  void _tapIntroPicture(LearningItem item) {
    _sound(LessonSound.tap);
    unawaited(_speak(item.text));
    setState(() => _introTaps++);
  }

  void _nextIntro() {
    setState(() {
      if (_introIndex + 1 < _plan.newItems.length) {
        _introIndex++;
        _introTaps = 0;
      } else {
        _phase = _Phase.question;
      }
    });
    _onStepShown();
  }

  void _answer(LearningItem choice) {
    if (_correct != null) return;
    _grade(correct: _question.isCorrect(choice), chosen: choice);
  }

  void _submitTyped() {
    if (_correct != null) return;
    final typed = _typedController.text;
    if (typed.trim().isEmpty) return;
    _grade(correct: typedAnswerMatches(typed, _question.target));
  }

  void _grade({required bool correct, LearningItem? chosen}) {
    final entry = _queue[_position];
    final question = entry.question;
    final item = question.target;
    final combo = correct ? _combo + 1 : 0;
    _sound(correct ? correctSoundForCombo(combo) : LessonSound.wrong);
    if (!_recorded.contains(item.id)) {
      _recorded.add(item.id);
      final responseTime = DateTime.now().difference(_questionShownAt);
      var rating = ratingFromAnswer(
        correct: correct,
        responseTime: responseTime,
        // With only two pictures a quick tap can be a lucky guess.
        usedHint: question.options.length == 2 && responseTime.inSeconds < 1,
      );
      if (_plan.newItems.contains(item) && rating == ReviewRating.easy) {
        rating = ReviewRating.good;
      }
      ref
          .read(appControllerProvider.notifier)
          .recordAnswer(
            item: item,
            correct: correct,
            studiedAt: DateTime.now(),
            exerciseType: 'family-${question.type.name}',
            rating: rating,
          );
      ref
          .read(familyControllerProvider.notifier)
          .recordAnswerSkill(correct: correct);
      if (correct) _firstTryCorrect.add(item.id);
    }
    if (correct) {
      _resolvedSlots.add(entry.slot);
      if (question.type == LessonQuestionType.pictureToWord ||
          question.type == LessonQuestionType.meaningToWord ||
          question.type == LessonQuestionType.typeWord) {
        unawaited(_speak(item.text));
      }
    } else {
      _wrongItemIds.add(item.id);
      final retries = _retries[entry.slot] ?? 0;
      if (retries < _maxRetriesPerSlot) {
        // Missed words come back with freshly shuffled choices.
        _retries[entry.slot] = retries + 1;
        _queue.add(
          _Entry(
            LessonQuestion(
              type: question.type,
              target: item,
              options: [...question.options]..shuffle(_random),
            ),
            entry.slot,
          ),
        );
      } else {
        _resolvedSlots.add(entry.slot);
      }
      if (!question.type.autoPlaysAudio) unawaited(_speak(item.text));
    }
    setState(() {
      _chosen = chosen;
      _correct = correct;
      _answeredCount++;
      _combo = combo;
      _bestCombo = max(_bestCombo, combo);
      if (correct && combo == 5) _miniConfetti++;
    });
    if (correct) _scheduleAutoAdvance();
  }

  /// Moves on after a right answer once the word has been heard: at least
  /// 0.9 s, at most 2.5 s, never cutting the voice off.
  void _scheduleAutoAdvance() {
    final generation = ++_advanceGeneration;
    var spoken = false;
    var minimumElapsed = false;
    void go() {
      if (generation == _advanceGeneration && _correct == true) _continue();
    }

    void maybeGo() {
      if (spoken && minimumElapsed) go();
    }

    unawaited(
      _currentSpeech.then((_) {
        spoken = true;
        if (mounted) maybeGo();
      }),
    );
    _after(const Duration(milliseconds: 900), () {
      minimumElapsed = true;
      maybeGo();
    });
    _after(const Duration(milliseconds: 2500), go);
  }

  void _continue() {
    _advanceGeneration++;
    _cancelTimers();
    if (!mounted || _correct == null) return;
    if (_position + 1 >= _queue.length) {
      _finish();
      return;
    }
    setState(() {
      _position++;
      _chosen = null;
      _correct = null;
      _typedController.clear();
    });
    _onStepShown();
  }

  void _finish() {
    final now = DateTime.now();
    final distinct = _queue.map((entry) => entry.question.target.id).toSet();
    final perfect = _wrongItemIds.isEmpty;
    final reward = ref
        .read(familyControllerProvider.notifier)
        .finishLesson(perfect: perfect, now: now);
    final xp = ref.read(appControllerProvider).totalXp - _startXp;
    unawaited(
      ref
          .read(appControllerProvider.notifier)
          .finishSession(
            StudySessionSummary(
              sessionId: 'family-${now.microsecondsSinceEpoch}',
              courseId: ref.read(appControllerProvider).activeCourseId,
              startedAt: _startedAt,
              endedAt: now,
              correctCount: _firstTryCorrect.length,
              wrongCount: _wrongItemIds.length,
              earnedXp: max(0, xp),
              itemIds: distinct.toList(growable: false),
              wrongItemIds: _wrongItemIds,
              finalCorrectItemIds: distinct,
            ),
          )
          .catchError((Object _) {}),
    );
    _sound(LessonSound.complete);
    final motion = motionAllowed(context);
    setState(() {
      _phase = _Phase.finished;
      _reward = reward;
      _boxOpened = reward.stickers.isEmpty || !motion;
      _showStreakBanner = reward.firstLessonToday;
    });
    if (reward.stickers.isNotEmpty && !motion) {
      _after(const Duration(milliseconds: 900), () {
        _sound(LessonSound.sticker);
      });
    } else if (reward.stickers.isNotEmpty) {
      // Open the present by itself if nobody taps it.
      _after(const Duration(seconds: 4), _openBox);
    }
    if (reward.firstLessonToday) {
      _after(const Duration(milliseconds: 1500), () {
        setState(() => _showStreakBanner = false);
      });
    }
  }

  void _openBox() {
    if (_boxOpened || !mounted) return;
    _sound(LessonSound.pop);
    setState(() => _boxOpened = true);
    _after(const Duration(milliseconds: 350), () {
      _sound(LessonSound.sticker);
    });
  }

  Future<void> _confirmClose() async {
    if (_phase == _Phase.finished || _answeredCount == 0) {
      _close();
      return;
    }
    final leave = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(_kid ? '그만할까요?' : '레슨을 그만둘까요?'),
        content: Text(_kid ? '지금까지 푼 문제는 저장돼요.' : '지금까지 답한 단어는 복습 기록에 저장됩니다.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('그만하기'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('계속하기'),
          ),
        ],
      ),
    );
    if (leave == true) _close();
  }

  void _close() {
    _cancelTimers();
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/home');
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = FamilyPalette.of(context);
    return PopScope(
      canPop: _phase == _Phase.finished || _answeredCount == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) unawaited(_confirmClose());
      },
      child: Scaffold(
        backgroundColor: palette.background,
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: switch (_phase) {
                _ when _plan.isEmpty => _EmptyLesson(
                  kid: _kid,
                  onClose: _close,
                ),
                _Phase.intro => _buildIntro(context, palette),
                _Phase.question => _buildQuestion(context, palette),
                _Phase.finished => _buildFinished(context, palette),
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _topBar(FamilyPalette palette) {
    final milestone = _comboMilestones.contains(_combo);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 8, 16, 4),
      child: Row(
        children: [
          IconButton(
            tooltip: '닫기',
            icon: const Icon(Icons.close_rounded, size: 30),
            onPressed: () => unawaited(_confirmClose()),
          ),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: TweenAnimationBuilder<double>(
                tween: Tween(end: _progress.clamp(0, 1)),
                duration: const Duration(milliseconds: 350),
                builder: (context, value, _) => LinearProgressIndicator(
                  key: const Key('lesson-progress'),
                  value: value,
                  minHeight: 16,
                  color: palette.success,
                  backgroundColor: palette.track,
                ),
              ),
            ),
          ),
          if (_combo >= 2) ...[
            const SizedBox(width: 10),
            AnswerReaction(
              key: ValueKey('combo-$_combo'),
              feedback: milestone ? AnswerFeedback.bounce : AnswerFeedback.none,
              child: Transform.scale(
                scale: milestone && motionAllowed(context) ? 1.15 : 1,
                child: Semantics(
                  label: '연속 정답 $_combo개',
                  child: Text(
                    '🔥$_combo',
                    key: const Key('combo-chip'),
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: palette.streak,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildIntro(BuildContext context, FamilyPalette palette) {
    final item = _plan.newItems[_introIndex];
    final theme = Theme.of(context);
    return Column(
      children: [
        _topBar(palette),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                _Pill(text: _kid ? '새 단어를 만나요!' : '새 단어', palette: palette),
                const SizedBox(height: 24),
                if (item.picture != null)
                  Semantics(
                    button: true,
                    label: '그림을 눌러 다시 듣기',
                    child: GestureDetector(
                      onTap: () => _tapIntroPicture(item),
                      child: PopIn(
                        key: ValueKey('intro-${item.id}'),
                        child: AnswerReaction(
                          key: ValueKey('intro-tap-$_introTaps'),
                          feedback: _introTaps == 0
                              ? AnswerFeedback.none
                              : AnswerFeedback.bounce,
                          child: Text(
                            item.picture!,
                            style: const TextStyle(fontSize: 120),
                          ),
                        ),
                      ),
                    ),
                  ),
                const SizedBox(height: 12),
                Text(
                  item.text,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.displaySmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  item.primaryTranslation,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleLarge?.copyWith(
                    color: palette.muted,
                  ),
                ),
                const SizedBox(height: 20),
                _SpeakerButton(
                  size: 72,
                  palette: palette,
                  onPressed: () => unawaited(_speak(item.text)),
                ),
              ],
            ),
          ),
        ),
        _BottomAction(
          label: _introIndex + 1 < _plan.newItems.length
              ? (_kid ? '알았어요! 다음' : '다음')
              : (_kid ? '문제 풀러 가기!' : '문제 시작'),
          color: palette.primary,
          onPressed: _nextIntro,
        ),
      ],
    );
  }

  AnswerFeedback _feedbackFor(LearningItem option) {
    if (_correct == null) return AnswerFeedback.none;
    final isTarget = option.id == _question.target.id;
    if (isTarget) {
      return _correct! ? AnswerFeedback.bounce : AnswerFeedback.pulse;
    }
    return option.id == _chosen?.id
        ? AnswerFeedback.shake
        : AnswerFeedback.none;
  }

  Widget _buildQuestion(BuildContext context, FamilyPalette palette) {
    final question = _question;
    final theme = Theme.of(context);
    final buddy = _kid
        ? ref.watch(
            familyControllerProvider.select((state) => state.settings.buddy),
          )
        : null;
    return Stack(
      children: [
        Column(
          children: [
            _topBar(palette),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      question.type.prompt,
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 20),
                    _Stimulus(
                      question: question,
                      palette: palette,
                      onSpeak: () => unawaited(_speak(question.target.text)),
                    ),
                    const SizedBox(height: 24),
                    if (question.type == LessonQuestionType.typeWord)
                      _TypedAnswer(
                        controller: _typedController,
                        enabled: _correct == null,
                        onSubmit: _submitTyped,
                        palette: palette,
                      )
                    else if (question.type.usesPictures)
                      _PictureOptions(
                        question: question,
                        revealed: _correct != null,
                        chosen: _chosen,
                        feedbackFor: _feedbackFor,
                        palette: palette,
                        onTap: _answer,
                      )
                    else
                      _TextOptions(
                        question: question,
                        revealed: _correct != null,
                        chosen: _chosen,
                        feedbackFor: _feedbackFor,
                        palette: palette,
                        onTap: _answer,
                      ),
                  ],
                ),
              ),
            ),
            _Feedback(
              correct: _correct,
              kid: _kid,
              buddy: buddy,
              combo: _combo,
              target: question.target,
              palette: palette,
              onContinue: _continue,
            ),
          ],
        ),
        if (_miniConfetti > 0)
          Positioned.fill(
            child: ConfettiBurst(
              key: ValueKey('mini-confetti-$_miniConfetti'),
              pieces: 20,
              duration: const Duration(milliseconds: 800),
            ),
          ),
      ],
    );
  }

  Widget _buildFinished(BuildContext context, FamilyPalette palette) {
    final theme = Theme.of(context);
    final reward = _reward!;
    final distinct = _queue.map((entry) => entry.question.target.id).toSet();
    final perfect = _wrongItemIds.isEmpty;
    final accuracy = distinct.isEmpty
        ? 0
        : (_firstTryCorrect.length * 100 / distinct.length).round();
    final xp = max(
      0,
      ref.watch(appControllerProvider.select((s) => s.totalXp)) - _startXp,
    );
    final streak = ref.watch(appControllerProvider.select((s) => s.streakDays));
    return Stack(
      children: [
        Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    const SizedBox(height: 16),
                    PopIn(
                      child: Text(
                        perfect ? '🏆' : '🎉',
                        style: const TextStyle(fontSize: 96),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _kid ? (perfect ? '완벽해요!' : '레슨 완료! 잘했어요!') : '레슨 완료',
                      style: theme.textTheme.headlineMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    AnimatedOpacity(
                      opacity: _showStreakBanner ? 1 : 0,
                      duration: const Duration(milliseconds: 400),
                      child: Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: PopIn(
                          delay: const Duration(milliseconds: 300),
                          child: Container(
                            key: const Key('streak-banner'),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: palette.streak.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(99),
                            ),
                            child: Text(
                              '🔥 $streak일 연속!',
                              style: TextStyle(
                                color: palette.streak,
                                fontSize: 20,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Row(
                      children: [
                        Expanded(
                          child: _StatTile(
                            label: '정답률',
                            value: '$accuracy%',
                            color: palette.success,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _StatTile(
                            label: '경험치',
                            value: '+$xp',
                            color: palette.xp,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _StatTile(
                            label: '최고 연속',
                            value: '$_bestCombo',
                            color: palette.streak,
                          ),
                        ),
                      ],
                    ),
                    if (reward.stickers.isNotEmpty) ...[
                      const SizedBox(height: 28),
                      if (!_boxOpened)
                        _GiftBox(onOpen: _openBox, palette: palette)
                      else
                        _StickerReveal(reward: reward, palette: palette),
                    ],
                    if (!_kid && _wrongItemIds.isNotEmpty) ...[
                      const SizedBox(height: 24),
                      Text(
                        '헷갈린 단어는 곧 다시 나와요',
                        style: theme.textTheme.bodyLarge?.copyWith(
                          color: palette.muted,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            _BottomAction(
              label: '계속하기',
              color: palette.success,
              onPressed: _close,
            ),
          ],
        ),
        const Positioned.fill(child: ConfettiBurst()),
      ],
    );
  }
}

class _GiftBox extends StatelessWidget {
  const _GiftBox({required this.onOpen, required this.palette});

  final VoidCallback onOpen;
  final FamilyPalette palette;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '선물 상자 열기',
      child: GestureDetector(
        key: const Key('gift-box'),
        onTap: onOpen,
        child: Column(
          children: [
            const Wiggle(child: Text('🎁', style: TextStyle(fontSize: 88))),
            const SizedBox(height: 6),
            Text(
              '눌러서 열어 봐!',
              style: TextStyle(
                color: palette.primary,
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StickerReveal extends StatelessWidget {
  const _StickerReveal({required this.reward, required this.palette});

  final LessonReward reward;
  final FamilyPalette palette;

  @override
  Widget build(BuildContext context) {
    final count = reward.stickers.length;
    return Column(
      children: [
        Text(
          count > 1 ? '스티커 $count개를 받았어요!' : '스티커를 받았어요!',
          style: Theme.of(
            context,
          ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 20,
          alignment: WrapAlignment.center,
          children: [
            for (final (index, sticker) in reward.stickers.indexed)
              PopIn(
                delay: Duration(milliseconds: 150 + index * 250),
                child: Column(
                  key: Key('reward-sticker-$index'),
                  children: [
                    Text(sticker, style: const TextStyle(fontSize: 72)),
                    if (reward.newStickers.contains(sticker))
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: palette.xp,
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: const Text(
                          '새 스티커!',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _EmptyLesson extends StatelessWidget {
  const _EmptyLesson({required this.kid, required this.onClose});

  final bool kid;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Text('📦', style: TextStyle(fontSize: 72)),
          const SizedBox(height: 16),
          Text(
            kid ? '단어를 준비하고 있어요' : '학습할 단어가 없습니다',
            style: Theme.of(context).textTheme.titleLarge,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          const Text('잠시 후 다시 시도해 주세요.', textAlign: TextAlign.center),
          const SizedBox(height: 24),
          FilledButton(onPressed: onClose, child: const Text('돌아가기')),
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.text, required this.palette});

  final String text;
  final FamilyPalette palette;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: palette.primary.withValues(alpha: 0.14),
      borderRadius: BorderRadius.circular(99),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Text(
        text,
        style: TextStyle(
          color: palette.primary,
          fontWeight: FontWeight.w800,
          fontSize: 16,
        ),
      ),
    ),
  );
}

class _SpeakerButton extends StatelessWidget {
  const _SpeakerButton({
    required this.palette,
    required this.onPressed,
    this.size = 56,
  });

  final FamilyPalette palette;
  final VoidCallback onPressed;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: size,
    height: size + 4,
    child: PressableSurface(
      semanticsLabel: '다시 듣기',
      color: palette.primary,
      shadowColor: _shade(palette.primary),
      radius: size / 2,
      onTap: onPressed,
      child: SizedBox(
        width: size,
        height: size,
        child: Icon(
          Icons.volume_up_rounded,
          color: Colors.white,
          size: size * 0.5,
        ),
      ),
    ),
  );
}

Color _shade(Color color) => Color.lerp(color, Colors.black, 0.28)!;

class _Stimulus extends StatelessWidget {
  const _Stimulus({
    required this.question,
    required this.palette,
    required this.onSpeak,
  });

  final LessonQuestion question;
  final FamilyPalette palette;
  final VoidCallback onSpeak;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final target = question.target;
    final word = Text(
      target.text,
      textAlign: TextAlign.center,
      style: theme.textTheme.displaySmall?.copyWith(
        fontWeight: FontWeight.w800,
      ),
    );
    final meaning = Text(
      target.primaryTranslation,
      textAlign: TextAlign.center,
      style: theme.textTheme.headlineSmall?.copyWith(
        fontWeight: FontWeight.w700,
      ),
    );
    final child = switch (question.type) {
      LessonQuestionType.listenPickPicture ||
      LessonQuestionType.listenToMeaning => _SpeakerButton(
        size: 112,
        palette: palette,
        onPressed: onSpeak,
      ),
      LessonQuestionType.pictureToWord => Text(
        target.picture ?? '❓',
        style: const TextStyle(fontSize: 110),
      ),
      LessonQuestionType.wordToPicture ||
      LessonQuestionType.wordToMeaning => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(child: word),
          const SizedBox(width: 12),
          _SpeakerButton(palette: palette, onPressed: onSpeak, size: 44),
        ],
      ),
      LessonQuestionType.meaningToWord ||
      LessonQuestionType.typeWord => meaning,
    };
    return Center(child: child);
  }
}

Color _optionBorder({
  required FamilyPalette palette,
  required bool revealed,
  required bool isTarget,
  required bool isChosen,
}) {
  if (!revealed) return palette.track;
  if (isTarget) return palette.success;
  if (isChosen) return palette.error;
  return palette.track;
}

class _PictureOptions extends StatelessWidget {
  const _PictureOptions({
    required this.question,
    required this.revealed,
    required this.chosen,
    required this.feedbackFor,
    required this.palette,
    required this.onTap,
  });

  final LessonQuestion question;
  final bool revealed;
  final LearningItem? chosen;
  final AnswerFeedback Function(LearningItem) feedbackFor;
  final FamilyPalette palette;
  final ValueChanged<LearningItem> onTap;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        const spacing = 14.0;
        final tileSize = (constraints.maxWidth - spacing) / 2;
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          alignment: WrapAlignment.center,
          children: [
            for (final option in question.options)
              SizedBox(
                width: tileSize,
                height: min(tileSize, 170),
                child: _OptionCard(
                  semanticsLabel: '그림 ${option.text}',
                  feedback: feedbackFor(option),
                  borderColor: _optionBorder(
                    palette: palette,
                    revealed: revealed,
                    isTarget: option.id == question.target.id,
                    isChosen: option.id == chosen?.id,
                  ),
                  palette: palette,
                  onTap: revealed ? null : () => onTap(option),
                  child: FittedBox(
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: Text(
                        option.picture ?? '❓',
                        style: const TextStyle(fontSize: 76),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _TextOptions extends StatelessWidget {
  const _TextOptions({
    required this.question,
    required this.revealed,
    required this.chosen,
    required this.feedbackFor,
    required this.palette,
    required this.onTap,
  });

  final LessonQuestion question;
  final bool revealed;
  final LearningItem? chosen;
  final AnswerFeedback Function(LearningItem) feedbackFor;
  final FamilyPalette palette;
  final ValueChanged<LearningItem> onTap;

  @override
  Widget build(BuildContext context) {
    final showMeaning =
        question.type == LessonQuestionType.wordToMeaning ||
        question.type == LessonQuestionType.listenToMeaning;
    return Column(
      children: [
        for (final option in question.options) ...[
          SizedBox(
            width: double.infinity,
            child: _OptionCard(
              semanticsLabel: showMeaning
                  ? option.primaryTranslation
                  : option.text,
              feedback: feedbackFor(option),
              borderColor: _optionBorder(
                palette: palette,
                revealed: revealed,
                isTarget: option.id == question.target.id,
                isChosen: option.id == chosen?.id,
              ),
              palette: palette,
              onTap: revealed ? null : () => onTap(option),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 18,
                ),
                child: Text(
                  showMeaning ? option.primaryTranslation : option.text,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
        ],
      ],
    );
  }
}

class _OptionCard extends StatelessWidget {
  const _OptionCard({
    required this.semanticsLabel,
    required this.feedback,
    required this.borderColor,
    required this.palette,
    required this.onTap,
    required this.child,
  });

  final String semanticsLabel;
  final AnswerFeedback feedback;
  final Color borderColor;
  final FamilyPalette palette;
  final VoidCallback? onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnswerReaction(
      feedback: feedback,
      child: PressableSurface(
        semanticsLabel: semanticsLabel,
        color: palette.surface,
        shadowColor: borderColor,
        borderColor: borderColor,
        borderWidth: 3,
        radius: 20,
        onTap: onTap,
        child: Center(child: child),
      ),
    );
  }
}

class _TypedAnswer extends StatelessWidget {
  const _TypedAnswer({
    required this.controller,
    required this.enabled,
    required this.onSubmit,
    required this.palette,
  });

  final TextEditingController controller;
  final bool enabled;
  final VoidCallback onSubmit;
  final FamilyPalette palette;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: controller,
          enabled: enabled,
          autofocus: true,
          autocorrect: false,
          enableSuggestions: false,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => onSubmit(),
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600),
          decoration: InputDecoration(
            hintText: '영어로 쓰기',
            filled: true,
            fillColor: palette.surface,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
          ),
        ),
        const SizedBox(height: 12),
        _BottomAction(
          label: '확인',
          color: palette.primary,
          onPressed: enabled ? onSubmit : null,
          padding: EdgeInsets.zero,
        ),
      ],
    );
  }
}

class _Feedback extends StatelessWidget {
  const _Feedback({
    required this.correct,
    required this.kid,
    required this.buddy,
    required this.combo,
    required this.target,
    required this.palette,
    required this.onContinue,
  });

  final bool? correct;
  final bool kid;
  final String? buddy;
  final int combo;
  final LearningItem target;
  final FamilyPalette palette;
  final VoidCallback onContinue;

  static const _cheers = ['정답이에요!', '멋져요!', '최고예요!', '훌륭해요!', '대단해요!'];

  @override
  Widget build(BuildContext context) {
    final value = correct;
    if (value == null) return const SizedBox(height: 8);
    final color = value ? palette.success : palette.error;
    final title = value
        ? (kid ? '${_cheers[combo % _cheers.length]} 🎉' : '정답!')
        : (kid ? '괜찮아! 다시 나올 거예요' : '오답');
    final detail = value
        ? null
        : '정답: ${target.text}${target.picture == null ? '' : ' ${target.picture}'} · ${target.primaryTranslation}';
    return Semantics(
      liveRegion: true,
      child: Container(
        width: double.infinity,
        color: color.withValues(alpha: 0.15),
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                if (buddy != null) ...[
                  _BuddyReaction(buddy: buddy!, happy: value),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          color: color,
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      if (detail != null) ...[
                        const SizedBox(height: 6),
                        Text(detail, style: const TextStyle(fontSize: 17)),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            _BottomAction(
              label: '계속',
              color: color,
              onPressed: onContinue,
              padding: EdgeInsets.zero,
            ),
          ],
        ),
      ),
    );
  }
}

/// The child's buddy jumps for joy on a right answer and tilts its head,
/// still smiling, on a miss.
class _BuddyReaction extends StatelessWidget {
  const _BuddyReaction({required this.buddy, required this.happy});

  final String buddy;
  final bool happy;

  @override
  Widget build(BuildContext context) {
    final face = Text(
      buddy,
      key: const Key('lesson-buddy'),
      style: const TextStyle(fontSize: 44),
    );
    if (!motionAllowed(context)) return face;
    return TweenAnimationBuilder<double>(
      key: ValueKey(happy),
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 500),
      builder: (context, t, child) => happy
          ? Transform.translate(
              offset: Offset(0, -14 * sin(pi * t)),
              child: child,
            )
          : Transform.rotate(
              angle: -0.25 * sin(pi * min(1, t * 1.5)) * (t < 0.66 ? 1 : 0.6),
              child: child,
            ),
      child: face,
    );
  }
}

class _BottomAction extends StatelessWidget {
  const _BottomAction({
    required this.label,
    required this.color,
    required this.onPressed,
    this.padding = const EdgeInsets.fromLTRB(20, 8, 20, 20),
  });

  final String label;
  final Color color;
  final VoidCallback? onPressed;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    final fill = enabled ? color : color.withValues(alpha: 0.4);
    return Padding(
      padding: padding,
      child: SizedBox(
        width: double.infinity,
        child: PressableSurface(
          semanticsLabel: label,
          color: fill,
          shadowColor: _shade(fill),
          onTap: onPressed,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 17),
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 19,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(vertical: 14),
    decoration: BoxDecoration(
      border: Border.all(color: color, width: 2),
      borderRadius: BorderRadius.circular(16),
    ),
    child: Column(
      children: [
        Text(
          label,
          style: TextStyle(color: color, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
        ),
      ],
    ),
  );
}
