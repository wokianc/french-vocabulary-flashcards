import 'dart:convert';
import 'dart:io';
import 'dart:math';

import '../storage/key_value_stores.dart';
import 'auth_models.dart';

class SessionStore {
  const SessionStore(this._store);

  static const _sessionKey = 'french_vocab.session.v1';

  final KeyValueStore _store;

  Future<StoredSession?> readSession() async {
    final encoded = await _store.read(_sessionKey);
    if (encoded == null || encoded.isEmpty) {
      return null;
    }
    final decoded = jsonDecode(encoded);
    if (decoded is! Map<String, Object?>) {
      await clearSession();
      return null;
    }
    return StoredSession.fromJson(decoded);
  }

  Future<void> saveSession(StoredSession session) {
    return _store.write(_sessionKey, jsonEncode(session.toJson()));
  }

  Future<void> clearSession() {
    return _store.delete(_sessionKey);
  }
}

class ServerSettingsStore {
  const ServerSettingsStore(this._store);

  static const _lastServerUrlKey = 'french_vocab.last_server_url.v1';

  final KeyValueStore _store;

  Future<Uri?> readLastServerUri() async {
    final value = await _store.read(_lastServerUrlKey);
    if (value == null || value.isEmpty) {
      return null;
    }
    return Uri.tryParse(value);
  }

  Future<void> saveLastServerUri(Uri uri) {
    return _store.write(_lastServerUrlKey, uri.toString());
  }

  Future<void> clearLastServerUri() {
    return _store.delete(_lastServerUrlKey);
  }
}

class DeviceIdentity {
  const DeviceIdentity({
    required this.deviceId,
    required this.deviceName,
    required this.platform,
  });

  final String deviceId;
  final String deviceName;
  final String platform;

  Map<String, Object?> toJson() {
    return {
      'device_id': deviceId,
      'device_name': deviceName,
      'platform': platform,
    };
  }

  factory DeviceIdentity.fromJson(Map<String, Object?> json) {
    final deviceId = json['device_id'];
    final deviceName = json['device_name'];
    final platform = json['platform'];
    if (deviceId is! String || deviceId.isEmpty) {
      throw const FormatException('Missing device_id');
    }
    if (deviceName is! String || deviceName.isEmpty) {
      throw const FormatException('Missing device_name');
    }
    if (platform is! String || platform.isEmpty) {
      throw const FormatException('Missing platform');
    }
    return DeviceIdentity(
      deviceId: deviceId,
      deviceName: deviceName,
      platform: platform,
    );
  }
}

class DeviceIdentityStore {
  const DeviceIdentityStore(this._store);

  static const _deviceIdentityKey = 'french_vocab.device_identity.v1';

  final KeyValueStore _store;

  Future<DeviceIdentity> readOrCreate() async {
    final stored = await _store.read(_deviceIdentityKey);
    if (stored != null && stored.isNotEmpty) {
      try {
        final decoded = jsonDecode(stored);
        if (decoded is Map<String, Object?>) {
          return DeviceIdentity.fromJson(decoded);
        }
      } on FormatException {
        await _store.delete(_deviceIdentityKey);
      }
    }

    final identity = DeviceIdentity(
      deviceId: _generateDeviceId(),
      deviceName: _defaultDeviceName(),
      platform: _platformName(),
    );
    await _store.write(_deviceIdentityKey, jsonEncode(identity.toJson()));
    return identity;
  }

  String _generateDeviceId() {
    final random = Random.secure();
    final bytes = List<int>.generate(18, (_) => random.nextInt(256));
    return 'mobile-${base64UrlEncode(bytes).replaceAll('=', '')}';
  }

  String _defaultDeviceName() {
    final platform = _platformName();
    return switch (platform) {
      'ios' => 'iPhone',
      'android' => 'Android Phone',
      _ => 'Mobile Device',
    };
  }

  String _platformName() {
    if (Platform.isIOS) {
      return 'ios';
    }
    if (Platform.isAndroid) {
      return 'android';
    }
    return Platform.operatingSystem;
  }
}
