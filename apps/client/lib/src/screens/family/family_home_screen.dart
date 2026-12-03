import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../domain/family_mode.dart';
import '../../domain/learning_item.dart';
import '../../domain/picture_word.dart';
import '../../domain/progress.dart';
import '../../state/app_state.dart';
import '../../state/family_state.dart';
import 'family_theme.dart';

/// Shows the compact family home on a child's device, or the full app for
/// classic devices and for a parent who unlocked it.
class FamilyModeGate extends ConsumerWidget {
  const FamilyModeGate({super.key, required this.classic});

  final Widget classic;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final showFamily = ref.watch(
      familyControllerProvider.select((state) => state.showsFamilyHome),
    );
    return showFamily ? const FamilyHomeShell() : classic;
  }
}

class FamilyHomeShell extends ConsumerStatefulWidget {
  const FamilyHomeShell({super.key});

  @override
  ConsumerState<FamilyHomeShell> createState() => _FamilyHomeShellState();
}

class _FamilyHomeShellState extends ConsumerState<FamilyHomeShell> {
  int _tab = 0;
  bool _packChecked = false;

  void _ensurePack() {
    if (_packChecked) return;
    final hydrated = ref.read(appControllerProvider).isHydrated;
    if (!hydrated) return;
    _packChecked = true;
    final mode = ref.read(familyControllerProvider).settings.mode;
    unawaited(
      ref
          .read(familyControllerProvider.notifier)
          .ensurePackInstalled(mode)
          .catchError((Object _) {}),
    );
  }

  Future<void> _openTab(int index, LearnerMode mode) async {
    if (index == 2 && mode == LearnerMode.kid) {
      final allowed = await showParentGate(context);
      if (!allowed || !mounted) return;
    }
    setState(() => _tab = index);
  }

  @override
  Widget build(BuildContext context) {
    final mode = ref.watch(
      familyControllerProvider.select((state) => state.settings.mode),
    );
    final hydrated = ref.watch(
      appControllerProvider.select((state) => state.isHydrated),
    );
    if (hydrated) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _ensurePack());
    }
    final palette = FamilyPalette.of(context);
    final kid = mode == LearnerMode.kid;
    final pages = [
      const _LearnTab(),
      kid ? const _StickerBookTab() : const _RecordTab(),
      const _FamilySettingsTab(),
    ];
    return Scaffold(
      backgroundColor: palette.background,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: IndexedStack(index: _tab, children: pages),
          ),
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (index) => unawaited(_openTab(index, mode)),
        destinations: [
          const NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded),
            label: '학습',
          ),
          NavigationDestination(
            icon: Icon(
              kid ? Icons.collections_outlined : Icons.insights_outlined,
            ),
            selectedIcon: Icon(kid ? Icons.collections : Icons.insights),
            label: kid ? '스티커' : '기록',
          ),
          NavigationDestination(
            icon: Icon(kid ? Icons.lock_outline : Icons.settings_outlined),
            selectedIcon: const Icon(Icons.settings),
            label: kid ? '보호자' : '설정',
          ),
        ],
      ),
    );
  }
}

/// Progress for one group of words on the learning path.
class _PathNode {
  const _PathNode({
    required this.label,
    required this.picture,
    required this.total,
    required this.learned,
  });

  final String label;
  final String picture;
  final int total;
  final int learned;

  double get ratio => total == 0 ? 0 : learned / total;
  bool get done => total > 0 && learned >= total;
}

class _LearnSummary {
  const _LearnSummary({
    required this.poolSize,
    required this.learned,
    required this.mastered,
    required this.due,
    required this.nodes,
  });

  final int poolSize;
  final int learned;
  final int mastered;
  final int due;
  final List<_PathNode> nodes;
}

const _kidGroupOrder = [
  '동물',
  '과일',
  '색깔',
  '숫자',
  '가족',
  '음식',
  '몸',
  '탈것',
  '장난감',
  '자연',
  '옷',
  '학교',
  '집과 물건',
  '기분',
  '동작',
  '사람',
  '방향',
  '모양',
];
const _teenLevels = ['기초', '중급', '심화'];

