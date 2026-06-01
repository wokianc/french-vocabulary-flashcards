import 'dart:async';
import 'dart:ui';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:french_vocab_mobile/app/app_bootstrap.dart';
import 'package:french_vocab_mobile/data/db/app_database.dart';
import 'package:french_vocab_mobile/data/repositories/in_memory_group_repository.dart';
import 'package:french_vocab_mobile/features/settings/application/user_settings_controller.dart';
import 'package:french_vocab_mobile/features/sync/sync.dart';
import 'package:french_vocab_mobile/src/app/session_app_controller.dart';
import 'package:french_vocab_mobile/src/auth/auth_api_client.dart';
import 'package:french_vocab_mobile/src/auth/session_store.dart';
import 'package:french_vocab_mobile/src/discovery/server_discovery.dart';
import 'package:french_vocab_mobile/src/discovery/server_models.dart';
import 'package:http/http.dart' as http;

import '../fakes/in_memory_key_value_store.dart';

void main() {
  testWidgets('error handlers install a release-safe fallback widget', (
    tester,
  ) async {
    final previousBuilder = ErrorWidget.builder;
    final previousOnError = FlutterError.onError;
    final previousPlatformOnError = PlatformDispatcher.instance.onError;
    addTearDown(() {
      ErrorWidget.builder = previousBuilder;
      FlutterError.onError = previousOnError;
      PlatformDispatcher.instance.onError = previousPlatformOnError;
    });

    installMobileAppErrorHandlers();
    final widget = ErrorWidget.builder(
      FlutterErrorDetails(exception: StateError('broken surface')),
    );

    await tester.pumpWidget(
      Directionality(textDirection: TextDirection.ltr, child: widget),
    );

    expect(find.text('Something went wrong'), findsOneWidget);
    expect(find.text('The app can keep running.'), findsOneWidget);
  });

  testWidgets('bootstrap host disposes app-owned resources', (tester) async {
    final httpClient = _CloseTrackingClient();
    final syncCoordinator = _NoopSyncCoordinator();
    final secureStore = InMemoryKeyValueStore();
    final settingsStore = InMemoryKeyValueStore();
    final bootstrap = MobileAppBootstrap(
      appDatabase: AppDatabase(),
      groupRepository: InMemoryGroupRepository(),
      sessionController: SessionAppController(
        authApiClient: AuthApiClient(httpClient: httpClient),
        discoveryService: const _NoopDiscovery(),
        deviceIdentityStore: DeviceIdentityStore(secureStore),
        sessionStore: SessionStore(secureStore),
        settingsStore: ServerSettingsStore(settingsStore),
        autoDiscoverOnInitialize: false,
      ),
      syncCoordinator: syncCoordinator,
      userSettingsController: UserSettingsController(),
      httpClient: httpClient,
    );

    await tester.pumpWidget(MobileAppBootstrapHost(bootstrap: bootstrap));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();

    expect(httpClient.closed, isTrue);
    expect(syncCoordinator.disposed, isTrue);
  });
}

final class _CloseTrackingClient extends http.BaseClient {
  bool closed = false;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    return http.StreamedResponse(Stream<List<int>>.value(const <int>[]), 500);
  }

  @override
  void close() {
    closed = true;
    super.close();
  }
}

final class _NoopDiscovery implements ServerDiscoveryService {
  const _NoopDiscovery();

  @override
  Future<ServerConnection?> discover() async => null;
}

final class _NoopSyncCoordinator implements MobileSyncCoordinator {
  bool disposed = false;

  @override
  Future<int> pendingCount({required String userId}) async => 0;

  @override
  Future<int> refreshPendingCount({String? userId}) async => 0;

  @override
  Future<SyncOutcome?> sync(SyncTrigger trigger) async => null;

  @override
  void start() {}

  @override
  void stop() {}

  @override
  void dispose() {
    disposed = true;
  }
}
