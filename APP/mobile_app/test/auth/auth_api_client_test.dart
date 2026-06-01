import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:french_vocab_mobile/src/auth/auth_api_client.dart';
import 'package:french_vocab_mobile/src/auth/auth_models.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  group('M03 auth API client', () {
    test('maps server device-limit response to required user-facing copy',
        () async {
      final client = AuthApiClient(
        httpClient: MockClient(
          (_) async => http.Response(
            '{"detail":"Active device limit exceeded"}',
            403,
            headers: {'content-type': 'application/json'},
          ),
        ),
      );

      await expectLater(
        client.login(
          serverBaseUri: Uri.parse('http://192.168.1.5:8765'),
          username: 'marie',
          password: 'Secur3Pass!',
          deviceId: 'device-4',
          deviceName: 'iPhone',
          platform: 'ios',
        ),
        throwsA(
          isA<AuthFailure>()
              .having((error) => error.kind, 'kind',
                  AuthFailureKind.deviceLimitExceeded)
              .having((error) => error.message, 'message',
                  deviceLimitExceededMessage),
        ),
      );
    });

    test('sends login to the mobile auth alias and parses session token',
        () async {
      late Uri requestedUri;
      final client = AuthApiClient(
        httpClient: MockClient(
          (request) async {
            requestedUri = request.url;
            return http.Response(
              '''
              {
                "user_id":"user-1",
                "username":"marie",
                "display_name":"Marie",
                "session_token":"token",
                "expires_at":"2026-06-12T00:00:00+00:00",
                "active_device_count":1,
                "active_device_limit":3
              }
              ''',
              200,
              headers: {'content-type': 'application/json'},
            );
          },
        ),
      );

      final response = await client.login(
        serverBaseUri: Uri.parse('http://192.168.1.5:8765'),
        username: 'marie',
        password: 'Secur3Pass!',
        deviceId: 'device-1',
        deviceName: 'iPhone',
        platform: 'ios',
      );

      expect(requestedUri.path, '/api/mobile/auth/login');
      expect(response.sessionToken, 'token');
      expect(response.activeDeviceLimit, 3);
    });

    test('manual server info retries one transient socket failure', () async {
      var requestCount = 0;
      final client = AuthApiClient(
        httpClient: MockClient(
          (_) async {
            requestCount += 1;
            if (requestCount == 1) {
              throw const SocketException('connection reset');
            }
            return http.Response(
              '''
              {
                "server_name":"French Vocabulary Local Server",
                "version":"0.1.0",
                "host":"0.0.0.0",
                "port":8765,
                "api_base_path":"/api",
                "local_url":"http://localhost:8765",
                "lan_url":"http://192.168.1.5:8765",
                "manual_connection_url":"http://192.168.1.5:8765",
                "allow_mobile_registration":true,
                "bind_warning":null,
                "mdns":{
                  "enabled":false,
                  "status":"disabled",
                  "service_type":"_french_vocab_server._tcp.local.",
                  "service_name":"French Vocabulary Local Server._french_vocab_server._tcp.local.",
                  "lan_ip":null,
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
              ''',
              200,
              headers: {'content-type': 'application/json'},
            );
          },
        ),
      );

      final info = await client.fetchServerInfo(
        Uri.parse('http://192.168.1.5:8765'),
      );

      expect(requestCount, 2);
      expect(info.mobileRegistrationAllowed, isTrue);
    });

    test('persistent socket failures become AuthFailure network errors',
        () async {
      final client = AuthApiClient(
        httpClient: MockClient(
          (_) async => throw const SocketException('connection refused'),
        ),
      );

      await expectLater(
        client.fetchServerInfo(Uri.parse('http://192.168.1.5:8765')),
        throwsA(
          isA<AuthFailure>()
              .having((error) => error.kind, 'kind', AuthFailureKind.network)
              .having((error) => error.message, 'message',
                  contains('connection refused')),
        ),
      );
    });
  });
}