_LearnSummary _summarize({
  required LearnerMode mode,
  required List<LearningItem> pool,
  required Map<String, ProgressRecord> progress,
  required DateTime now,
}) {
  var learned = 0;
  var mastered = 0;
  var due = 0;
  final groups = mode == LearnerMode.kid ? _kidGroupOrder : _teenLevels;
  final totals = {for (final group in groups) group: 0};
  final learnedByGroup = {for (final group in groups) group: 0};
  final pictures = <String, String>{};
  for (final item in pool) {
    final record = progress[item.id];
    final isLearned = record != null && record.status != LearningStatus.newItem;
    if (isLearned) {
      learned++;
      if (record.status == LearningStatus.mastered) mastered++;
      if (record.nextReviewAt != null && !record.nextReviewAt!.isAfter(now)) {
        due++;
      }
    }
    final group = item.tags.firstWhere(totals.containsKey, orElse: () => '');
    if (group.isEmpty) continue;
    totals[group] = totals[group]! + 1;
    if (isLearned) learnedByGroup[group] = learnedByGroup[group]! + 1;
    pictures.putIfAbsent(group, () => item.picture ?? '');
  }
  const teenPictures = {'기초': '🌱', '중급': '🌿', '심화': '🌳'};
  return _LearnSummary(
    poolSize: pool.length,
    learned: learned,
    mastered: mastered,
    due: due,
    nodes: [
      for (final group in groups)
        if (totals[group]! > 0)
          _PathNode(
            label: group,
            picture: mode == LearnerMode.kid
                ? (pictures[group] ?? '⭐')
                : teenPictures[group]!,
            total: totals[group]!,
            learned: learnedByGroup[group]!,
          ),
    ],
  );
}

_LearnSummary _watchSummary(WidgetRef ref, LearnerMode mode) {
  final progress = ref.watch(appControllerProvider.select((s) => s.progress));
  ref.watch(appControllerProvider.select((s) => s.customItems));
  final pool = lessonPoolFor(
    mode,
    ref.read(appControllerProvider.notifier).courseItems,
  );
  return _summarize(
    mode: mode,
    pool: pool,
    progress: progress,
    now: DateTime.now(),
  );
}

class _LearnTab extends ConsumerWidget {
  const _LearnTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = FamilyPalette.of(context);
    final theme = Theme.of(context);
    final family = ref.watch(familyControllerProvider);
    final settings = family.settings;
    final kid = settings.mode == LearnerMode.kid;
    final streak = ref.watch(appControllerProvider.select((s) => s.streakDays));
    final level = ref.watch(appControllerProvider.select((s) => s.level));
    final summary = _watchSummary(ref, settings.mode);
    final now = DateTime.now();
    final doneToday = settings.lessonsDoneOn(now);
    final goal = settings.dailyLessonGoal;
    final name = settings.learnerName.isEmpty
        ? ''
        : '${settings.learnerName}, ';
    final currentNode = summary.nodes.indexWhere((node) => !node.done);
    final examDays = kid ? null : settings.daysUntilExam(now);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        Row(
          children: [
            _Badge(icon: '🔥', value: '$streak', color: palette.streak),
            const SizedBox(width: 8),
            _Badge(icon: '⚡', value: 'Lv.$level', color: palette.xp),
            if (kid) ...[
              const SizedBox(width: 8),
              _Badge(
                icon: '🌟',
                value: '${settings.stickerCount}',
                color: palette.primary,
              ),
            ],
            const Spacer(),
            if (examDays != null)
              _Badge(
                icon: '📅',
                value: examDays > 0
                    ? 'D-$examDays'
                    : (examDays == 0 ? 'D-Day' : '시험 끝'),
                color: palette.error,
              ),
          ],
        ),
        const SizedBox(height: 18),
        Text(
          kid ? '$name오늘도 같이 공부해요!' : '$name오늘의 단어 학습',
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 14),
        _GoalCard(
          done: doneToday,
          goal: goal,
          due: summary.due,
          kid: kid,
          palette: palette,
        ),
        const SizedBox(height: 14),
        if (family.installingPack)
          const _InstallingCard()
        else
          FilledButton(
            key: const Key('family-start-lesson'),
            onPressed: summary.poolSize < 2
                ? null
                : () => context.push('/lesson'),
            style: FilledButton.styleFrom(
              backgroundColor: palette.success,
              minimumSize: const Size.fromHeight(64),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
            ),
            child: Text(
              doneToday >= goal
                  ? (kid ? '한 번 더 하기! ⭐' : '추가 학습하기')
                  : (kid ? '레슨 시작! 🚀' : '학습 시작'),
              style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800),
            ),
          ),
        const SizedBox(height: 24),
        Text(
          kid ? '나의 단어 여행' : '단계별 진도',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          '${summary.learned} / ${summary.poolSize} 단어 학습'
          '${summary.mastered > 0 ? ' · 완전히 외운 단어 ${summary.mastered}' : ''}',
          style: theme.textTheme.bodyMedium?.copyWith(color: palette.muted),
        ),
        const SizedBox(height: 12),
        for (final (index, node) in summary.nodes.indexed)
          _PathTile(
            node: node,
            current: index == currentNode,
            // Zig-zag like a trail.
            offset: kid ? sin(index * 1.1) * 44 : 0,
            palette: palette,
          ),
      ],
    );
  }
}

