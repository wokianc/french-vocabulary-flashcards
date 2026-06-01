import 'dart:convert';

const deviceLimitExceededMessage =
    'This account already has 3 active devices. Log out from another device or remove one in the server admin console.';

enum AuthFailureKind {
  invalidCredentials,
  registrationDisabled,
  deviceLimitExceeded,
  unauthorized,
  network,
  server,
  validation,
}

class AuthFailure implements Exception {
  const AuthFailure(this.kind, this.message, {this.statusCode});

  final AuthFailureKind kind;
  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

class AuthTokenResponse {
  const AuthTokenResponse({
    required this.userId,
    required this.username,
    required this.displayName,
    required this.sessionToken,
    required this.expiresAt,
    required this.activeDeviceCount,
    required this.activeDeviceLimit,
  });

  final String userId;
  final String username;
  final String displayName;
  final String sessionToken;
  final DateTime expiresAt;
  final int activeDeviceCount;
  final int activeDeviceLimit;

  factory AuthTokenResponse.fromJson(Map<String, Object?> json) {
    return AuthTokenResponse(
      userId: _requiredString(json, 'user_id'),
      username: _requiredString(json, 'username'),
      displayName: _requiredString(json, 'display_name'),
      sessionToken: _requiredString(json, 'session_token'),
      expiresAt: DateTime.parse(_requiredString(json, 'expires_at')),
      activeDeviceCount: _requiredInt(json, 'active_device_count'),
      activeDeviceLimit: _requiredInt(json, 'active_device_limit'),
    );
  }
}

class SessionResponse {
  const SessionResponse({
    required this.userId,
    required this.username,
    required this.displayName,
    required this.deviceId,
    required this.deviceName,
    required this.platform,
    required this.expiresAt,
    required this.activeDeviceCount,
    required this.activeDeviceLimit,
    required this.isActive,
  });

  final String userId;
  final String username;
  final String displayName;
  final String deviceId;
  final String deviceName;
  final String platform;
  final DateTime expiresAt;
  final int activeDeviceCount;
  final int activeDeviceLimit;
  final bool isActive;

  factory SessionResponse.fromJson(Map<String, Object?> json) {
    return SessionResponse(
      userId: _requiredString(json, 'user_id'),
      username: _requiredString(json, 'username'),
      displayName: _requiredString(json, 'display_name'),
      deviceId: _requiredString(json, 'device_id'),
      deviceName: _requiredString(json, 'device_name'),
      platform: _requiredString(json, 'platform'),
      expiresAt: DateTime.parse(_requiredString(json, 'expires_at')),
      activeDeviceCount: _requiredInt(json, 'active_device_count'),
      activeDeviceLimit: _requiredInt(json, 'active_device_limit'),
      isActive: _requiredBool(json, 'is_active'),
    );
  }
}

class StoredSession {
  const StoredSession({
    required this.userId,
    required this.username,
    required this.displayName,
    required this.sessionToken,
    required this.expiresAt,
    required this.deviceId,
    required this.deviceName,
    required this.platform,
    required this.activeDeviceCount,
    required this.activeDeviceLimit,
  });

  final String userId;
  final String username;
  final String displayName;
  final String sessionToken;
  final DateTime expiresAt;
  final String deviceId;
  final String deviceName;
  final String platform;
  final int activeDeviceCount;
  final int activeDeviceLimit;

  bool isExpired(DateTime now) => !expiresAt.isAfter(now.toUtc());

  StoredSession copyWith({
    String? sessionToken,
    DateTime? expiresAt,
    int? activeDeviceCount,
    int? activeDeviceLimit,
  }) {
    return StoredSession(
      userId: userId,
      username: username,
      displayName: displayName,
      sessionToken: sessionToken ?? this.sessionToken,
      expiresAt: expiresAt ?? this.expiresAt,
      deviceId: deviceId,
      deviceName: deviceName,
      platform: platform,
      activeDeviceCount: activeDeviceCount ?? this.activeDeviceCount,
      activeDeviceLimit: activeDeviceLimit ?? this.activeDeviceLimit,
    );
  }

  Map<String, Object?> toJson() {
    return {
      'user_id': userId,
      'username': username,
      'display_name': displayName,
      'session_token': sessionToken,
      'expires_at': expiresAt.toUtc().toIso8601String(),
      'device_id': deviceId,
      'device_name': deviceName,
      'platform': platform,
      'active_device_count': activeDeviceCount,
      'active_device_limit': activeDeviceLimit,
    };
  }

  factory StoredSession.fromJson(Map<String, Object?> json) {
    return StoredSession(
      userId: _requiredString(json, 'user_id'),
      username: _requiredString(json, 'username'),
      displayName: _requiredString(json, 'display_name'),
      sessionToken: _requiredString(json, 'session_token'),
      expiresAt: DateTime.parse(_requiredString(json, 'expires_at')).toUtc(),
      deviceId: _requiredString(json, 'device_id'),
      deviceName: _requiredString(json, 'device_name'),
      platform: _requiredString(json, 'platform'),
      activeDeviceCount: _requiredInt(json, 'active_device_count'),
      activeDeviceLimit: _requiredInt(json, 'active_device_limit'),
    );
  }

  factory StoredSession.fromTokenResponse({
    required AuthTokenResponse response,
    required String deviceId,
    required String deviceName,
    required String platform,
  }) {
    return StoredSession(
      userId: response.userId,
      username: response.username,
      displayName: response.displayName,
      sessionToken: response.sessionToken,
      expiresAt: response.expiresAt.toUtc(),
      deviceId: deviceId,
      deviceName: deviceName,
      platform: platform,
      activeDeviceCount: response.activeDeviceCount,
      activeDeviceLimit: response.activeDeviceLimit,
    );
  }
}

Map<String, Object?> decodeObject(String body) {
  final decoded = jsonDecode(body);
  if (decoded is! Map<String, Object?>) {
    throw const AuthFailure(
      AuthFailureKind.server,
      'Server returned an invalid response.',
    );
  }
  return decoded;
}

String _requiredString(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is String && value.isNotEmpty) {
    return value;
  }
  throw AuthFailure(AuthFailureKind.server, 'Missing field: $key');
}

int _requiredInt(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is int) {
    return value;
  }
  throw AuthFailure(AuthFailureKind.server, 'Missing field: $key');
}

bool _requiredBool(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is bool) {
    return value;
  }
  throw AuthFailure(AuthFailureKind.server, 'Missing field: $key');
}
