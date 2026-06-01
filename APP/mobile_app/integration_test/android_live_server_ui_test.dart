import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:french_vocab_mobile/app/app.dart';
import 'package:french_vocab_mobile/data/db/app_database.dart';
import 'package:french_vocab_mobile/data/repositories/learning_state_repository.dart';
import 'package:french_vocab_mobile/data/repositories/library_repository.dart';
import 'package:french_vocab_mobile/data/repositories/settings_repository.dart';
import 'package:french_vocab_mobile/data/repositories/sqlite_group_repository.dart';
import 'package:french_vocab_mobile/data/repositories/sync_queue_repository.dart';
import 'package:french_vocab_mobile/data/repositories/user_state_repository.dart';
import 'package:french_vocab_mobile/features/library_import/library_api_client.dart';
import 'package:french_vocab_mobile/features/library_import/library_import_service.dart';
import 'package:french_vocab_mobile/features/settings/application/user_settings_controller.dart';
import 'package:french_vocab_mobile/features/sync/sync.dart';
import 'package:french_vocab_mobile/src/app/session_app_controller.dart';
import 'package:french_vocab_mobile/src/auth/auth_api_client.dart';
import 'package:french_vocab_mobile/src/auth/session_store.dart';
import 'package:french_vocab_mobile/src/discovery/server_discovery.dart';
import 'package:sqflite/sqflite.dart' as sqflite;

import '../test/fakes/in_memory_key_value_store.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  const e2eMode = String.fromEnvironment('E2E_MODE');
  if (e2eMode != '1') {
    testWidgets('live Android server UI E2E is gated', (tester) async {
      markTestSkipped(
        'Pass --dart-define=E2E_MODE=1 and E2E_SERVER_URL to run this test.',
      );
    });
    return;
  }

  testWidgets('live Android runtime imports, studies, syncs, and restarts',
      (tester) async {
    const serverUrl = String.fromEnvironment('E2E_SERVER_URL');
    expect(serverUrl, isNotEmpty, reason: 'Pass --dart-define=E2E_SERVER_URL.');

    final runtime = await _LiveUiRuntime.create();
    addTearDown(runtime.dispose);

    await _pumpApp(tester, runtime);

    final unique = DateTime.now().microsecondsSinceEpoch;
    final username = 'live_ui_$unique';
    const credential = 'e2e_' 'password_' '123';
    await runtime.sessionController.connectManual(serverUrl);
    expect(runtime.sessionController.connection, isNotNull);
    expect(runtime.sessionController.canRegisterOnCurrentServer, isTrue);

    await _registerServerAccount(
      serverUrl: serverUrl,
      username: username,
      displayName: 'Live UI $unique',
      credential: credential,
    );
    await runtime.sessionController.login(
      username: username,
      password: credential,
    );
    await _pumpUntil(tester, () => runtime.sessionController.isAuthenticated);
    await _pumpApp(tester, runtime, initialLocation: '/');
    await _pumpUntil(
      tester,
      () => find.text('No vocabulary library found.').evaluate().isNotEmpty,
    );

    await _downloadLibraryDirectly(runtime);
    await tester.pumpWidget(const SizedBox.shrink());
    await _pumpFrames(tester);
    await _pumpApp(tester, runtime, initialLocation: '/');

    final animalsGroup = find.byKey(
      const ValueKey<String>('group-group-animals'),
    );
    await _pumpUntil(tester, () => animalsGroup.evaluate().isNotEmpty);
    await tester.tap(animalsGroup);
    final frenchWord = find.byKey(const ValueKey<String>('french-word'));
    await _pumpUntil(tester, () => frenchWord.evaluate().isNotEmpty);
    final visibleFrenchWords = tester
        .widgetList<Text>(
          find.descendant(
            of: frenchWord,
            matching: find.byType(Text, skipOffstage: false),
          ),
        )
        .map((text) => text.data ?? text.textSpan?.toPlainText())
        .whereType<String>()
        .toList();
    expect(
      visibleFrenchWords.any(
        (word) => word == 'chat' || word == 'chienne',
      ),
      isTrue,
    );

    await tester.tap(find.bySemanticsLabel('Familiarity 1'));
    await _pumpFrames(tester);
    await tester
        .tap(find.byKey(const ValueKey<String>('learning-back-sync-first')));
    await _pumpUntil(tester, () => find.text('Animals').evaluate().isNotEmpty);

    await _syncDirectly(runtime);

    await tester.pumpWidget(const SizedBox.shrink());
    await _pumpFrames(tester);
    await runtime.restartSessionController();

    await _pumpApp(tester, runtime);
    await _pumpUntil(tester, () => find.text('Animals').evaluate().isNotEmpty);
  });
}

Future<void> _pumpApp(
  WidgetTester tester,
  _LiveUiRuntime runtime, {
  String initialLocation = '/login',
}) async {
  await tester.pumpWidget(
    FrenchVocabularyApp(
      appDatabase: runtime.appDatabase,
      groupRepository: SqliteGroupRepository(runtime.appDatabase),
      sessionController: runtime.sessionController,
      userSettingsController: UserSettingsController(
        settingsRepository: SettingsRepository(runtime.appDatabase),
      ),
      initialLocation: initialLocation,
    ),
  );
  await _pumpFrames(tester);
}