class _InstallingCard extends StatelessWidget {
  const _InstallingCard();

  @override
  Widget build(BuildContext context) => const Card(
    child: Padding(
      padding: EdgeInsets.all(20),
      child: Row(
        children: [
          SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(strokeWidth: 3),
          ),
          SizedBox(width: 16),
          Expanded(child: Text('단어를 준비하고 있어요…')),
        ],
      ),
    ),
  );
}

class _Badge extends StatelessWidget {
  const _Badge({required this.icon, required this.value, required this.color});

  final String icon;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(99),
    ),
    child: Text(
      '$icon $value',
      style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: 16),
    ),
  );
}

class _GoalCard extends StatelessWidget {
  const _GoalCard({
    required this.done,
    required this.goal,
    required this.due,
    required this.kid,
    required this.palette,
  });

  final int done;
  final int goal;
  final int due;
  final bool kid;
  final FamilyPalette palette;

  @override
  Widget build(BuildContext context) {
    final complete = done >= goal;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: palette.track, width: 2),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 64,
            height: 64,
            child: Stack(
              fit: StackFit.expand,
              children: [
                CircularProgressIndicator(
                  value: goal == 0 ? 0 : min(1, done / goal),
                  strokeWidth: 8,
                  color: palette.success,
                  backgroundColor: palette.track,
                ),
                Center(
                  child: Text(
                    complete ? '✅' : '$done/$goal',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  complete
                      ? (kid ? '오늘 목표 달성! 최고예요!' : '오늘 목표 달성')
                      : '오늘 목표: 레슨 $goal번',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 17,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  due > 0
                      ? (kid ? '다시 볼 단어 $due개가 기다려요' : '복습할 단어 $due개')
                      : (kid ? '새 단어를 만나 볼까요?' : '복습 완료 · 새 단어를 배울 차례'),
                  style: TextStyle(color: palette.muted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PathTile extends StatelessWidget {
  const _PathTile({
    required this.node,
    required this.current,
    required this.offset,
    required this.palette,
  });

  final _PathNode node;
  final bool current;
  final double offset;
  final FamilyPalette palette;

  @override
  Widget build(BuildContext context) {
    final color = node.done
        ? palette.streak
        : current
        ? palette.success
        : palette.track;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Transform.translate(
        offset: Offset(offset, 0),
        child: Column(
          children: [
            Stack(
              alignment: Alignment.center,
              children: [
                SizedBox(
                  width: 92,
                  height: 92,
                  child: CircularProgressIndicator(
                    value: node.ratio,
                    strokeWidth: 7,
                    color: color,
                    backgroundColor: palette.track,
                  ),
                ),
                Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: current || node.done
                        ? color.withValues(alpha: 0.18)
                        : palette.surface,
                    border: Border.all(color: color, width: 3),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    node.done ? '👑' : node.picture,
                    style: const TextStyle(fontSize: 34),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '${node.label} ${node.learned}/${node.total}',
              style: TextStyle(
                fontWeight: current ? FontWeight.w800 : FontWeight.w600,
                color: current ? palette.success : null,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StickerBookTab extends ConsumerWidget {
  const _StickerBookTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = FamilyPalette.of(context);
    final stickers = ref.watch(
      familyControllerProvider.select((state) => state.settings.stickers),
    );
    final owned = stickerPool.where(stickers.containsKey).length;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          '나의 스티커북',
          style: Theme.of(
            context,
          ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 4),
        Text(
          '$owned / ${stickerPool.length}개 모았어요 · 레슨을 끝내면 스티커를 받아요',
          style: TextStyle(color: palette.muted),
        ),
        const SizedBox(height: 16),
        GridView.count(
          crossAxisCount: 5,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          children: [
            for (final sticker in stickerPool)
              Container(
                decoration: BoxDecoration(
                  color: palette.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: palette.track, width: 2),
                ),
                alignment: Alignment.center,
                child: stickers.containsKey(sticker)
                    ? Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Text(sticker, style: const TextStyle(fontSize: 34)),
                          if (stickers[sticker]! > 1)
                            Positioned(
                              right: -10,
                              bottom: -6,
                              child: Text(
                                '×${stickers[sticker]}',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: palette.primary,
                                ),
                              ),
                            ),
                        ],
                      )
                    : Text(
                        '?',
                        style: TextStyle(
                          fontSize: 26,
                          color: palette.track,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
              ),
          ],
        ),
      ],
    );
  }
}

class _RecordTab extends ConsumerWidget {
  const _RecordTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = FamilyPalette.of(context);
    final settings = ref.watch(
      familyControllerProvider.select((state) => state.settings),
    );
    final summary = _watchSummary(ref, settings.mode);
    final sessions = ref.watch(
      appControllerProvider.select((state) => state.recentSessions),
    );
    final streak = ref.watch(appControllerProvider.select((s) => s.streakDays));
    final attempts = sessions.fold<int>(
      0,
      (sum, session) => sum + session.correctCount + session.wrongCount,
    );
    final correct = sessions.fold<int>(
      0,
      (sum, session) => sum + session.correctCount,
    );
    final remaining = summary.poolSize - summary.learned;
    final days = settings.daysUntilExam(DateTime.now());
    final perDay = days != null && days > 0 ? (remaining / days).ceil() : null;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          '학습 기록',
          style: Theme.of(
            context,
          ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 16),
        _RecordRow(label: '학습한 단어', value: '${summary.learned}개'),
        _RecordRow(label: '완전히 외운 단어', value: '${summary.mastered}개'),
        _RecordRow(label: '아직 안 배운 단어', value: '$remaining개'),
        _RecordRow(label: '지금 복습할 단어', value: '${summary.due}개'),
        _RecordRow(label: '연속 학습', value: '$streak일'),
        _RecordRow(
          label: '최근 레슨 정답률',
          value: attempts == 0 ? '-' : '${(correct * 100 / attempts).round()}%',
        ),
        if (perDay != null)
          _RecordRow(label: '시험까지 남은 단어를 다 보려면', value: '하루 $perDay개'),
        const SizedBox(height: 16),
        for (final node in summary.nodes) ...[
          Text('${node.label} ${node.learned}/${node.total}'),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: node.ratio,
              minHeight: 12,
              color: palette.success,
              backgroundColor: palette.track,
            ),
          ),
          const SizedBox(height: 14),
        ],
      ],
    );
  }
}

class _RecordRow extends StatelessWidget {
  const _RecordRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Row(
      children: [
        Expanded(child: Text(label, style: const TextStyle(fontSize: 16))),
        Text(
          value,
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
        ),
      ],
    ),
  );
}

class _FamilySettingsTab extends ConsumerWidget {
  const _FamilySettingsTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(
      familyControllerProvider.select((state) => state.settings),
    );
    final controller = ref.read(familyControllerProvider.notifier);
    final kid = settings.mode == LearnerMode.kid;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          kid ? '보호자 설정' : '설정',
          style: Theme.of(
            context,
          ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 12),
        ListTile(
          leading: const Icon(Icons.badge_outlined),
          title: const Text('이름'),
          subtitle: Text(
            settings.learnerName.isEmpty ? '설정 안 함' : settings.learnerName,
          ),
          onTap: () async {
            final name = await _askName(context, settings.learnerName);
            if (name != null) controller.setLearnerName(name);
          },
        ),
        ListTile(
          leading: const Icon(Icons.flag_outlined),
          title: const Text('하루 목표'),
          subtitle: Text('레슨 ${settings.dailyLessonGoal}번'),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                tooltip: '목표 줄이기',
                onPressed: settings.dailyLessonGoal <= 1
                    ? null
                    : () => controller.setDailyLessonGoal(
                        settings.dailyLessonGoal - 1,
                      ),
                icon: const Icon(Icons.remove_circle_outline),
              ),
              IconButton(
                tooltip: '목표 늘리기',
                onPressed: settings.dailyLessonGoal >= 10
                    ? null
                    : () => controller.setDailyLessonGoal(
                        settings.dailyLessonGoal + 1,
                      ),
                icon: const Icon(Icons.add_circle_outline),
              ),
            ],
          ),
        ),
        if (!kid)
          ListTile(
            leading: const Icon(Icons.event_outlined),
            title: const Text('시험일 (D-day)'),
            subtitle: Text(
              settings.examDate == null
                  ? '설정 안 함'
                  : '${settings.examDate!.year}.${settings.examDate!.month}.${settings.examDate!.day}',
            ),
            trailing: settings.examDate == null
                ? null
                : IconButton(
                    tooltip: '시험일 지우기',
                    icon: const Icon(Icons.clear),
                    onPressed: () => controller.setExamDate(null),
                  ),
            onTap: () async {
              final now = DateTime.now();
              final picked = await showDatePicker(
                context: context,
                initialDate: settings.examDate ?? DateTime(now.year, 11, 15),
                firstDate: DateTime(now.year, now.month, now.day),
                lastDate: DateTime(now.year + 3),
              );
              if (picked != null) controller.setExamDate(picked);
            },
          ),
        const Divider(height: 32),
        ListTile(
          leading: const Icon(Icons.swap_horiz),
          title: const Text('학습자 모드 바꾸기'),
          subtitle: Text(kid ? '지금: 초등 모드' : '지금: 중고등 모드'),
          onTap: () => context.push('/family/setup'),
        ),
        ListTile(
          leading: const Icon(Icons.apps_outlined),
          title: const Text('전체 기능 열기'),
          subtitle: const Text('자료실, 파일 가져오기, Drive 동기화 등 기존 기능'),
          onTap: () async {
            if (kid) {
              final allowed = await showParentGate(context);
              if (!allowed) return;
            }
            controller.unlockClassic();
          },
        ),
      ],
    );
  }

  Future<String?> _askName(BuildContext context, String current) {
    final textController = TextEditingController(text: current);
    return showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('이름'),
        content: TextField(
          controller: textController,
          autofocus: true,
          maxLength: 20,
          decoration: const InputDecoration(hintText: '예: 민준'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('취소'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(textController.text),
            child: const Text('저장'),
          ),
        ],
      ),
    );
  }
}

/// A simple grown-up check (multiplication) before a child can leave the
/// family screens. It keeps curious taps out; it is not a security control.
Future<bool> showParentGate(BuildContext context) async {
  final random = Random();
  final left = 6 + random.nextInt(4);
  final right = 3 + random.nextInt(7);
  final textController = TextEditingController();
  final result = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('보호자 확인'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('$left × $right = ?', style: const TextStyle(fontSize: 26)),
          const SizedBox(height: 12),
          TextField(
            key: const Key('parent-gate-answer'),
            controller: textController,
            autofocus: true,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            onSubmitted: (value) =>
                Navigator.of(context).pop(int.tryParse(value) == left * right),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('취소'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(
            context,
          ).pop(int.tryParse(textController.text) == left * right),
          child: const Text('확인'),
        ),
      ],
    ),
  );
  return result ?? false;
}
