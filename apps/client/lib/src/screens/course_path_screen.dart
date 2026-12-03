import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../domain/course_path.dart';
import '../domain/progress.dart';
import '../domain/study_subject.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';

class CoursePathScreen extends ConsumerWidget {
  const CoursePathScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(appControllerProvider);
    final controller = ref.read(appControllerProvider.notifier);
    final activeSubject = controller.activeSubject;
    final elementary = activeSubject.id == elementaryEnglishSubjectId;
    if (elementary && controller.selectedItems.isEmpty) {
      return SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '슈라의 초등 영어',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 12),
                  const Text('단어 1,000개를 받으면 그림·듣기·퀴즈를 시작할 수 있어요.'),
                  const SizedBox(height: 20),
                  FilledButton.icon(
                    key: const Key('download-elementary-course'),
                    onPressed: () => context.push('/library/language-packs'),
                    icon: const Icon(Icons.download_rounded),
                    label: const Text('무료 단어 받기'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }
    if (!activeSubject.isLanguage && !elementary) {
      final items = controller.selectedItems;
      final studiedCount = items
          .where((item) => state.progress.containsKey(item.id))
          .length;
      final masteredCount = items
          .where(
            (item) =>
                state.progress[item.id]?.status == LearningStatus.mastered,
          )
          .length;
      return _GeneralSubjectWorkspace(
        subjectName: activeSubject.name,
        symbol: activeSubject.symbol,
        itemCount: items.length,
        studiedCount: studiedCount,
        masteredCount: masteredCount,
      );
    }
    final path = controller.coursePath;
    final recommendedIndex = path.recommendedUnit.index;
    final otherUnits = path.units
        .where((unit) => unit.index != recommendedIndex)
        .toList(growable: false);
    final recommendedCheckpoint = path.recommendedUnit.masteryCheckpoint;

    return SafeArea(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 720;
          final padding = compact ? 18.0 : 28.0;
          return CustomScrollView(
            key: const Key('course-path-scroll'),
            slivers: [
              SliverPadding(
                padding: EdgeInsets.fromLTRB(padding, 22, padding, 12),
                sliver: SliverToBoxAdapter(
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 820),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          LayoutBuilder(
                            builder: (context, headerConstraints) {
                              final heading = Text(
                                elementary
                                    ? '슈라의 초등 기초 영어'
                                    : '${state.selectedLanguage.koreanName} 코스 여정',
                                style: Theme.of(
                                  context,
                                ).textTheme.headlineSmall,
                              );
                              final description = Text(
                                elementary
                                    ? '생활 주제 12개부터 배우고 기초 어휘로 넓혀 가요.'
                                    : '단원마다 보고 익힌 뒤, 쓰고 듣고 말하며 연습해요.',
                                style: Theme.of(context).textTheme.bodyMedium,
                              );
                              if (headerConstraints.maxWidth < 480) {
                                return Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    heading,
                                    const SizedBox(height: 6),
                                    description,
                                    const SizedBox(height: 8),
                                    Align(
                                      alignment: Alignment.centerRight,
                                      child: _PathProgressBadge(
                                        percent: path.progressPercent,
                                      ),
                                    ),
                                  ],
                                );
                              }
                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(child: heading),
                                      const SizedBox(width: 12),
                                      _PathProgressBadge(
                                        percent: path.progressPercent,
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  description,
                                ],
                              );
                            },
                          ),
                          const SizedBox(height: 18),
                          _PathOverview(
                            unit: path.recommendedUnit,
                            totalProgress: path.progress,
                            onGuide: () => context.push(
                              '/unit/${path.recommendedUnit.index}',
                            ),
                            onContinue: () => context.push(
                              recommendedCheckpoint.available
                                  ? unitMasteryCheckpointRoute(
                                      path.recommendedUnit,
                                    )
                                  : courseLessonRoute(
                                      path.recommendedUnit.nextLesson,
                                      path.recommendedUnit.index,
                                    ),
                            ),
                          ),
                          if (elementary) ...[
                            const SizedBox(height: 10),
                            OutlinedButton.icon(
                              key: const Key('elementary-match-sprint'),
                              onPressed: () => context.push(
                                '/study?mode=mixed&match=true&limit=10',
                              ),
                              icon: const Icon(Icons.extension_rounded),
                              label: const Text('단어 짝맞추기 · 10쌍'),
                            ),
                          ],
                          const SizedBox(height: 24),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                elementary
                                    ? '초등 기초 · ${path.units.length}개 단원'
                                    : '입문 코스 · 6개 단원',
                                style: Theme.of(context).textTheme.titleLarge,
                              ),
                              const SizedBox(height: 3),
                              Text(
                                '추천 단원부터 이어가거나, 원하는 단원을 골라 시작하세요.',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              SliverPadding(
                padding: EdgeInsets.fromLTRB(padding, 0, padding, 36),
                sliver: SliverList.builder(
                  itemCount: otherUnits.length,
                  itemBuilder: (context, index) {
                    final unit = otherUnits[index];
                    return Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 820),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _CourseUnitCard(
                              unit: unit,
                              onGuide: () =>
                                  context.push('/unit/${unit.index}'),
                              onStart: () => context.push(
                                unit.masteryCheckpoint.available
                                    ? unitMasteryCheckpointRoute(unit)
                                    : courseLessonRoute(
                                        unit.nextLesson,
                                        unit.index,
                                      ),
                              ),
                            ),
                            if (index < otherUnits.length - 1)
                              _PathConnector(completed: unit.completed),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _GeneralSubjectWorkspace extends StatelessWidget {
  const _GeneralSubjectWorkspace({
    required this.subjectName,
    required this.symbol,
    required this.itemCount,
    required this.studiedCount,
    required this.masteredCount,
  });

  final String subjectName;
  final String symbol;
  final int itemCount;
  final int studiedCount;
  final int masteredCount;

  @override
  Widget build(BuildContext context) {
    final progress = itemCount == 0 ? 0.0 : studiedCount / itemCount;
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 36),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 900),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    '$symbol $subjectName 학습',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '자료를 모아 카드와 퀴즈로 익히고, 원하는 때 복습하세요.',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 18),
                  Card(
                    color: Theme.of(context).colorScheme.primaryContainer,
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  itemCount == 0
                                      ? '첫 자료를 추가하세요'
                                      : '학습 $studiedCount / $itemCount · 완전 암기 $masteredCount',
                                  style: Theme.of(context).textTheme.titleLarge,
                                ),
                              ),
                              Text(
                                '${(progress * 100).round()}%',
                                style: Theme.of(context).textTheme.titleMedium
                                    ?.copyWith(fontWeight: FontWeight.w900),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Semantics(
                            label: '$subjectName 학습 진행률',
                            value:
                                '$studiedCount / $itemCount, ${(progress * 100).round()}퍼센트',
                            child: ExcludeSemantics(
                              child: LinearProgressIndicator(
                                value: progress,
                                minHeight: 9,
                                borderRadius: BorderRadius.circular(9),
                              ),
                            ),
                          ),
                          const SizedBox(height: 18),
                          Wrap(
                            spacing: 10,
                            runSpacing: 10,
                            children: [
                              FilledButton.icon(
                                onPressed: () => context.go('/library/new'),
                                icon: const Icon(Icons.add_rounded),
                                label: const Text('직접 추가'),
                              ),
                              OutlinedButton.icon(
                                onPressed: () => context.go('/import'),
                                icon: const Icon(Icons.upload_file_rounded),
                                label: const Text('파일 가져오기'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final width = constraints.maxWidth < 620
                          ? constraints.maxWidth
                          : (constraints.maxWidth - 12) / 2;
                      final actions = [
                        (
                          Icons.style_rounded,
                          '암기 카드',
                          '개념과 설명을 익히고 기억한 정도를 표시해요.',
                          '/cards?kind=mixed',
                        ),
                        (
                          Icons.quiz_rounded,
                          '혼합 퀴즈',
                          '뜻 고르기와 직접 쓰기로 기억을 확인해요.',
                          '/study?mode=mixed',
                        ),
                        (
                          Icons.event_note_rounded,
                          '학습 일정 만들기',
                          '원하는 자료를 골라 분량과 시간을 정해요.',
                          '/session-builder',
                        ),
                        (
                          Icons.folder_copy_rounded,
                          '자료·그룹 관리',
                          '태그와 그룹으로 정리하고 다른 묶음으로 옮겨요.',
                          '/library',
                        ),
                      ];
                      return Wrap(
                        spacing: 12,
                        runSpacing: 12,
                        children: [
                          for (final action in actions)
                            SizedBox(
                              width: width,
                              child: Card(
                                margin: EdgeInsets.zero,
                                child: InkWell(
                                  onTap: () => context.go(action.$4),
                                  borderRadius: BorderRadius.circular(16),
                                  child: Padding(
                                    padding: const EdgeInsets.all(18),
                                    child: Row(
                                      children: [
                                        Icon(action.$1, size: 30),
                                        const SizedBox(width: 14),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                action.$2,
                                                style: Theme.of(
                                                  context,
                                                ).textTheme.titleMedium,
                                              ),
                                              const SizedBox(height: 4),
                                              Text(
                                                action.$3,
                                                style: Theme.of(
                                                  context,
                                                ).textTheme.bodySmall,
                                              ),
                                            ],
                                          ),
                                        ),
                                        const Icon(Icons.chevron_right_rounded),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PathOverview extends StatelessWidget {
  const _PathOverview({
    required this.unit,
    required this.totalProgress,
    required this.onGuide,
    required this.onContinue,
  });

  final CourseUnitSnapshot unit;
  final double totalProgress;
  final VoidCallback onGuide;
  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final checkpoint = unit.masteryCheckpoint;
    final checkpointAction = checkpoint.available;
    final eyebrow = checkpoint.achieved
        ? '숙련도 다시 확인'
        : checkpointAction
        ? '단원 마무리'
        : '다음 학습';
    final description = checkpointAction
        ? checkpoint.achieved
              ? '혼합 문제로 이 단원을 얼마나 기억하는지 확인하세요.'
              : '표현을 충분히 익혔어요. ${checkpoint.questionCount}문제로 마무리해 보세요.'
        : unit.nextLesson.description;
    final actionLabel = checkpointAction
        ? checkpoint.achieved
              ? '숙련도 다시 확인'
              : '숙련도 확인'
        : unit.nextLesson.label;
    return Card(
      color: colors.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final compact = constraints.maxWidth < 580;
            final copy = Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  eyebrow,
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: colors.onPrimaryContainer,
                  ),
                ),
                const SizedBox(height: 5),
                Semantics(
                  label: 'Unit ${unit.index + 1} ${unit.title} 학습 진행률',
                  value:
                      '${unit.studiedCount} / ${unit.items.length}, '
                      '${unit.items.isEmpty ? 0 : (unit.studiedCount / unit.items.length * 100).round()}퍼센트',
                  child: ExcludeSemantics(
                    child: Text(
                      'Unit ${unit.index + 1} · ${unit.title}',
                      style: Theme.of(context).textTheme.headlineSmall
                          ?.copyWith(color: colors.onPrimaryContainer),
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  description,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: colors.onPrimaryContainer.withValues(alpha: 0.8),
                  ),
                ),
                const SizedBox(height: 14),
                Semantics(
                  label: '${unit.title}까지의 코스 전체 진행률',
                  value: '${(totalProgress * 100).round()}퍼센트',
                  child: ExcludeSemantics(
                    child: LinearProgressIndicator(
                      value: totalProgress,
                      minHeight: 8,
                      borderRadius: BorderRadius.circular(8),
                      color: colors.onPrimaryContainer,
                      backgroundColor: colors.onPrimaryContainer.withValues(
                        alpha: 0.15,
                      ),
                    ),
                  ),
                ),
              ],
            );
            final actions = Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FilledButton.icon(
                  key: const Key('continue-course-lesson'),
                  onPressed: onContinue,
                  style: FilledButton.styleFrom(
                    backgroundColor: colors.onPrimaryContainer,
                    foregroundColor: colors.primaryContainer,
                    minimumSize: const Size(170, 48),
                  ),
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: Text(actionLabel),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  key: const Key('recommended-unit-guide'),
                  onPressed: onGuide,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: colors.onPrimaryContainer,
                    side: BorderSide(
                      color: colors.onPrimaryContainer.withValues(alpha: 0.5),
                    ),
                    minimumSize: const Size(170, 44),
                  ),
                  icon: const Icon(Icons.menu_book_outlined),
                  label: const Text('단원 가이드'),
                ),
              ],
            );
            if (compact) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [copy, const SizedBox(height: 18), actions],
              );
            }
            return Row(
              children: [
                Expanded(child: copy),
                const SizedBox(width: 24),
                SizedBox(width: 190, child: actions),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _CourseUnitCard extends StatelessWidget {
  const _CourseUnitCard({
    required this.unit,
    required this.onGuide,
    required this.onStart,
  });

  final CourseUnitSnapshot unit;
  final VoidCallback onGuide;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final accent = unit.completed ? AppTheme.success : colors.outline;
    final checkpoint = unit.masteryCheckpoint;
    return Card(
      key: Key('course-unit-${unit.index}'),
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: unit.completed ? accent : colors.outlineVariant,
          width: unit.completed ? 1.5 : 1,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 48,
                  height: 48,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.11),
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: unit.completed
                      ? Icon(Icons.check_rounded, color: accent)
                      : Text(
                          '${unit.index + 1}',
                          style: TextStyle(
                            color: accent,
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                ),
                const SizedBox(width: 13),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              unit.title,
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                          ),
                          if (unit.completed)
                            _StatusPill(label: '완료', color: accent),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        unit.goal,
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: Semantics(
                    label: 'Unit ${unit.index + 1} ${unit.title} 학습 진행률',
                    value:
                        '${unit.studiedCount} / ${unit.items.length}, ${unit.progressPercent}퍼센트',
                    child: ExcludeSemantics(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: LinearProgressIndicator(
                          value: unit.progress,
                          minHeight: 8,
                          color: accent,
                          backgroundColor: accent.withValues(alpha: 0.12),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  '${unit.progressPercent}%',
                  style: const TextStyle(fontWeight: FontWeight.w900),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              '표현 ${unit.items.length}개 · 학습 ${unit.studiedCount}개 · 다음: ${unit.nextLesson.label}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 4),
            Text(
              checkpoint.statusLabel(studiedCount: unit.studiedCount),
              key: Key('unit-mastery-status-${unit.index}'),
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: checkpoint.available ? colors.primary : null,
                fontWeight: checkpoint.available ? FontWeight.w700 : null,
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: onGuide,
                    icon: const Icon(Icons.menu_book_outlined),
                    label: const Text('단원 가이드'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: onStart,
                    icon: Icon(
                      checkpoint.available
                          ? Icons.verified_outlined
                          : Icons.play_arrow_rounded,
                    ),
                    label: Text(
                      checkpoint.achieved
                          ? '숙련도 다시 확인'
                          : checkpoint.available
                          ? '숙련도 확인'
                          : '학습 시작',
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _PathConnector extends StatelessWidget {
  const _PathConnector({required this.completed});

  final bool completed;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        width: 3,
        height: 18,
        margin: const EdgeInsets.only(left: 41),
        color: completed
            ? AppTheme.success.withValues(alpha: 0.5)
            : Theme.of(context).colorScheme.outlineVariant,
      ),
    );
  }
}

class _PathProgressBadge extends StatelessWidget {
  const _PathProgressBadge({required this.percent});

  final int percent;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minWidth: 58, minHeight: 44),
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 11),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
      ),
      child: Text(
        '$percent%',
        style: Theme.of(
          context,
        ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w900),
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }
}
