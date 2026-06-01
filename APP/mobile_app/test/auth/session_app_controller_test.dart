import 'package:flutter_test/flutter_test.dart';
import 'package:french_vocab_mobile/app/app_state.dart';
import 'package:french_vocab_mobile/src/app/session_app_controller.dart';
import 'package:french_vocab_mobile/src/auth/auth_api_client.dart';
import 'package:french_vocab_mobile/src/auth/auth_models.dart';
import 'package:french_vocab_mobile/src/auth/session_store.dart';
import 'package:french_vocab_mobile/src/discovery/server_discovery.dart';
import 'package:french_vocab_mobile/src/discovery/server_models.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../fakes/in_memory_key_value_store.dart';

void main() {
  group('M03 session app controller', () {
    test(
      'keeps offline study available while stored session is unexpired',
      () async {
        final stores = _Stores();
        await stores.sessionStore.saveSession(
          _storedSession(expiresAt: DateTime.utc(2026, 6, 12)),
        );
        final controller = _controller(
          stores: stores,
          discovery: const _FakeDiscovery(null),
          now: () => DateTime.utc(2026, 6, 1),
        );

        await controller.initialize();
        await controller.discoverServer();

        expect(controller.isAuthenticated, isTrue);
        expect(controller.reachability, ServerReachability.offline);
        expect(controller.statusText, 'Server offline · Local mode');
      },
    );

    test('locks local content after the 30-day session expiry', () async {
      final stores = _Stores();
      final deviceIdentity = await stores.deviceIdentityStore.readOrCreate();
      await stores.sessionStore.saveSession(
        _storedSession(expiresAt: DateTime.utc(2026, 6, 12)),
      );
      final controller = _controller(
        stores: stores,
        discovery: const _FakeDiscovery(null),
        now: () => DateTime.utc(2026, 6, 13),
      );

      await controller.initialize();

      expect(controller.isAuthenticated, isFalse);
      expect(controller.sessionExpired, isTrue);
      expect(controller.localContentLocked, isTrue);
      expect(controller.lockReason, SessionLockReason.expired);
      expect(controller.session, isNull);
      expect(await stores.sessionStore.readSession(), isNull);
      expect(
        (await stores.deviceIdentityStore.readOrCreate()).deviceId,
        deviceIdentity.deviceId,
      );
      expect(controller.statusText, 'Session expired · Login required');
    });

    test('manual connection records server and registration policy', () async {
      final stores = _Stores();
      final controller = _controller(
        stores: stores,
        discovery: const _FakeDiscovery(null),
        httpClient: MockClient((request) async {
          expect(request.url.path, '/api/mobile/server/info');
          return http.Response(_serverInfoJson(allowRegistration: true), 200);
        }),
      );

      await controller.initialize();
      await controller.connectManual('http://192.168.1.5:8765');

      expect(controller.reachability, ServerReachability.connected);
      expect(controller.canRegisterOnCurrentServer, isTrue);
      expect(
        (await stores.settingsStore.readLastServerUri()).toString(),
        'http://192.168.1.5:8765',
      );
    });

    test(
      'login stores token and clears device limit errors after success',
      () async {
        final stores = _Stores();
        var requestCount = 0;
        final controller = _controller(
          stores: stores,
          discovery: const _FakeDiscovery(null),
          httpClient: MockClient((request) async {
            requestCount += 1;
            if (request.url.path == '/api/mobile/server/info') {
              return http.Response(
                _serverInfoJson(allowRegistration: true),
                200,
              );
            }
            expect(request.url.path, '/api/mobile/auth/login');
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
          }),
        );

        await controller.initialize();
        await controller.connectManual('http://192.168.1.5:8765');
        await controller.login(username: 'marie', password: 'Secur3Pass!');

        final stored = await stores.sessionStore.readSession();
        expect(requestCount, 2);
        expect(controller.isAuthenticated, isTrue);
        expect(stored?.sessionToken, 'token');
      },
    );
  });

  group('M21 offline session lock', () {
    test(
      'manual logout clears only the active token and locks local content',
      () async {
        final stores = _Stores();
        final deviceIdentity = await stores.deviceIdentityStore.readOrCreate();
        await stores.secureStore.write('local-user-state-sentinel', 'kept');
        await stores.settingsKeyValueStore.write(
          'local-library-sentinel',
          'kept',
        );
        await stores.sessionStore.saveSession(
          _storedSession(expiresAt: DateTime.utc(2026, 6, 12)),
        );
        final controller = _controller(
          stores: stores,
          discovery: const _FakeDiscovery(null),
          now: () => DateTime.utc(2026, 6, 1),
        );

        await controller.initialize();
        controller.setPendingChangesCount(3);
        await controller.logout();

        expect(controller.isAuthenticated, isFalse);
        expect(controller.canUseLocalContent, isFalse);
        expect(controller.localContentLocked, isTrue);
        expect(controller.lockReason, SessionLockReason.loggedOut);
        expect(controller.pendingChangesCount, 3);
        expect(controller.statusText, 'Login required');
        expect(await stores.sessionStore.readSession(), isNull);
        expect(
          await stores.secureStore.read('local-user-state-sentinel'),
          'kept',
        );
        expect(
          await stores.settingsKeyValueStore.read('local-library-sentinel'),
          'kept',
        );
        expect(
          (await stores.deviceIdentityStore.readOrCreate()).deviceId,
          deviceIdentity.deviceId,
        );
      },
    );

    test(
      'sync 401 can lock the session without deleting pending changes',
      () async {
        final stores = _Stores();
        await stores.sessionStore.saveSession(
          _storedSession(expiresAt: DateTime.utc(2026, 6, 12)),
        );
        final controller = _controller(
          stores: stores,
          discovery: const _FakeDiscovery(null),
          now: () => DateTime.utc(2026, 6, 1),
        );

        await controller.initialize();
        controller.setPendingChangesCount(2);
        await controller.lockExpiredSession(
          message: 'Session expired. Login required.',
        );

        expect(controller.sessionExpired, isTrue);
        expect(controller.localContentLocked, isTrue);
        expect(controller.pendingChangesCount, 2);
        expect(controller.message, 'Session expired. Login required.');
        expect(await stores.sessionStore.readSession(), isNull);
      },
    );

    test('app state treats logout as a locked local-content state', () async {
      final stores = _Stores();
      await stores.sessionStore.saveSession(
        _storedSession(expiresAt: DateTime.utc(2026, 6, 12)),
      );
      final sessionController = _controller(
        stores: stores,
        discovery: const _FakeDiscovery(null),
        now: () => DateTime.utc(2026, 6, 1),
      );

      await sessionController.initialize();
      final appStateController = AppStateController(
        sessionController: sessionController,
      );
      await appStateController.initialize();
      sessionController.setPendingChangesCount(4);

      await appStateController.logout();

      expect(appStateController.state.isLocked, isTrue);
      expect(appStateController.state.statusText, 'Login required');
      expect(appStateController.state.pendingSyncCount, 4);
      expect(appStateController.state.userId, 'user-1');
    });
  });
}

