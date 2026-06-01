import 'package:flutter_test/flutter_test.dart';
import 'package:french_vocab_mobile/src/auth/auth_models.dart';
import 'package:french_vocab_mobile/src/auth/session_store.dart';

import '../fakes/in_memory_key_value_store.dart';

void main() {
  group('M03 session storage', () {
    test('securely persists token and device session metadata', () async {
      final store = InMemoryKeyValueStore();
      final sessionStore = SessionStore(store);
      final session = StoredSession(
        userId: 'user-1',
        username: 'marie',
        displayName: 'Marie',
        sessionToken: 'opaque-token',
        expiresAt: DateTime.utc(2026, 6, 12),
        deviceId: 'device-1',
        deviceName: 'iPhone',
        platform: 'ios',
        activeDeviceCount: 1,
        activeDeviceLimit: 3,
      );

      await sessionStore.saveSession(session);
      final restored = await sessionStore.readSession();

      expect(restored?.sessionToken, 'opaque-token');
      expect(restored?.deviceId, 'device-1');
      expect(restored?.activeDeviceLimit, 3);
    });

    test('marks local content locked after stored expiry passes', () {
      final session = StoredSession(
        userId: 'user-1',
        username: 'marie',
        displayName: 'Marie',
        sessionToken: 'opaque-token',
        expiresAt: DateTime.utc(2026, 6, 12),
        deviceId: 'device-1',
        deviceName: 'iPhone',
        platform: 'ios',
        activeDeviceCount: 1,
        activeDeviceLimit: 3,
      );

      expect(session.isExpired(DateTime.utc(2026, 6, 11)), isFalse);
      expect(session.isExpired(DateTime.utc(2026, 6, 12)), isTrue);
    });

    test('device identity survives logout/session clearing', () async {
      final store = InMemoryKeyValueStore();
      final deviceStore = DeviceIdentityStore(store);
      final first = await deviceStore.readOrCreate();

      await SessionStore(store).clearSession();
      final second = await deviceStore.readOrCreate();

      expect(second.deviceId, first.deviceId);
      expect(second.platform, isNotEmpty);
    });
  });
}
