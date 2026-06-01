import 'package:flutter_test/flutter_test.dart';
import 'package:french_vocab_mobile/data/api/mobile_contracts.dart';
import 'package:french_vocab_mobile/data/db/app_database.dart';
import 'package:french_vocab_mobile/data/models/models.dart' as model;
import 'package:french_vocab_mobile/data/repositories/repositories.dart';
import 'package:french_vocab_mobile/features/sync/sync.dart';
import 'package:french_vocab_mobile/src/app/session_app_controller.dart';
import 'package:french_vocab_mobile/src/auth/auth_api_client.dart';
import 'package:french_vocab_mobile/src/auth/session_store.dart';
import 'package:french_vocab_mobile/src/discovery/server_discovery.dart';
import 'package:french_vocab_mobile/src/discovery/server_models.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../fakes/in_memory_key_value_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  late AppDatabase appDatabase;
  late UserStateRepository userStates;
  late SyncQueueRepository syncQueue;
  late SessionAppController sessionController;
  late FakeSyncApiClient apiClient;
  late UserStateSyncCoordinator coordinator;

  setUp(() async {
    appDatabase = AppDatabase(
      databaseFactory: databaseFactoryFfi,
      databasePath: inMemoryDatabasePath,
    );
    await LibraryRepository(appDatabase).importBundle(_bundle());
    userStates = UserStateRepository(appDatabase);
    syncQueue = SyncQueueRepository(appDatabase);
    sessionController = _sessionController();
    apiClient = FakeSyncApiClient();
    coordinator = UserStateSyncCoordinator(
      sessionController: sessionController,
      syncEngine: UserStateSyncEngine(
        userStateRepository: userStates,
        syncQueueRepository: syncQueue,
        apiClient: apiClient,
      ),
      syncQueueRepository: syncQueue,
      periodicInterval: const Duration(hours: 24),
    );
  });

  tearDown(() async {
    coordinator.dispose();
    sessionController.dispose();
    await appDatabase.close();
  });

  test('manual coordinator sync pushes pending queue and updates count',
      () async {
    await sessionController.initialize();
    await sessionController.connectManual('http://192.168.1.5:8765');
    await sessionController.login(username: 'marie', password: 'secret');
    await userStates.saveTextOverride(
      userId: 'user-1',
      cardKey: 'chat_fr',
      fieldKey: model.EditableFieldKeys.enTranslation,
      overrideText: 'house cat',
      updatedAt: DateTime.utc(2026, 5, 13, 1),
    );

    final before = await coordinator.refreshPendingCount(userId: 'user-1');
    final outcome = await coordinator.sync(SyncTrigger.manualSettings);

    expect(before, 1);
    expect(outcome?.status, SyncOutcomeStatus.success);
    expect(
      apiClient.lastPush?.changes.userTextOverrides.single.overrideText,
      'house cat',
    );
    expect(await syncQueue.pendingCount(userId: 'user-1'), 0);
    expect(sessionController.pendingChangesCount, 0);
  });

  test('after-login listener syncs pending queue once authenticated', () async {
    await userStates.saveTextOverride(
      userId: 'user-1',
      cardKey: 'chat_fr',
      fieldKey: model.EditableFieldKeys.enTranslation,
      overrideText: 'after login value',
      updatedAt: DateTime.utc(2026, 5, 13, 1),
    );
    coordinator.start();

    await sessionController.initialize();
    await sessionController.connectManual('http://192.168.1.5:8765');
    await sessionController.login(username: 'marie', password: 'secret');
    await _pumpUntilQueueDrained(syncQueue);

    expect(
      apiClient.lastPush?.changes.userTextOverrides.single.overrideText,
      'after login value',
    );
    expect(await syncQueue.pendingCount(userId: 'user-1'), 0);
    expect(sessionController.pendingChangesCount, 0);
  });
}

