import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../discovery/server_models.dart';
import 'auth_models.dart';

class AuthApiClient {
  const AuthApiClient({
    required http.Client httpClient,
    Duration timeout = const Duration(seconds: 8),
  })  : _httpClient = httpClient,
        _timeout = timeout;

  final http.Client _httpClient;
  final Duration _timeout;

  Future<ServerInfo> fetchServerInfo(Uri serverBaseUri) async {
    final response = await _send(
      () => _httpClient.get(_mobileUri(serverBaseUri, '/server/info')),
      retryTransient: true,
    );
    if (response.statusCode != 200) {
      throw _failureFromResponse(response, AuthFailureKind.server);
    }
    return ServerInfo.fromJson(decodeObject(response.body));
  }

  Future<AuthTokenResponse> login({
    required Uri serverBaseUri,
    required String username,
    required String password,
    required String deviceId,
    required String deviceName,
    required String platform,
  }) async {
    final response = await _postJson(
      serverBaseUri,
      '/auth/login',
      {
        'username': username,
        'password': password,
        'device_id': deviceId,
        'device_name': deviceName,
        'platform': platform,
      },
    );
    if (response.statusCode != 200) {
      throw _failureFromResponse(response, AuthFailureKind.invalidCredentials);
    }
    return AuthTokenResponse.fromJson(decodeObject(response.body));
  }

  Future<AuthTokenResponse> register({
    required Uri serverBaseUri,
    required String username,
    required String displayName,
    required String password,
    required String deviceId,
    required String deviceName,
    required String platform,
  }) async {
    final response = await _postJson(
      serverBaseUri,
      '/auth/register',
      {
        'username': username,
        'display_name': displayName.isEmpty ? null : displayName,
        'password': password,
        'device_id': deviceId,
        'device_name': deviceName,
        'platform': platform,
      },
    );
    if (response.statusCode != 201) {
      throw _failureFromResponse(response, AuthFailureKind.validation);
    }
    return AuthTokenResponse.fromJson(decodeObject(response.body));
  }

  Future<SessionResponse> refreshSession({
    required Uri serverBaseUri,
    required String sessionToken,
  }) async {
    final response = await _send(
      () => _httpClient.post(
        _mobileUri(serverBaseUri, '/auth/refresh'),
        headers: _authHeaders(sessionToken),
      ),
    );
    if (response.statusCode != 200) {
      throw _failureFromResponse(response, AuthFailureKind.unauthorized);
    }
    return SessionResponse.fromJson(decodeObject(response.body));
  }

  Future<SessionResponse> getSession({
    required Uri serverBaseUri,
    required String sessionToken,
  }) async {
    final response = await _send(
      () => _httpClient.get(
        _mobileUri(serverBaseUri, '/auth/session'),
        headers: _authHeaders(sessionToken),
      ),
    );
    if (response.statusCode != 200) {
      throw _failureFromResponse(response, AuthFailureKind.unauthorized);
    }
    return SessionResponse.fromJson(decodeObject(response.body));
  }

  Future<void> logout({
    required Uri serverBaseUri,
    required String sessionToken,
  }) async {
    final response = await _send(
      () => _httpClient.post(
        _mobileUri(serverBaseUri, '/auth/logout'),
        headers: _authHeaders(sessionToken),
      ),
    );
    if (response.statusCode != 204 && response.statusCode != 401) {
      throw _failureFromResponse(response, AuthFailureKind.server);
    }
  }

  Future<http.Response> _postJson(
    Uri serverBaseUri,
    String path,
    Map<String, Object?> body,
  ) {
    return _send(
      () => _httpClient.post(
        _mobileUri(serverBaseUri, path),
        headers: const {'Content-Type': 'application/json'},
        body: jsonEncode(body),
      ),
    );
  }

  Future<http.Response> _send(
    Future<http.Response> Function() send, {
    bool retryTransient = false,
  }) async {
    var attempts = 0;
    while (true) {
      attempts += 1;
      try {
        final pending = send();
        unawaited(
          pending.then<void>(
            (_) {},
            onError: (Object _, StackTrace __) {},
          ),
        );
        return await pending.timeout(_timeout);
      } on TimeoutException {
        if (retryTransient && attempts == 1) {
          await Future<void>.delayed(const Duration(milliseconds: 300));
          continue;
        }
        throw const AuthFailure(
          AuthFailureKind.network,
          'Server did not respond.',
          statusCode: null,
        );
      } on SocketException catch (error) {
        if (retryTransient && attempts == 1) {
          await Future<void>.delayed(const Duration(milliseconds: 300));
          continue;
        }
        throw AuthFailure(AuthFailureKind.network, error.message);
      } on http.ClientException catch (error) {
        if (retryTransient && attempts == 1) {
          await Future<void>.delayed(const Duration(milliseconds: 300));
          continue;
        }
        throw AuthFailure(AuthFailureKind.network, error.message);
      } on HttpException catch (error) {
        if (retryTransient && attempts == 1) {
          await Future<void>.delayed(const Duration(milliseconds: 300));
          continue;
        }
        throw AuthFailure(AuthFailureKind.network, error.message);
      } on HandshakeException catch (error) {
        throw AuthFailure(AuthFailureKind.network, error.message);
      } on TlsException catch (error) {
        throw AuthFailure(AuthFailureKind.network, error.message);
      } on IOException catch (error) {
        throw AuthFailure(AuthFailureKind.network, error.toString());
      }
    }
  }

  Map<String, String> _authHeaders(String sessionToken) {
    return {'Authorization': 'Bearer $sessionToken'};
  }

  AuthFailure _failureFromResponse(
    http.Response response,
    AuthFailureKind defaultKind,
  ) {
    final detail = _extractDetail(response.body);
    if (response.statusCode == 403 &&
        detail == 'Active device limit exceeded') {
      return const AuthFailure(
        AuthFailureKind.deviceLimitExceeded,
        deviceLimitExceededMessage,
        statusCode: 403,
      );
    }
    if (response.statusCode == 403 &&
        detail == 'Mobile registration is disabled') {
      return const AuthFailure(
        AuthFailureKind.registrationDisabled,
        'Mobile registration is disabled on this server.',
        statusCode: 403,
      );
    }
    if (response.statusCode == 401) {
      return AuthFailure(
        defaultKind == AuthFailureKind.invalidCredentials
            ? AuthFailureKind.invalidCredentials
            : AuthFailureKind.unauthorized,
        defaultKind == AuthFailureKind.invalidCredentials
            ? 'Invalid username or password.'
            : 'Session expired. Login required.',
        statusCode: response.statusCode,
      );
    }
    if (response.statusCode == 422) {
      return AuthFailure(
        AuthFailureKind.validation,
        'Check username, password, and server URL.',
        statusCode: response.statusCode,
      );
    }
    return AuthFailure(
      defaultKind,
      detail ?? 'Server request failed.',
      statusCode: response.statusCode,
    );
  }

  String? _extractDetail(String body) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, Object?>) {
        final detail = decoded['detail'];
        if (detail is String && detail.isNotEmpty) {
          return detail;
        }
      }
    } on FormatException {
      return null;
    }
    return null;
  }
}

Uri _mobileUri(Uri serverBaseUri, String mobilePath) {
  final basePath = serverBaseUri.path.endsWith('/')
      ? serverBaseUri.path.substring(0, serverBaseUri.path.length - 1)
      : serverBaseUri.path;
  final path = '$basePath/api/mobile$mobilePath';
  return serverBaseUri.replace(path: path, query: null, fragment: null);
}