Future<void> _downloadLibraryDirectly(_LiveUiRuntime runtime) async {
  final session = runtime.sessionController.session;
  final connection = runtime.sessionController.connection;
  expect(session, isNotNull);
  expect(connection, isNotNull);

  final root = runtime.databaseFile.parent;
  final service = LibraryImportService(
    apiClient: LibraryApiClient(httpClient: runtime.httpClient),
    libraryRepository: LibraryRepository(runtime.appDatabase),
    learningStateRepository: LearningStateRepository(runtime.appDatabase),
    settingsRepository: SettingsRepository(runtime.appDatabase),
    databaseFactory: sqflite.databaseFactory,
    scratchDirectory: Directory(path.join(root.path, 'library_import_scratch')),
    assetRootDirectory: Directory(path.join(root.path, 'library_assets')),
  );
  final result = await service.downloadAndImportLatest(
    serverBaseUri: connection!.uri,
    sessionToken: session!.sessionToken,
    userId: session.userId,
    userConfirmedUpdate: true,
    userConfirmedLargeDownload: true,
  );
  expect(result.cardCount, greaterThan(0));
}

Future<void> _syncDirectly(_LiveUiRuntime runtime) async {
  final session = runtime.sessionController.session;
  final connection = runtime.sessionController.connection;
  final device = runtime.sessionController.deviceIdentity;
  expect(session, isNotNull);
  expect(connection, isNotNull);
  expect(device, isNotNull);

  final syncQueue = SyncQueueRepository(runtime.appDatabase);
  expect(await syncQueue.pendingCount(userId: session!.userId), greaterThan(0));

  final outcome = await UserStateSyncEngine(
    userStateRepository: UserStateRepository(runtime.appDatabase),
    syncQueueRepository: syncQueue,
    apiClient: HttpUserStateSyncApiClient(httpClient: runtime.httpClient),
  ).sync(
    userId: session.userId,
    deviceId: device!.deviceId,
    sessionToken: session.sessionToken,
    serverBaseUri: connection!.uri,
    trigger: SyncTrigger.manualSettings,
  );
  expect(outcome.status, SyncOutcomeStatus.success);
  expect(outcome.pendingCount, 0);
  runtime.sessionController.setPendingChangesCount(outcome.pendingCount);
}

Future<void> _pumpFrames(
  WidgetTester tester, {
  int frames = 12,
  Duration step = const Duration(milliseconds: 100),
}) async {
  for (var index = 0; index < frames; index += 1) {
    await tester.pump(step);
  }
}

Future<void> _pumpUntil(
  WidgetTester tester,
  bool Function() condition, {
  Duration timeout = const Duration(seconds: 15),
}) async {
  final deadline = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(deadline)) {
    await tester.pump(const Duration(milliseconds: 200));
    if (condition()) {
      return;
    }
  }
  expect(condition(), isTrue);
}

Future<void> _registerServerAccount({
  required String serverUrl,
  required String username,
  required String displayName,
  required String credential,
}) async {
  final hostUri = Uri.parse(serverUrl);
  final response = await http.post(
    hostUri.replace(path: '/api/mobile/auth/register'),
    headers: const {'Content-Type': 'application/json'},
    body: jsonEncode({
      'username': username,
      'display_name': displayName,
      'password': credential,
      'device_id': 'host-pre-register-$username',
      'device_name': 'Host pre-register',
      'platform': 'android',
    }),
  );
  expect(response.statusCode, 201, reason: response.body);
}

final class _LiveUiRuntime {
  _LiveUiRuntime._({
    required this.appDatabase,
    required this.databaseFile,
    required this.keyValueStore,
    required this.httpClient,
    required this.sessionController,
  });

  final AppDatabase appDatabase;
  final File databaseFile;
  final InMemoryKeyValueStore keyValueStore;
  final http.Client httpClient;
  SessionAppController sessionController;

  static Future<_LiveUiRuntime> create() async {
    final temp = await getTemporaryDirectory();
    final databaseFile = File(
      path.join(
        temp.path,
        'french_vocab_live_ui_${DateTime.now().microsecondsSinceEpoch}.sqlite',
      ),
    );
    if (await databaseFile.exists()) {
      await databaseFile.delete();
    }
    final appDatabase = AppDatabase(databasePath: databaseFile.path);
    final keyValueStore = InMemoryKeyValueStore();
    final httpClient = http.Client();
    return _LiveUiRuntime._(
      appDatabase: appDatabase,
      databaseFile: databaseFile,
      keyValueStore: keyValueStore,
      httpClient: httpClient,
      sessionController: _createSessionController(
        keyValueStore: keyValueStore,
        httpClient: httpClient,
      ),
    );
  }

  Future<void> restartSessionController() async {
    sessionController.dispose();
    sessionController = _createSessionController(
      keyValueStore: keyValueStore,
      httpClient: httpClient,
    );
  }

  Future<void> dispose() async {
    sessionController.dispose();
    httpClient.close();
    await appDatabase.close();
    if (await databaseFile.exists()) {
      await databaseFile.delete();
    }
  }
}

SessionAppController _createSessionController({
  required InMemoryKeyValueStore keyValueStore,
  required http.Client httpClient,
}) {
  final settingsStore = ServerSettingsStore(keyValueStore);
  return SessionAppController(
    authApiClient: AuthApiClient(httpClient: httpClient),
    discoveryService: CompositeServerDiscoveryService(
      mdnsDiscovery: const MdnsServerDiscoveryService(),
      settingsStore: settingsStore,
      healthClient: ServerHealthClient(httpClient),
    ),
    deviceIdentityStore: DeviceIdentityStore(keyValueStore),
    sessionStore: SessionStore(keyValueStore),
    settingsStore: settingsStore,
    autoDiscoverOnInitialize: false,
  );
}
