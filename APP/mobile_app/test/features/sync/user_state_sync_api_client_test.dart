import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:french_vocab_mobile/data/api/mobile_contracts.dart';
import 'package:french_vocab_mobile/features/sync/data/user_state_sync_api_client.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  group('HttpUserStateSyncApiClient', () {
    test('maps socket failures to network sync errors', () async {
      final client = HttpUserStateSyncApiClient(
        httpClient: MockClient(
          (_) async => throw const SocketException('connection reset'),
        ),
      );

      await expectLater(
        client.pull(
          serverBaseUri: Uri.parse('http://127.0.0.1:8765'),
          sessionToken: 'session-token',
          since: null,
        ),
        throwsA(
          isA<SyncApiException>().having(
            (error) => error.kind,
            'kind',
            SyncApiFailureKind.network,
          ),
        ),
      );
    });

    test('maps malformed success JSON to server sync errors', () async {
      final client = HttpUserStateSyncApiClient(
        httpClient: MockClient((_) async => http.Response('not-json', 200)),
      );

      await expectLater(
        client.pull(
          serverBaseUri: Uri.parse('http://127.0.0.1:8765'),
          sessionToken: 'session-token',
          since: null,
        ),
        throwsA(
          isA<SyncApiException>()
              .having(
                (error) => error.kind,
                'kind',
                SyncApiFailureKind.server,
              )
              .having(
                (error) => error.message,
                'message',
                contains('invalid sync response'),
              ),
        ),
      );
    });

    test('maps unauthorized responses to session-expired sync errors',
        () async {
      final client = HttpUserStateSyncApiClient(
        httpClient: MockClient(
          (_) async => http.Response('{"detail":"expired"}', 401),
        ),
      );

      await expectLater(
        client.push(
          serverBaseUri: Uri.parse('http://127.0.0.1:8765'),
          sessionToken: 'session-token',
          request: const SyncPushRequest(
            deviceId: 'device-1',
            lastSyncAt: null,
            changes: SyncChanges(),
          ),
        ),
        throwsA(
          isA<SyncApiException>()
              .having(
                (error) => error.kind,
                'kind',
                SyncApiFailureKind.sessionExpired,
              )
              .having((error) => error.statusCode, 'statusCode', 401),
        ),
      );
    });
  });
}
