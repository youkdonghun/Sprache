import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../domain/family_mode.dart';
import '../../state/family_state.dart';
import 'family_theme.dart';

/// Chooses who uses this device. Each child's phone picks once.
class FamilySetupScreen extends ConsumerStatefulWidget {
  const FamilySetupScreen({super.key});

  @override
  ConsumerState<FamilySetupScreen> createState() => _FamilySetupScreenState();
}

class _FamilySetupScreenState extends ConsumerState<FamilySetupScreen> {
  late final TextEditingController _name = TextEditingController(
    text: ref.read(familyControllerProvider).settings.learnerName,
  );
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _choose(LearnerMode mode) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(familyControllerProvider.notifier)
          .chooseMode(mode, learnerName: _name.text.trim());
      if (!mounted) return;
      context.go('/home');
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = '단어를 준비하지 못했습니다. 다시 시도해 주세요.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = FamilyPalette.of(context);
    final current = ref.watch(
      familyControllerProvider.select((state) => state.settings.mode),
    );
    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(title: const Text('누가 공부하나요?')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                TextField(
                  controller: _name,
                  maxLength: 20,
                  enabled: !_busy,
                  decoration: const InputDecoration(
                    labelText: '이름 (선택)',
                    hintText: '예: 민준',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                _ModeCard(
                  key: const Key('family-mode-kid'),
                  emoji: '🧒',
                  title: '초등학생 모드',
                  lines: const [
                    '그림 영단어 345개 + 초등 필수 영단어 576개',
                    '학년에 맞춰 그림·뜻·듣기·철자 문제 (보호자 탭에서 학년 설정)',
                    '짧은 레슨 · 칭찬 효과 · 스티커 모으기',
                    '보호자 확인 없이 설정을 바꿀 수 없어요',
                  ],
                  selected: current == LearnerMode.kid,
                  color: palette.success,
                  onTap: _busy ? null : () => _choose(LearnerMode.kid),
                ),
                _ModeCard(
                  key: const Key('family-mode-teen'),
                  emoji: '🎓',
                  title: '중고등학생 모드',
                  lines: const [
                    '고등 필수 영단어 2,808개 (NGSL 핵심어)',
                    'FSRS 복습 일정 · 시험 D-day · 하루 목표',
                    '뜻 고르기, 듣기, 철자 쓰기 문제',
                  ],
                  selected: current == LearnerMode.teen,
                  color: palette.primary,
                  onTap: _busy ? null : () => _choose(LearnerMode.teen),
                ),
                _ModeCard(
                  key: const Key('family-mode-classic'),
                  emoji: '🛠️',
                  title: '전체 기능',
                  lines: const ['자료실, 파일 가져오기, 시험, Drive 동기화 등 모든 기능'],
                  selected: current == LearnerMode.classic,
                  color: palette.muted,
                  onTap: _busy ? null : () => _choose(LearnerMode.classic),
                ),
                if (_busy) ...[
                  const SizedBox(height: 16),
                  const Center(child: CircularProgressIndicator()),
                  const SizedBox(height: 8),
                  const Center(child: Text('단어를 준비하고 있어요…')),
                ],
                if (_error != null) ...[
                  const SizedBox(height: 16),
                  Text(_error!, style: TextStyle(color: palette.error)),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ModeCard extends StatelessWidget {
  const _ModeCard({
    super.key,
    required this.emoji,
    required this.title,
    required this.lines,
    required this.selected,
    required this.color,
    required this.onTap,
  });

  final String emoji;
  final String title;
  final List<String> lines;
  final bool selected;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Material(
        color: color.withValues(alpha: selected ? 0.16 : 0.06),
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: color, width: selected ? 3 : 1.5),
            ),
            child: Row(
              children: [
                Text(emoji, style: const TextStyle(fontSize: 44)),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title + (selected ? ' (사용 중)' : ''),
                        style: const TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 6),
                      for (final line in lines)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text('· $line'),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Entry point shown at the top of the full app's settings.
class FamilyModeEntryCard extends ConsumerWidget {
  const FamilyModeEntryCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final family = ref.watch(familyControllerProvider);
    final familyMode = family.settings.isFamilyMode;
    return Card(
      key: const Key('family-mode-entry'),
      child: ListTile(
        leading: Text(
          familyMode
              ? (family.settings.mode == LearnerMode.kid ? '🧒' : '🎓')
              : '👨‍👩‍👧',
          style: const TextStyle(fontSize: 28),
        ),
        title: Text(familyMode ? '간단 학습 화면으로 돌아가기' : '아이용 간단 모드'),
        subtitle: Text(
          familyMode
              ? '보호자용 전체 기능을 닫고 아이 화면으로 돌아갑니다'
              : '초등·중고등 학생에게 맞춘 듀오링고식 간단 화면으로 바꿉니다',
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: () {
          if (familyMode) {
            ref.read(familyControllerProvider.notifier).returnToFamilyHome();
            context.go('/home');
          } else {
            context.push('/family/setup');
          }
        },
      ),
    );
  }
}