class _Stores {
  _Stores()
      : secureStore = InMemoryKeyValueStore(),
        settingsKeyValueStore = InMemoryKeyValueStore() {
    sessionStore = SessionStore(secureStore);
    deviceIdentityStore = DeviceIdentityStore(secureStore);
    settingsStore = ServerSettingsStore(settingsKeyValueStore);
  }

  final InMemoryKeyValueStore secureStore;
  final InMemoryKeyValueStore settingsKeyValueStore;
  late final SessionStore sessionStore;
  late final DeviceIdentityStore deviceIdentityStore;
  late final ServerSettingsStore settingsStore;
}

SessionAppController _controller({
  required _Stores stores,
  required ServerDiscoveryService discovery,
  http.Client? httpClient,
  NowProvider? now,
}) {
  final client = httpClient ?? MockClient((_) async => http.Response('', 404));
  return SessionAppController(
    authApiClient: AuthApiClient(httpClient: client),
    discoveryService: discovery,
    deviceIdentityStore: stores.deviceIdentityStore,
    sessionStore: stores.sessionStore,
    settingsStore: stores.settingsStore,
    now: now,
    autoDiscoverOnInitialize: false,
  );
}

StoredSession _storedSession({required DateTime expiresAt}) {
  return StoredSession(
    userId: 'user-1',
    username: 'marie',
    displayName: 'Marie',
    sessionToken: 'token',
    expiresAt: expiresAt,
    deviceId: 'device-1',
    deviceName: 'iPhone',
    platform: 'ios',
    activeDeviceCount: 1,
    activeDeviceLimit: 3,
  );
}

String _serverInfoJson({required bool allowRegistration}) {
  return '''
  {
    "server_name":"French Vocabulary Local Server",
    "version":"0.1.0",
    "host":"0.0.0.0",
    "port":8765,
    "api_base_path":"/api",
    "local_url":"http://localhost:8765",
    "lan_url":"http://192.168.1.5:8765",
    "manual_connection_url":"http://192.168.1.5:8765",
    "allow_mobile_registration":$allowRegistration,
    "bind_warning":null,
    "mdns":{
      "enabled":true,
      "status":"running",
      "service_type":"_french_vocab_server._tcp.local.",
      "service_name":"French Vocabulary Local Server._french_vocab_server._tcp.local.",
      "lan_ip":"192.168.1.5",
      "error":null
    },
    "security_boundary":{
      "network_scope":"local_lan_only",
      "admin_access":"localhost_only_until_admin_login",
      "mobile_api_access":"lan_allowed_with_bearer_session",
      "public_internet":"disabled",
      "cors_allowed_origins":[],
      "cors_rejected_origins":[],
      "security_headers":[],
      "warnings":[]
    },
    "capabilities":{"mobile_api":true}
  }
  ''';
}

class _FakeDiscovery implements ServerDiscoveryService {
  const _FakeDiscovery(this.connection);

  final ServerConnection? connection;

  @override
  Future<ServerConnection?> discover() async => connection;
}
