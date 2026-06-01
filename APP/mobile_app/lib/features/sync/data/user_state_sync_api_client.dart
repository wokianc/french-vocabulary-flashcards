import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:french_vocab_mobile/data/api/mobile_contracts.dart';
import 'package:french_vocab_mobile/data/models/models.dart';
import 'package:http/http.dart' as http;

abstract interface class UserStateSyncApiClient {
  Future<SyncPushResponse> push({
    required Uri serverBaseUri,
    required String sessionToken,
    required SyncPushRequest request,
  });

  Future<SyncPullResponse> pull({
    required Uri serverBaseUri,
    required String sessionToken,
    required DateTime? since,
  });
}

final class HttpUserStateSyncApiClient implements UserStateSyncApiClient {
  const HttpUserStateSyncApiClient({
    required http.Client httpClient,
    Duration timeout = const Duration(seconds: 10),
  })  : _httpClient = httpClient,
        _timeout = timeout;

  final http.Client _httpClient;
  final Duration _timeout;

  @override
  Future<SyncPushResponse> push({
    required Uri serverBaseUri,
    required String sessionToken,
    required SyncPushRequest request,
  }) async {
    final response = await _send(
      () => _httpClient.post(
        _mobileUri(serverBaseUri, '/sync/push'),
        headers: _jsonAuthHeaders(sessionToken),
        body: jsonEncode(request.toJson()),
      ),
    );
    _throwIfNotOk(response);
    try {
      return SyncPushResponse.fromJson(_decodeObject(response.body));
    } on FormatException catch (error) {
      throw SyncApiException(
        SyncApiFailureKind.server,
        'Server returned invalid sync response.',
        cause: error,
      );
    }
  }

  @override
  Future<SyncPullResponse> pull({
    required Uri serverBaseUri,
    required String sessionToken,
    required DateTime? since,
  }) async {
    final uri = _mobileUri(
      serverBaseUri,
      '/sync/pull',
      queryParameters: since == null
          ? null
          : <String, String>{'since': writeDateTime(since)},
    );
    final response = await _send(
      () => _httpClient.get(
        uri,
        headers: _authHeaders(sessionToken),
      ),
    );
    _throwIfNotOk(response);
    try {
      return SyncPullResponse.fromJson(_decodeObject(response.body));
    } on FormatException catch (error) {
      throw SyncApiException(
        SyncApiFailureKind.server,
        'Server returned invalid sync response.',
        cause: error,
      );
    }
  }

  Future<http.Response> _send(Future<http.Response> Function() send) async {
    try {
      return await send().timeout(_timeout);
    } on TimeoutException catch (error) {
      throw SyncApiException(
        SyncApiFailureKind.network,
        'Server did not respond.',
        cause: error,
      );
    } on http.ClientException catch (error) {
      throw SyncApiException(
        SyncApiFailureKind.network,
        error.message,
        cause: error,
      );
    } on SocketException catch (error) {
      throw SyncApiException(
        SyncApiFailureKind.network,
        error.message,
        cause: error,
      );
    } on HttpException catch (error) {
      throw SyncApiException(
        SyncApiFailureKind.network,
        error.message,
        cause: error,
      );
    } on HandshakeException catch (error) {
      throw SyncApiException(
        SyncApiFailureKind.network,
        error.message,
        cause: error,
      );
    } on TlsException catch (error) {
      throw SyncApiException(
        SyncApiFailureKind.network,
        error.message,
        cause: error,
      );
    } on IOException catch (error) {
      throw SyncApiException(
        SyncApiFailureKind.network,
        error.toString(),
        cause: error,
      );
    }
  }

  void _throwIfNotOk(http.Response response) {
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return;
    }
    final detail = _extractDetail(response.body) ?? 'Sync request failed.';
    final kind = switch (response.statusCode) {
      401 => SyncApiFailureKind.sessionExpired,
      403 => SyncApiFailureKind.forbidden,
      >= 500 => SyncApiFailureKind.server,
      _ => SyncApiFailureKind.validation,
    };
    throw SyncApiException(
      kind,
      detail,
      statusCode: response.statusCode,
    );
  }
}

enum SyncApiFailureKind {
  network,
  sessionExpired,
  forbidden,
  validation,
  server,
}

final class SyncApiException implements Exception {
  const SyncApiException(
    this.kind,
    this.message, {
    this.statusCode,
    this.cause,
  });

  final SyncApiFailureKind kind;
  final String message;
  final int? statusCode;
  final Object? cause;

  @override
  String toString() => message;
}

Map<String, String> _authHeaders(String sessionToken) {
  return {'Authorization': 'Bearer $sessionToken'};
}

Map<String, String> _jsonAuthHeaders(String sessionToken) {
  return {
    ..._authHeaders(sessionToken),
    'Content-Type': 'application/json',
  };
}

Uri _mobileUri(
  Uri serverBaseUri,
  String mobilePath, {
  Map<String, String>? queryParameters,
}) {
  final basePath = serverBaseUri.path.endsWith('/')
      ? serverBaseUri.path.substring(0, serverBaseUri.path.length - 1)
      : serverBaseUri.path;
  return serverBaseUri.replace(
    path: '$basePath/api/mobile$mobilePath',
    queryParameters: queryParameters,
    fragment: null,
  );
}

JsonMap _decodeObject(String body) {
  final decoded = jsonDecode(body);
  if (decoded is Map) {
    return {
      for (final entry in decoded.entries)
        if (entry.key is String) entry.key as String: entry.value,
    };
  }
  throw const FormatException('Expected object response from sync API.');
}

String? _extractDetail(String body) {
  try {
    final decoded = _decodeObject(body);
    final detail = decoded['detail'];
    if (detail is String && detail.isNotEmpty) {
      return detail;
    }
  } on FormatException {
    return null;
  }
  return null;
}
