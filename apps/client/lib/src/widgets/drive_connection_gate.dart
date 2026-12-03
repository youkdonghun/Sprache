import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../state/app_state.dart';
import '../state/connection_state.dart';

class DriveConnectionGate extends ConsumerStatefulWidget {
  const DriveConnectionGate({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<DriveConnectionGate> createState() =>
      _DriveConnectionGateState();
}

class _DriveConnectionGateState extends ConsumerState<DriveConnectionGate> {
  @override
  Widget build(BuildContext context) {
    final config = ref.watch(appConfigProvider);
    // Widget tests and the explicit mock/demo build keep their deterministic
    // in-memory workflow.
    if (config.mockMode) return widget.child;
    final app = ref.watch(appControllerProvider);
    if (!app.isHydrated) {
      return ColoredBox(
        color: Theme.of(context).colorScheme.surface,
        child: SafeArea(
          child: Center(
            child: Semantics(
              liveRegion: true,
              label: '학습 데이터를 불러오는 중',
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 320),
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '학습 데이터를 불러오는 중',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 16),
                      const LinearProgressIndicator(
                        key: Key('app-startup-progress'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }
    final connection = ref.watch(connectionControllerProvider);
    // A previously linked learner can use cached content while offline.
    // An unlinked profile must connect before entering the study workspace.
    if (app.driveConnected) {
      return widget.child;
    }

    final busy = connection.busy;
    final stage = connection.stage;
    final error = connection.diagnostic;
    return ColoredBox(
      color: Theme.of(context).colorScheme.surface,
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Card(
                elevation: 0,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(28, 30, 28, 26),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Align(
                        child: Container(
                          width: 68,
                          height: 68,
                          decoration: BoxDecoration(
                            color: Theme.of(
                              context,
                            ).colorScheme.primaryContainer,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Icon(
                            Icons.add_to_drive_rounded,
                            size: 34,
                            color: Theme.of(
                              context,
                            ).colorScheme.onPrimaryContainer,
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),
                      Text(
                        'Google로 시작하기',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.headlineSmall
                            ?.copyWith(fontWeight: FontWeight.w900),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'Google Drive에 학습 기록을 연결하고 필요한 자료를 내려받아요.',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                      const SizedBox(height: 18),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Theme.of(
                            context,
                          ).colorScheme.surfaceContainerLow,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(Icons.verified_user_outlined, size: 20),
                            SizedBox(width: 9),
                            Expanded(
                              child: Text(
                                'PDF 원본은 올리지 않아요. 가져온 학습 데이터만 선택한 Drive 폴더에 저장해요.',
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (!kIsWeb &&
                          defaultTargetPlatform == TargetPlatform.windows) ...[
                        const SizedBox(height: 10),
                        const Text(
                          '127.0.0.1은 Google 로그인을 마친 뒤 이 PC의 Sprache로 돌아오기 위한 Windows용 주소예요.',
                          textAlign: TextAlign.center,
                        ),
                      ],
                      if (busy) ...[
                        const SizedBox(height: 18),
                        const LinearProgressIndicator(
                          key: Key('google-connection-progress'),
                        ),
                        const SizedBox(height: 9),
                        Text(
                          stage == null
                              ? 'Google Drive 연결을 준비하고 있어요.'
                              : stage.label,
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                      if (error != null && !busy) ...[
                        const SizedBox(height: 18),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Theme.of(context).colorScheme.errorContainer,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            error.message,
                            style: TextStyle(
                              color: Theme.of(
                                context,
                              ).colorScheme.onErrorContainer,
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 20),
                      FilledButton.icon(
                        key: const Key('required-google-drive-connect'),
                        onPressed: busy
                            ? null
                            : () => ref
                                  .read(connectionControllerProvider.notifier)
                                  .connect(),
                        icon: const Icon(Icons.login_rounded),
                        label: Text(error == null ? 'Google로 계속' : '다시 연결'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
