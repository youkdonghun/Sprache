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
import 'family_theme.dart';

/// A short Duolingo-style lesson: meet a few new words, then answer one tap
/// questions. Wrong answers come back at the end of the lesson, and every
/// first answer is graded automatically into an FSRS review.
class LessonScreen extends ConsumerStatefulWidget {
  const LessonScreen({super.key, this.random});

  final Random? random;

  @override
  ConsumerState<LessonScreen> createState() => _LessonScreenState();
}

enum _Phase { intro, question, finished }

class _LessonScreenState extends ConsumerState<LessonScreen> {
  late final Random _random = widget.random ?? Random();
  late final LearnerMode _mode;
  late final DateTime _startedAt;
  late final int _startXp;
  late final LessonPlan _plan;
  late final List<LessonQuestion> _queue;

  _Phase _phase = _Phase.intro;
  int _introIndex = 0;
  int _position = 0;
  int _answeredCount = 0;
  LearningItem? _chosen;
  bool? _correct;
  int _combo = 0;
  int _bestCombo = 0;
  final _recorded = <String>{};
  final _firstTryCorrect = <String>{};
  final _wrongItemIds = <String>{};
  DateTime _questionShownAt = DateTime.now();
  List<String> _stickers = const [];
  Timer? _advanceTimer;
  final _typedController = TextEditingController();

