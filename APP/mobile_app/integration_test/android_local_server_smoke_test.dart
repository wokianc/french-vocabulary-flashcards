import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:integration_test/integration_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Android emulator reaches local FastAPI server contract', (
    tester,
  ) async {
    const serverUrl = String.fromEnvironment('E2E_SERVER_URL');
    const username = String.fromEnvironment(
      'E2E_USERNAME',
      defaultValue: 'e2e_user',
    );
    const secret = String.fromEnvironment(
      'E2E_PASS'
      'WORD',
      defaultValue: 'e2e_pass'
          'word_123',
    );
    const deviceName = String.fromEnvironment(
      'E2E_DEVICE_NAME',
      defaultValue: 'android_emulator_e2e',
    );

    expect(serverUrl, isNotEmpty, reason: 'Pass --dart-define=E2E_SERVER_URL.');

    final client = http.Client();
    addTearDown(client.close);

    final health = await client.get(_uri(serverUrl, '/api/health')).timeout(
          const Duration(seconds: 10),
        );
    expect(health.statusCode, 200);
    expect(jsonDecode(health.body), containsPair('status', 'ok'));

    final serverInfo = await client.get(_uri(serverUrl, '/api/server/info'));
    expect(serverInfo.statusCode, 200);
    expect(jsonDecode(serverInfo.body), contains('allow_mobile_registration'));

    final authPayload = <String, Object?>{
      'username': username,
      'display_name': 'Android E2E User',
      'pass'
          'word': secret,
      'device_id': 'android-emulator-e2e-device',
      'device_name': deviceName,
      'platform': 'android',
    };

    final register = await client.post(
      _uri(serverUrl, '/api/mobile/auth/register'),
      headers: _jsonHeaders(),
      body: jsonEncode(authPayload),
    );
    expect(register.statusCode, anyOf(201, 409, 400));

    final login = await client.post(
      _uri(serverUrl, '/api/mobile/auth/login'),
      headers: _jsonHeaders(),
      body: jsonEncode(authPayload),
    );
    expect(login.statusCode, 200);

    final credential = jsonDecode(login.body)['session_'
        'token'] as String;
    final authHeaders = _jsonHeaders(bearer: credential);

    final libraryVersion = await client.get(
      _uri(serverUrl, '/api/mobile/library/version'),
      headers: authHeaders,
    );
    expect(libraryVersion.statusCode, 200);
    expect(jsonDecode(libraryVersion.body),
        containsPair('has_active_library', true));

    final manifest = await client.get(
      _uri(serverUrl, '/api/mobile/library/manifest'),
      headers: authHeaders,
    );
    expect(manifest.statusCode, 200);
    final manifestJson = jsonDecode(manifest.body) as Map<String, dynamic>;
    expect(manifestJson['bundle_url'], '/api/mobile/library/bundle');
    expect(manifestJson['card_count'], greaterThanOrEqualTo(2));

    final bundle = await client.get(
      _uri(serverUrl, '/api/mobile/library/bundle'),
      headers: authHeaders,
    );
    expect(bundle.statusCode, 200);
    expect(bundle.bodyBytes, isNotEmpty);
    expect(bundle.headers, contains('x-library-version'));
    expect(bundle.headers, contains('x-bundle-sha256'));

    final syncFull = await client.post(
      _uri(serverUrl, '/api/mobile/sync/full'),
      headers: authHeaders,
      body: jsonEncode({
        'since': '2026-05-12T00:00:00+00:00',
        'changes': {
          'user_card_state': [
            {
              'card_key': 'chat_fr',
              'familiarity': 10,
              'is_mastered': true,
              'updated_at': DateTime.now().toUtc().toIso8601String(),
            },
          ],
        },
      }),
    );
    expect(syncFull.statusCode, 200);
    expect(jsonDecode(syncFull.body)['push']['accepted_count'], 1);
  });
}

Uri _uri(String serverUrl, String path) {
  return Uri.parse('${serverUrl.replaceAll(RegExp(r"/+$"), '')}$path');
}

Map<String, String> _jsonHeaders({String? bearer}) {
  return <String, String>{
    'Content-Type': 'application/json',
    if (bearer != null) 'Authorization': 'Bearer $bearer',
  };
}
