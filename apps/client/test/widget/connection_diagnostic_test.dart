import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:sprache/src/app.dart';
import 'package:sprache/src/backup/backup_archive.dart';
import 'package:sprache/src/config/app_config.dart';
import 'package:sprache/src/data/study_store.dart';
import 'package:sprache/src/domain/study_preferences.dart';
import 'package:sprache/src/integrations/google/desktop_google_oauth.dart';
import 'package:sprache/src/integrations/google/google_connection_service.dart';
import 'package:sprache/src/integrations/google/google_drive_client.dart';
import 'package:sprache/src/state/app_state.dart';
import 'package:sprache/src/state/connection_state.dart';
import 'package:sprache/src/widgets/drive_connection_gate.dart';

void main() {
  testWidgets('production startup names the wait while local data loads', (
    tester,
  ) async {
    final store = _SlowProfileStore();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          studyStoreProvider.overrideWithValue(store),
          appConfigProvider.overrideWithValue(
            const AppConfig(
              googleAndroidClientId: '',
              googleDesktopClientId: '',
              googleServerClientId: '',
              appEnvironment: 'test',
              mockMode: false,
            ),
          ),
        ],
        child: const SpracheApp(),
      ),
    );
    expect(find.byKey(const Key('app-startup-progress')), findsOneWidget);
    expect(find.text('학습 데이터를 불러오는 중'), findsOneWidget);
    store.ready.complete();
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('required-google-drive-connect')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('start-guest-preview')), findsNothing);
  });

  testWidgets('production startup keeps local progress behind Google sign-in', (
    tester,
  ) async {
    final store = MemoryStudyStore();
    final cancelledConnection = _CancelledConnectionService();
    Widget buildApp() => ProviderScope(
      key: UniqueKey(),
      overrides: [
        studyStoreProvider.overrideWithValue(store),
        googleConnectionServiceProvider.overrideWithValue(cancelledConnection),
        appConfigProvider.overrideWithValue(
          const AppConfig(
            googleAndroidClientId: '',
            googleDesktopClientId: '',
            googleAppleClientId: '',
            googleServerClientId: '',
            appEnvironment: 'test',
            mockMode: false,
          ),
        ),
      ],
      child: const SpracheApp(),
    );
    await tester.pumpWidget(buildApp());
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('required-google-drive-connect')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('required-google-drive-connect')));
    await tester.pumpAndSettle();
    expect(cancelledConnection.connectCount, 1);
    expect(cancelledConnection.pullCount, 0);
    expect(find.byKey(const Key('home-header')), findsNothing);
    final firstContainer = ProviderScope.containerOf(
      tester.element(find.byType(SpracheApp)),
    );
    final firstController = firstContainer.read(appControllerProvider.notifier);
    firstController.recordAnswer(
      item: firstController.selectedItems.first,
      correct: true,
      studiedAt: DateTime.now(),
      exerciseType: 'meaning',
    );
    await firstController.flushPendingWrites();

    await tester.pumpWidget(buildApp());
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('home-header')), findsNothing);
    final restarted = ProviderScope.containerOf(
      tester.element(find.byType(SpracheApp)),
    ).read(appControllerProvider.notifier);
    expect(restarted.state.learnerAccessStage, LearnerAccessStage.localLearner);
    expect(restarted.state.driveConnected, isFalse);
    expect(restarted.state.progress, isNotEmpty);
    expect(
      find.byKey(const Key('required-google-drive-connect')),
      findsOneWidget,
    );
    expect(cancelledConnection.connectCount, 1);
    expect(cancelledConnection.pullCount, 0);
  });

  testWidgets('production gate offers only Google sign-in', (tester) async {
    final store = _FailingPreferenceStore();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          studyStoreProvider.overrideWithValue(store),
          appConfigProvider.overrideWithValue(
            const AppConfig(
              googleAndroidClientId: '',
              googleDesktopClientId: '',
              googleServerClientId: '',
              appEnvironment: 'test',
              mockMode: false,
            ),
          ),
        ],
        child: const SpracheApp(),
      ),
    );
    await tester.pumpAndSettle();
    store.failSaves = true;
    expect(
      find.byKey(const Key('required-google-drive-connect')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('start-guest-preview')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('migration bridge exports the complete local archive', (
    tester,
  ) async {
    Map<String, Object?>? savedArchive;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          studyStoreProvider.overrideWithValue(MemoryStudyStore()),
          appConfigProvider.overrideWithValue(
            const AppConfig(
              googleAndroidClientId: '',
              googleDesktopClientId: '',
              googleServerClientId: '',
              appEnvironment: 'test',
              mockMode: false,
            ),
          ),
        ],
        child: MaterialApp(
          home: DriveConnectionGate(
            migrationExportOnly: true,
            saveBackupFile: (archive) async {
              savedArchive = archive;
              return 'content://sprache-backup.json';
            },
            child: const Text('학습 홈'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('migration-export-backup')), findsOneWidget);
    expect(find.text('학습 홈'), findsNothing);
    expect(
      find.byKey(const Key('required-google-drive-connect')),
      findsNothing,
    );

    final container = ProviderScope.containerOf(
      tester.element(find.byType(DriveConnectionGate)),
    );
    final controller = container.read(appControllerProvider.notifier);
    controller.recordAnswer(
      item: controller.selectedItems.first,
      correct: true,
      studiedAt: DateTime.now(),
      exerciseType: 'meaning',
    );
    await controller.flushPendingWrites();

    await tester.tap(find.byKey(const Key('migration-export-backup')));
    await tester.pumpAndSettle();
    expect(savedArchive?['schemaVersion'], 1);
    expect(savedArchive?['snapshotSchemaVersion'], 3);
    expect(savedArchive?['progress'], isNotEmpty);
    expect(const BackupArchiveCodec().validate(savedArchive!).progressCount, 1);
    expect(find.byKey(const Key('migration-backup-saved')), findsOneWidget);
  });

  testWidgets('account reauth failure gives a useful login diagnostic', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          studyStoreProvider.overrideWithValue(MemoryStudyStore()),
          googleConnectionServiceProvider.overrideWithValue(
            _CancelledConnectionService(
              const GoogleSignInException(
                code: GoogleSignInExceptionCode.canceled,
                description: '[16] Account reauth failed.',
              ),
            ),
          ),
          appConfigProvider.overrideWithValue(
            const AppConfig(
              googleAndroidClientId: 'android-client-id',
              googleDesktopClientId: '',
              googleServerClientId: 'server-client-id',
              appEnvironment: 'test',
              mockMode: false,
            ),
          ),
        ],
        child: const SpracheApp(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('required-google-drive-connect')));
    await tester.pumpAndSettle();
    expect(find.textContaining('앱의 Google 인증 설정을 확인해야 해요'), findsOneWidget);
    expect(find.textContaining('GoogleSignInException('), findsNothing);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(SpracheApp)),
    );
    expect(
      container.read(connectionControllerProvider).diagnostic?.code,
      'GOOGLE-ANDROID-ACCOUNT-REAUTH',
    );
  });

  testWidgets(
    'Windows explains loopback and shows the current Google connection step',
    (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      final service = _WaitingFolderService();
      try {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              studyStoreProvider.overrideWithValue(MemoryStudyStore()),
              appConfigProvider.overrideWithValue(
                const AppConfig(
                  googleAndroidClientId: '',
                  googleDesktopClientId: 'desktop-client-id',
                  googleAppleClientId: '',
                  googleServerClientId: '',
                  appEnvironment: 'test',
                  mockMode: false,
                ),
              ),
              googleConnectionServiceProvider.overrideWithValue(service),
            ],
            child: const SpracheApp(),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('required-google-drive-connect')),
          findsOneWidget,
        );
        expect(
          find.textContaining('127.0.0.1은 Google 로그인을 마친 뒤'),
          findsOneWidget,
        );
        expect(find.textContaining('운영자'), findsNothing);

        final connectGoogle = find.byKey(
          const Key('required-google-drive-connect'),
        );
        await tester.tap(connectGoogle);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        expect(
          find.byKey(const Key('google-connection-progress')),
          findsOneWidget,
        );
        expect(find.text('2/4 Drive 폴더 선택'), findsOneWidget);
        expect(
          find.textContaining('127.0.0.1은 Google 로그인을 마친 뒤'),
          findsOneWidget,
        );

        service.complete();
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('home-settings')), findsOneWidget);
        await tester.tap(find.byKey(const Key('home-settings')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('settings-overview-storage')));
        await tester.pumpAndSettle();
        expect(find.text('연결됨'), findsOneWidget);
        expect(tester.takeException(), isNull);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    },
  );

  testWidgets('settings can copy an actionable connection diagnostic', (
    tester,
  ) async {
    String? clipboardText;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          clipboardText =
              (call.arguments as Map<Object?, Object?>)['text'] as String?;
        }
        return null;
      },
    );

    try {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            studyStoreProvider.overrideWithValue(MemoryStudyStore()),
            googleConnectionServiceProvider.overrideWithValue(
              _OAuthFailureService(),
            ),
          ],
          child: const SpracheApp(),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('home-settings')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('settings-overview-storage')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('connect-google')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('connect-google')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('connection-diagnostic')), findsOneWidget);
      expect(
        find.text('GOOGLE-TOKEN-EXCHANGE-400-INVALID-CLIENT'),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('copy-connection-diagnostic')));
      await tester.pump(const Duration(milliseconds: 100));

      expect(clipboardText, contains('진단 코드: GOOGLE-TOKEN-EXCHANGE'));
      expect(clipboardText, contains('로컬 데이터: 유지됨'));
      expect(find.text('오류 진단 내용을 복사했어요.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    } finally {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      );
    }
  });

  testWidgets('settings shows recovery steps and a safe quarantine preview', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          studyStoreProvider.overrideWithValue(MemoryStudyStore()),
          googleConnectionServiceProvider.overrideWithValue(
            _QuarantinedSnapshotService(),
          ),
        ],
        child: const SpracheApp(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('home-settings')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('settings-overview-storage')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('connect-google')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('connect-google')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('connection-recovery-steps')), findsOneWidget);
    expect(find.byKey(const Key('remote-quarantine-preview')), findsOneWidget);
    expect(
      find.byKey(const Key('remote-quarantine-safe-preview')),
      findsOneWidget,
    );
    expect(find.textContaining('123 bytes'), findsOneWidget);
    expect(find.textContaining('private study content'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}

class _SlowProfileStore extends MemoryStudyStore {
  final ready = Completer<void>();

  @override
  Future<StoredProfile> loadProfile() async {
    await ready.future;
    return super.loadProfile();
  }
}

class _FailingPreferenceStore extends MemoryStudyStore {
  bool failSaves = false;

  @override
  Future<void> savePreferences(StudyPreferences preferences) async {
    if (failSaves) throw StateError('Local storage unavailable');
    await super.savePreferences(preferences);
  }
}

class _CancelledConnectionService implements GoogleConnectionService {
  _CancelledConnectionService([Object? error])
    : error = error ?? StateError('Google sign-in cancelled.');

  final Object error;
  int connectCount = 0;
  int pullCount = 0;

  @override
  Future<GoogleConnectionResult> connect({
    GoogleConnectionStageCallback? onStage,
  }) async {
    connectCount += 1;
    onStage?.call(GoogleConnectionStage.signIn);
    throw error;
  }

  @override
  Future<void> disconnect() async {}

  @override
  Future<Map<String, Object?>?> pullSnapshot() async {
    pullCount += 1;
    return null;
  }

  @override
  Future<void> pushSnapshot(Map<String, Object?> snapshot) async {}
}

class _OAuthFailureService implements GoogleConnectionService {
  @override
  Future<GoogleConnectionResult> connect({
    GoogleConnectionStageCallback? onStage,
  }) {
    onStage?.call(GoogleConnectionStage.signIn);
    throw const GoogleOAuthException(
      operation: 'Google token exchange',
      statusCode: 400,
      code: 'invalid_client',
      description: 'The OAuth client was not found.',
    );
  }

  @override
  Future<void> disconnect() async {}

  @override
  Future<Map<String, Object?>?> pullSnapshot() async => null;

  @override
  Future<void> pushSnapshot(Map<String, Object?> snapshot) async {}
}

class _WaitingFolderService implements GoogleConnectionService {
  final _result = Completer<GoogleConnectionResult>();
  Map<String, Object?>? snapshot;

  void complete() {
    if (_result.isCompleted) return;
    _result.complete(
      const GoogleConnectionResult(
        folderId: 'folder-id',
        folderName: 'Sprache test',
        mock: false,
      ),
    );
  }

  @override
  Future<GoogleConnectionResult> connect({
    GoogleConnectionStageCallback? onStage,
  }) {
    onStage?.call(GoogleConnectionStage.signIn);
    onStage?.call(GoogleConnectionStage.folderSelection);
    return _result.future;
  }

  @override
  Future<void> disconnect() async {}

  @override
  Future<Map<String, Object?>?> pullSnapshot() async => snapshot;

  @override
  Future<void> pushSnapshot(Map<String, Object?> snapshot) async {
    this.snapshot = snapshot;
  }
}

class _QuarantinedSnapshotService implements GoogleConnectionService {
  @override
  Future<GoogleConnectionResult> connect({
    GoogleConnectionStageCallback? onStage,
  }) async {
    onStage?.call(GoogleConnectionStage.preparingDrive);
    return const GoogleConnectionResult(
      folderId: 'drive-root',
      folderName: 'WordStudyData',
      mock: false,
    );
  }

  @override
  Future<void> disconnect() async {}

  @override
  Future<Map<String, Object?>?> pullSnapshot() {
    return Future.error(
      DriveDataIntegrityException(
        'drive_manifest_sha_mismatch',
        'checksum mismatch: private study content',
        quarantine: DriveQuarantineRecord(
          fileId: 'quarantine-copy',
          fileName: 'snapshot.json.sha-mismatch.copy',
          sourceFileId: 'snapshot-file',
          createdAt: DateTime.utc(2026, 7, 29),
          reasonCode: 'drive_manifest_sha_mismatch',
          preview: 'snapshot.json · 123 bytes · SHA-256 0123456789abcdef…',
        ),
      ),
    );
  }

  @override
  Future<void> pushSnapshot(Map<String, Object?> snapshot) async {}
}