  bool get _kid => _mode == LearnerMode.kid;
  LessonQuestion get _question => _queue[_position];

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
      pool: lessonPoolFor(_mode, controller.courseItems),
      progress: app.progress,
      now: _startedAt,
      skill: family.skill,
      random: _random,
    );
    _queue = [..._plan.questions];
    _phase = _plan.newItems.isEmpty ? _Phase.question : _Phase.intro;
    WidgetsBinding.instance.addPostFrameCallback((_) => _onStepShown());
  }

  @override
  void dispose() {
    _advanceTimer?.cancel();
    _typedController.dispose();
    super.dispose();
  }

  void _speak(String text) {
    unawaited(
      ref
          .read(deviceTtsServiceProvider)
          .speak(
            language: LanguageTag.english,
            text: text,
            rate: _kid ? 0.38 : 0.45,
          )
          .then<void>((_) {}, onError: (Object _) {}),
    );
  }

  void _onStepShown() {
    if (!mounted || _plan.isEmpty) return;
    if (_phase == _Phase.intro) {
      _speak(_plan.newItems[_introIndex].text);
    } else if (_phase == _Phase.question) {
      _questionShownAt = DateTime.now();
      if (_question.type.autoPlaysAudio ||
          _question.type == LessonQuestionType.wordToPicture) {
        _speak(_question.target.text);
      }
    }
  }

  void _nextIntro() {
    setState(() {
      if (_introIndex + 1 < _plan.newItems.length) {
        _introIndex++;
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
    final question = _question;
    final item = question.target;
    final sounds = ref.read(lessonSoundServiceProvider);
    unawaited(sounds.play(correct ? LessonSound.correct : LessonSound.wrong));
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
    if (!correct) {
      _wrongItemIds.add(item.id);
      // Duolingo-style: missed words come back before the lesson ends.
      _queue.add(question);
      if (!question.type.autoPlaysAudio) _speak(item.text);
    } else if (question.type == LessonQuestionType.pictureToWord ||
        question.type == LessonQuestionType.meaningToWord ||
        question.type == LessonQuestionType.typeWord) {
      _speak(item.text);
    }
    setState(() {
      _chosen = chosen;
      _correct = correct;
      _answeredCount++;
      _combo = correct ? _combo + 1 : 0;
      _bestCombo = max(_bestCombo, _combo);
    });
    if (correct) {
      _advanceTimer = Timer(const Duration(milliseconds: 1100), _continue);
    }
  }

  void _continue() {
    _advanceTimer?.cancel();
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
    final distinct = _queue.map((question) => question.target.id).toSet();
    final perfect = _wrongItemIds.isEmpty;
    final family = ref.read(familyControllerProvider.notifier);
    final earned = family.finishLesson(perfect: perfect, now: now);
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
    final sounds = ref.read(lessonSoundServiceProvider);
    unawaited(sounds.play(LessonSound.complete));
    if (earned.isNotEmpty) {
      Future<void>.delayed(
        const Duration(milliseconds: 900),
        () => sounds.play(LessonSound.sticker),
      );
    }
    setState(() {
      _phase = _Phase.finished;
      _stickers = earned;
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

  Widget _topBar(FamilyPalette palette, double progress) {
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
                tween: Tween(end: progress.clamp(0, 1)),
                duration: const Duration(milliseconds: 350),
                builder: (context, value, _) => LinearProgressIndicator(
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
            Semantics(
              label: '연속 정답 $_combo개',
              child: Text(
                '🔥$_combo',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: palette.streak,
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
        _topBar(palette, 0),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                _Pill(text: _kid ? '새 단어를 만나요!' : '새 단어', palette: palette),
                const SizedBox(height: 24),
                if (item.picture != null)
                  Text(item.picture!, style: const TextStyle(fontSize: 120)),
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
                  onPressed: () => _speak(item.text),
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

  Widget _buildQuestion(BuildContext context, FamilyPalette palette) {
    final question = _question;
    final theme = Theme.of(context);
    final total = _queue.length;
    return Column(
      children: [
        _topBar(palette, (_position + (_correct == null ? 0 : 1)) / total),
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
                  onSpeak: () => _speak(question.target.text),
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
                    chosen: _chosen,
                    revealed: _correct != null,
                    palette: palette,
                    onTap: _answer,
                  )
                else
                  _TextOptions(
                    question: question,
                    chosen: _chosen,
                    revealed: _correct != null,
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
          combo: _combo,
          target: question.target,
          palette: palette,
          onContinue: _continue,
        ),
      ],
    );
  }

  Widget _buildFinished(BuildContext context, FamilyPalette palette) {
    final theme = Theme.of(context);
    final distinct = _queue.map((question) => question.target.id).toSet();
    final accuracy = distinct.isEmpty
        ? 0
        : (_firstTryCorrect.length * 100 / distinct.length).round();
    final xp = max(
      0,
      ref.watch(appControllerProvider.select((s) => s.totalXp)) - _startXp,
    );
    return Stack(
      children: [
        Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    const SizedBox(height: 24),
                    Text(
                      accuracy == 100 ? '🏆' : '🎉',
                      style: const TextStyle(fontSize: 96),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _kid
                          ? (accuracy == 100 ? '완벽해요!' : '레슨 완료! 잘했어요!')
                          : '레슨 완료',
                      style: theme.textTheme.headlineMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 24),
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
                    if (_stickers.isNotEmpty) ...[
                      const SizedBox(height: 28),
                      Text(
                        _stickers.length > 1 ? '스티커 2개를 받았어요!' : '스티커를 받았어요!',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 16,
                        alignment: WrapAlignment.center,
                        children: [
                          for (final (index, sticker) in _stickers.indexed)
                            TweenAnimationBuilder<double>(
                              tween: Tween(begin: 0, end: 1),
                              duration: Duration(
                                milliseconds: 700 + index * 250,
                              ),
                              curve: Curves.elasticOut,
                              builder: (context, value, child) =>
                                  Transform.scale(scale: value, child: child),
                              child: Text(
                                sticker,
                                style: const TextStyle(fontSize: 72),
                              ),
                            ),
                        ],
                      ),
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
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: '다시 듣기',
    child: Material(
      color: palette.primary,
      shape: const CircleBorder(),
      elevation: 2,
      child: InkWell(
        customBorder: const CircleBorder(),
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
    ),
  );
}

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
    required this.chosen,
    required this.revealed,
    required this.palette,
    required this.onTap,
  });

  final LessonQuestion question;
  final LearningItem? chosen;
  final bool revealed;
  final FamilyPalette palette;
  final ValueChanged<LearningItem> onTap;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = question.options.length <= 2 ? 2 : 2;
        final tileSize = (constraints.maxWidth - 14 * (columns - 1)) / columns;
        return Wrap(
          spacing: 14,
          runSpacing: 14,
          alignment: WrapAlignment.center,
          children: [
            for (final option in question.options)
              SizedBox(
                width: tileSize,
                height: min(tileSize, 170),
                child: _OptionCard(
                  semanticsLabel: '그림 ${option.text}',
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
    required this.chosen,
    required this.revealed,
    required this.palette,
    required this.onTap,
  });

  final LessonQuestion question;
  final LearningItem? chosen;
  final bool revealed;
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
    required this.borderColor,
    required this.palette,
    required this.onTap,
    required this.child,
  });

  final String semanticsLabel;
  final Color borderColor;
  final FamilyPalette palette;
  final VoidCallback? onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: semanticsLabel,
      excludeSemantics: true,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: borderColor, width: 3),
          boxShadow: [
            BoxShadow(
              color: borderColor.withValues(alpha: 0.9),
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: onTap,
            child: Center(child: child),
          ),
        ),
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
        FilledButton(
          onPressed: enabled ? onSubmit : null,
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(54),
            backgroundColor: palette.primary,
          ),
          child: const Text('확인', style: TextStyle(fontSize: 18)),
        ),
      ],
    );
  }
}

class _Feedback extends StatelessWidget {
  const _Feedback({
    required this.correct,
    required this.kid,
    required this.combo,
    required this.target,
    required this.palette,
    required this.onContinue,
  });

  final bool? correct;
  final bool kid;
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
        : (kid ? '아쉬워요! 다시 나올 거예요' : '오답');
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
            const SizedBox(height: 14),
            FilledButton(
              onPressed: onContinue,
              style: FilledButton.styleFrom(
                backgroundColor: color,
                minimumSize: const Size.fromHeight(54),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              child: const Text(
                '계속',
                style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BottomAction extends StatelessWidget {
  const _BottomAction({
    required this.label,
    required this.color,
    required this.onPressed,
  });

  final String label;
  final Color color;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
    child: FilledButton(
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: color,
        minimumSize: const Size.fromHeight(58),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
      child: Text(
        label,
        style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
      ),
    ),
  );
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
