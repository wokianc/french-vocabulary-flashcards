import 'package:flutter_test/flutter_test.dart';
import 'package:french_vocab_mobile/data/api/mobile_contracts.dart';

void main() {
  group('mobile API contracts', () {
    test('auth token response parses current server fields', () {
      final response = AuthTokenResponse.fromJson({
        'user_id': 'user-1',
        'username': 'marie',
        'display_name': 'Marie',
        'session_token': 'token',
        'expires_at': '2026-06-11T12:00:00+00:00',
        'active_device_count': 1,
        'active_device_limit': 3,
      });

      expect(response.userId, 'user-1');
      expect(response.activeDeviceLimit, 3);
      expect(response.toJson(), containsPair('session_token', 'token'));
    });

    test('library manifest accepts version and library_version aliases', () {
      final sha256 = List.filled(64, 'b').join();
      final manifest = LibraryManifestResponse.fromJson({
        'library_id': 'default',
        'library_name': 'Default French Library',
        'version': '20260512T120000Z_ab12cd',
        'library_version': '20260512T120000Z_ab12cd',
        'created_at': '2026-05-12T12:00:00+00:00',
        'group_count': 2,
        'card_count': 8,
        'asset_count': 3,
        'bundle_size_bytes': 1024,
        'bundle_sha256': sha256,
        'bundle_url': '/api/mobile/library/bundle',
        'format_version': 'w12.content-sqlite.v1',
        'content_database': 'content.sqlite',
      });

      expect(manifest.version, '20260512T120000Z_ab12cd');
      expect(manifest.bundleUrl, '/api/mobile/library/bundle');
      expect(
          manifest.toJson(), containsPair('library_version', manifest.version));
    });

    test('library manifest accepts active-server fallback fields', () {
      final manifest = LibraryManifestResponse.fromJson({
        'library_id': 'default',
        'library_name': 'Default French Library',
        'version': '2026-05-12T120000Z_ab12cd',
        'library_version': '2026-05-12T120000Z_ab12cd',
        'generated_at': '2026-05-12T12:00:00+00:00',
        'group_count': 1,
        'card_count': 1,
        'asset_count': 1,
        'bundle_sha256': 'bundle-sha-123',
        'bundle_url': '/api/mobile/library/bundle',
        'format_version': 'w12.content-sqlite.v1',
      });

      expect(manifest.bundleSizeBytes, 0);
      expect(manifest.contentDatabase, 'content.sqlite');
      expect(manifest.createdAt, DateTime.utc(2026, 5, 12, 12));
    });

    test('sync push request serializes only wire contract fields', () {
      final request = SyncPushRequest(
        deviceId: 'iphone-1',
        lastSyncAt: DateTime.utc(2026, 5, 12, 9),
        changes: SyncChanges(
          userCardState: [
            UserCardStateChange(
              cardKey: 'chat_fr',
              familiarity: 8,
              isMastered: false,
              isDeletedGlobal: false,
              updatedAt: DateTime.utc(2026, 5, 12, 10),
            ),
          ],
        ),
      );

      final json = request.toJson();

      expect(json, containsPair('device_id', 'iphone-1'));
      expect(json['changes'], isA<Map<String, Object?>>());
      expect(
        (json['changes']! as Map<String, Object?>)['user_card_state'],
        isA<List<Object?>>(),
      );
    });

    test('sync responses parse rejection aliases and pulled changes', () {
      final response = SyncFullResponse.fromJson({
        'push': {
          'accepted_count': 0,
          'rejected_count': 1,
          'ignored_count': 0,
          'server_time': '2026-05-12T10:01:00+00:00',
          'session_expires_at': '2026-06-11T10:01:00+00:00',
          'rejections': [
            {
              'entity_type': 'user_card_state',
              'entity_key': 'chat_fr',
              'reason': 'stale_update',
            },
          ],
        },
        'pull': {
          'server_time': '2026-05-12T10:01:00+00:00',
          'session_expires_at': '2026-06-11T10:01:00+00:00',
          'changes': {
            'user_card_state': [
              {
                'card_key': 'chat_fr',
                'familiarity': 9,
                'updated_at': '2026-05-12T10:00:00+00:00',
              },
            ],
          },
        },
      });

      expect(response.push.rejections.single.reason, 'stale_update');
      expect(response.pull.changes.userCardState.single.familiarity, 9);
    });
  });
}
