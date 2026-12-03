import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../backup/backup_file_service.dart';
import '../state/app_state.dart';
import '../state/connection_state.dart';

class DriveConnectionGate extends ConsumerStatefulWidget {
  const DriveConnectionGate({
    super.key,
    required this.child,
    this.migrationExportOnly = const bool.fromEnvironment(
      'SPRACHE_MIGRATION_EXPORT_ONLY',
    ),
    this.saveBackupFile,
  });

  final Widget child;
  final bool migrationExportOnly;
  final Future<String?> Function(Map<String, Object?>)? saveBackupFile;

  @override
  ConsumerState<DriveConnectionGate> createState() =>
      _DriveConnectionGateState();
}

class _DriveConnectionGateState extends ConsumerState<DriveConnectionGate> {
  bool _exporting = false;
  String? _exportedPath;
  String? _exportError;

  Future<void> _exportMigrationBackup() async {
    if (_exporting) return;
    setState(() {
      _exporting = true;
      _exportError = null;
    });
    try {
      final archive = ref.read(appControllerProvider.notifier).exportArchive();
      final path = await (widget.saveBackupFile ?? saveFullBackupFile)(archive);
      if (!mounted) return;
      setState(() {
        _exportedPath = path;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _exportError = '백업을 저장하지 못했어요. 저장 위치를 확인하고 다시 시도해 주세요.';
      });
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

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
    if (widget.migrationExportOnly) {
      return ColoredBox(
        color: Theme.of(context).colorScheme.surface,
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Icon(Icons.save_alt_rounded, size: 48),
                        const SizedBox(height: 16),
                        Text(
                          '학습 기록 백업',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.headlineSmall,
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          '앱 서명이 바뀌기 전에 이 기기의 학습 기록을 파일로 저장하세요. '
                          '저장한 파일을 확인한 뒤 새 앱을 설치할 수 있어요.',
                          textAlign: TextAlign.center,
                        ),
                        if (_exportedPath != null) ...[
                          const SizedBox(height: 16),
                          const Text(
                            '백업을 저장했어요. 파일 앱에서 선택한 폴더에 '
                            'sprache-backup으로 시작하는 JSON 파일이 있는지 확인하세요.',
                            key: const Key('migration-backup-saved'),
                          ),
                        ],
                        if (_exportError != null) ...[
                          const SizedBox(height: 16),
                          Text(
                            _exportError!,
                            key: const Key('migration-backup-error'),
                          ),
                        ],
                        const SizedBox(height: 20),
                        FilledButton.icon(
                          key: const Key('migration-export-backup'),
                          onPressed: _exporting ? null : _exportMigrationBackup,
                          icon: const Icon(Icons.download_rounded),
                          label: Text(_exporting ? '백업을 저장하는 중' : '전체 백업 저장'),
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
                        '학습 기록을 연결하고 필요한 자료만 받아요.',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodyMedium,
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
