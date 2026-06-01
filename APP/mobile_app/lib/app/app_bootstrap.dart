import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../data/db/app_database.dart';
import '../data/repositories/group_repository.dart';
import '../data/repositories/settings_repository.dart';
import '../data/repositories/sqlite_group_repository.dart';
import '../data/repositories/sync_queue_repository.dart';
import '../data/repositories/user_state_repository.dart';
import '../features/settings/application/user_settings_controller.dart';
import '../features/sync/sync.dart';
import '../src/app/session_app_controller.dart';
import '../src/auth/auth_api_client.dart';
import '../src/auth/session_store.dart';
import '../src/discovery/server_discovery.dart';
import '../src/storage/key_value_stores.dart';
import 'app.dart';

typedef MobileAppBootstrapFactory = Future<MobileAppBootstrap> Function();

Future<void> runMobileApp({MobileAppBootstrapFactory? createBootstrap}) async {
  WidgetsFlutterBinding.ensureInitialized();
  installMobileAppErrorHandlers();

  final runner = runZonedGuarded<Future<void>>(() async {
    final bootstrap = await (createBootstrap ?? MobileAppBootstrap.create)();
    runApp(MobileAppBootstrapHost(bootstrap: bootstrap));
  }, _reportUncaughtError);
  await runner;
}

void installMobileAppErrorHandlers() {
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
  };
  ErrorWidget.builder = (_) {
    return const Material(
      color: Color(0xFFF7F2EA),
      child: Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Something went wrong',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Color(0xFF13233F),
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              SizedBox(height: 8),
              Text(
                'The app can keep running.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Color(0xFF45536B), fontSize: 14),
              ),
            ],
          ),
        ),
      ),
    );
  };
  PlatformDispatcher.instance.onError = (error, stackTrace) {
    _reportUncaughtError(error, stackTrace);
    return true;
  };
}

void _reportUncaughtError(Object error, StackTrace stackTrace) {
  FlutterError.reportError(
    FlutterErrorDetails(
      exception: error,
      stack: stackTrace,
      library: 'french_vocab_mobile',
    ),
  );
}

final class MobileAppBootstrap {
  MobileAppBootstrap({
    required this.appDatabase,
    required this.groupRepository,
    required this.sessionController,
    required this.syncCoordinator,
    required this.userSettingsController,
    required http.Client httpClient,
  }) : _httpClient = httpClient;

  final AppDatabase appDatabase;
  final GroupRepository groupRepository;
  final SessionAppController sessionController;
  final MobileSyncCoordinator syncCoordinator;
  final UserSettingsController userSettingsController;
  final http.Client _httpClient;
  bool _disposed = false;

  static Future<MobileAppBootstrap> create() async {
    AppDatabase? appDatabase;
    http.Client? httpClient;
    SessionAppController? sessionController;
    MobileSyncCoordinator? syncCoordinator;
    UserSettingsController? userSettingsController;
    try {
      appDatabase = AppDatabase();
      httpClient = http.Client();
      final secureStore = SecureStorageKeyValueStore(
        const FlutterSecureStorage(),
      );
      final sharedPreferences = await SharedPreferences.getInstance();
      final settingsStore = ServerSettingsStore(
        SharedPreferencesKeyValueStore(sharedPreferences),
      );
      sessionController = SessionAppController(
        authApiClient: AuthApiClient(httpClient: httpClient),
        discoveryService: CompositeServerDiscoveryService(
          mdnsDiscovery: const MdnsServerDiscoveryService(),
          settingsStore: settingsStore,
          healthClient: ServerHealthClient(httpClient),
        ),
        deviceIdentityStore: DeviceIdentityStore(secureStore),
        sessionStore: SessionStore(secureStore),
        settingsStore: settingsStore,
      );
      final syncQueueRepository = SyncQueueRepository(appDatabase);
      syncCoordinator = UserStateSyncCoordinator(
        sessionController: sessionController,
        syncEngine: UserStateSyncEngine(
          userStateRepository: UserStateRepository(appDatabase),
          syncQueueRepository: syncQueueRepository,
          apiClient: HttpUserStateSyncApiClient(httpClient: httpClient),
        ),
        syncQueueRepository: syncQueueRepository,
      )..start();
      userSettingsController = UserSettingsController(
        settingsRepository: SettingsRepository(appDatabase),
      );

      return MobileAppBootstrap(
        appDatabase: appDatabase,
        groupRepository: SqliteGroupRepository(appDatabase),
        sessionController: sessionController,
        syncCoordinator: syncCoordinator,
        userSettingsController: userSettingsController,
        httpClient: httpClient,
      );
    } catch (_) {
      syncCoordinator?.dispose();
      sessionController?.dispose();
      userSettingsController?.dispose();
      httpClient?.close();
      await appDatabase?.close();
      rethrow;
    }
  }

  Widget buildApp() {
    return FrenchVocabularyApp(
      appDatabase: appDatabase,
      groupRepository: groupRepository,
      sessionController: sessionController,
      syncCoordinator: syncCoordinator,
      userSettingsController: userSettingsController,
    );
  }

  Future<void> dispose() async {
    if (_disposed) {
      return;
    }
    _disposed = true;
    syncCoordinator.dispose();
    sessionController.dispose();
    userSettingsController.dispose();
    _httpClient.close();
    await appDatabase.close();
  }
}

class MobileAppBootstrapHost extends StatefulWidget {
  const MobileAppBootstrapHost({required this.bootstrap, super.key});

  final MobileAppBootstrap bootstrap;

  @override
  State<MobileAppBootstrapHost> createState() => _MobileAppBootstrapHostState();
}

class _MobileAppBootstrapHostState extends State<MobileAppBootstrapHost> {
  @override
  void dispose() {
    unawaited(widget.bootstrap.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return widget.bootstrap.buildApp();
  }
}