Future<void> _pumpUntilQueueDrained(SyncQueueRepository syncQueue) async {
  for (var attempt = 0; attempt < 100; attempt += 1) {
    if (await syncQueue.pendingCount(userId: 'user-1') == 0) {
      return;
    }
    await pumpEventQueue();
  }
}

SessionAppController _sessionController() {
  final secureStore = InMemoryKeyValueStore();
  final settingsStore = InMemoryKeyValueStore();
  return SessionAppController(
    authApiClient: AuthApiClient(
      httpClient: MockClient((request) async {
        if (request.url.path == '/api/mobile/server/info') {
          return http.Response(_serverInfoJson(), 200);
        }
        if (request.url.path == '/api/mobile/auth/login') {
          return http.Response('''
          {
            "user_id":"user-1",
            "username":"marie",
            "display_name":"Marie",
            "session_token":"token",
            "expires_at":"2026-06-12T00:00:00+00:00",
            "active_device_count":1,
            "active_device_limit":3
          }
          ''', 200);
        }
        return http.Response('', 404);
      }),
    ),
    discoveryService: const _NoDiscovery(),
    deviceIdentityStore: DeviceIdentityStore(secureStore),
    sessionStore: SessionStore(secureStore),
    settingsStore: ServerSettingsStore(settingsStore),
    autoDiscoverOnInitialize: false,
  );
}

String _serverInfoJson() {
  return '''
  {
    "server_name":"French Vocabulary Local Server",
    "version":"0.1.0",
    "host":"0.0.0.0",
    "port":8765,
    "api_base_path":"/api",
    "local_url":"http://localhost:8765",
    "manual_connection_url":"http://192.168.1.5:8765",
    "allow_mobile_registration":true,
    "mdns":{"status":"running"}
  }
  ''';
}

final class _NoDiscovery implements ServerDiscoveryService {
  const _NoDiscovery();

  @override
  Future<ServerConnection?> discover() async => null;
}

final class FakeSyncApiClient implements UserStateSyncApiClient {
  SyncPushRequest? lastPush;

  @override
  Future<SyncPushResponse> push({
    required Uri serverBaseUri,
    required String sessionToken,
    required SyncPushRequest request,
  }) async {
    lastPush = request;
    return SyncPushResponse.fromJson({
      'accepted_count': request.changes.userTextOverrides.length,
      'rejected_count': 0,
      'ignored_count': 0,
      'server_time': '2026-05-13T03:00:00Z',
      'session_expires_at': '2026-06-12T03:00:00Z',
      'rejections': const <Object?>[],
    });
  }

  @override
  Future<SyncPullResponse> pull({
    required Uri serverBaseUri,
    required String sessionToken,
    required DateTime? since,
  }) async {
    return SyncPullResponse.fromJson({
      'server_time': '2026-05-13T03:00:00Z',
      'session_expires_at': '2026-06-12T03:00:00Z',
      'changes': const SyncChanges().toJson(),
    });
  }
}

LocalLibraryBundle _bundle() {
  final now = DateTime.utc(2026, 5, 13);
  return LocalLibraryBundle(
    library: model.Library(
      id: 'default',
      version: 'v1',
      name: 'Default French Library',
      createdAt: now,
      updatedAt: now,
    ),
    groups: const <model.VocabularyGroup>[],
    cards: [
      model.Card(
        cardKey: 'chat_fr',
        libraryId: 'default',
        wordType: 'noun',
        frenchWord: 'chat',
        initialFamiliarity: 0,
        archived: false,
      ),
    ],
    nounDetails: [
      model.NounDetails(
        cardKey: 'chat_fr',
        gender: model.Gender.masculine,
        mascSingular: 'un chat',
        mascPlural: 'des chats',
        femSingular: '0',
        femPlural: '0',
      ),
    ],
    examples: const <model.Example>[],
    mediaAssets: const <model.MediaAsset>[],
    memberships: const <model.CardGroupMembership>[],
  );
}
