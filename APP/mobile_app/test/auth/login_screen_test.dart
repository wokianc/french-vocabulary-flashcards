import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:french_vocab_mobile/core/design/app_theme.dart';
import 'package:french_vocab_mobile/features/auth/presentation/login_screen.dart';
import 'package:french_vocab_mobile/src/app/session_app_controller.dart';
import 'package:french_vocab_mobile/src/auth/auth_api_client.dart';
import 'package:french_vocab_mobile/src/auth/session_store.dart';
import 'package:french_vocab_mobile/src/discovery/server_discovery.dart';
import 'package:french_vocab_mobile/src/discovery/server_models.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../fakes/in_memory_key_value_store.dart';

void main() {
  testWidgets('manual connect validates an empty server URL locally', (
    tester,
  ) async {
    final controller = _controller();

    await _pumpLogin(tester, controller);
    await tester.tap(
      find.byKey(const ValueKey<String>('login-connect-button')),
    );
    await tester.pump();

    expect(find.text('Enter a server URL.'), findsOneWidget);
  });

  testWidgets('login validates required username and password locally', (
    tester,
  ) async {
    final controller = _controller(
      httpClient: MockClient((request) async {
        expect(request.url.path, '/api/mobile/server/info');
        return http.Response(_serverInfoJson(), 200);
      }),
    );
    await controller.connectManual('http://192.168.1.5:8765');

    await _pumpLogin(tester, controller);
    await tester.ensureVisible(
      find.byKey(const ValueKey<String>('login-submit-button')),
    );
    await tester.tap(
      find.byKey(const ValueKey<String>('login-submit-button')),
    );
    await tester.pump();

    expect(find.text('Enter username.'), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey<String>('login-username-field')),
      'marie',
    );
    await tester.tap(
      find.byKey(const ValueKey<String>('login-submit-button')),
    );
    await tester.pump();

    expect(find.text('Enter password.'), findsOneWidget);
  });
}

Future<void> _pumpLogin(
  WidgetTester tester,
  SessionAppController controller,
) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.navyTheme(),
      home: LoginScreen(controller: controller),
    ),
  );
  await tester.pump();
}

SessionAppController _controller({http.Client? httpClient}) {
  final secureStore = InMemoryKeyValueStore();
  return SessionAppController(
    authApiClient: AuthApiClient(
      httpClient: httpClient ?? MockClient((_) async => http.Response('', 404)),
    ),
    discoveryService: const _NoopDiscovery(),
    deviceIdentityStore: DeviceIdentityStore(secureStore),
    sessionStore: SessionStore(secureStore),
    settingsStore: ServerSettingsStore(InMemoryKeyValueStore()),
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
    "allow_mobile_registration":false,
    "mdns":{"status":"running"}
  }
  ''';
}

final class _NoopDiscovery implements ServerDiscoveryService {
  const _NoopDiscovery();

  @override
  Future<ServerConnection?> discover() async => null;
}
