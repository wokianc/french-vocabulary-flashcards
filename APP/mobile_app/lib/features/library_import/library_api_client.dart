import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../../data/api/mobile_contracts.dart';
import '../../data/models/models.dart';
import 'library_import_failures.dart';

final class LibraryBundleDownload {
  const LibraryBundleDownload({
    required this.bytes,
    required this.bundleSha256,
  });

  final Uint8List bytes;
  final String? bundleSha256;
}

final class LibraryBundleFileDownload {
  const LibraryBundleFileDownload({
    required this.file,
    required this.bundleSha256,
    required this.sizeBytes,
  });

  final File file;
  final String? bundleSha256;
  final int sizeBytes;
}

final class LibraryApiClient {
  LibraryApiClient({
    http.Client? httpClient,
    this.timeout = const Duration(seconds: 30),
  })  : _httpClient = httpClient ?? http.Client(),
        _ownsHttpClient = httpClient == null;

  final http.Client _httpClient;
  final bool _ownsHttpClient;
  final Duration timeout;

  Future<LibraryVersionInfo> fetchVersion({
    required Uri serverBaseUri,
    required String sessionToken,
  }) async {
    final response = await _send(
      () => _httpClient.get(
        _mobileUri(serverBaseUri, '/library/version'),
        headers: _headers(sessionToken),
      ),
    );
    _throwForStatus(response);
    return LibraryVersionInfo.fromJson(_decodeJson(response));
  }

  Future<LibraryManifest> fetchManifest({
    required Uri serverBaseUri,
    required String sessionToken,
  }) async {
    final response = await _send(
      () => _httpClient.get(
        _mobileUri(serverBaseUri, '/library/manifest'),
        headers: _headers(sessionToken),
      ),
    );
    _throwForStatus(response);
    return LibraryManifest.fromJson(_decodeJson(response));
  }

  Future<LibraryBundleDownload> downloadBundle({
    required Uri serverBaseUri,
    required String sessionToken,
    String? bundleUrl,
  }) async {
    final uri = bundleUrl == null
        ? _mobileUri(serverBaseUri, '/library/bundle')
        : serverBaseUri.resolve(bundleUrl);
    final response = await _send(
      () => _httpClient.get(uri, headers: _headers(sessionToken)),
    );
    _throwForStatus(response);
    return LibraryBundleDownload(
      bytes: response.bodyBytes,
      bundleSha256: response.headers['x-bundle-sha256'],
    );
  }

  Future<LibraryBundleFileDownload> downloadBundleToFile({
    required Uri serverBaseUri,
    required String sessionToken,
    required File targetFile,
    String? bundleUrl,
    int? maxBytes,
  }) async {
    final uri = bundleUrl == null
        ? _mobileUri(serverBaseUri, '/library/bundle')
        : serverBaseUri.resolve(bundleUrl);
    final request = http.Request('GET', uri)
      ..headers.addAll(_headers(sessionToken));
    final response = await _sendStreamed(request);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      await response.stream.drain<void>();
      _throwForStatusCode(response.statusCode);
    }

    final sizeBytes = await _writeStreamToFile(
      response.stream,
      targetFile,
      maxBytes: maxBytes,
    );

    return LibraryBundleFileDownload(
      file: targetFile,
      bundleSha256: response.headers['x-bundle-sha256'],
      sizeBytes: sizeBytes,
    );
  }

  Future<int> _writeStreamToFile(
    Stream<List<int>> stream,
    File targetFile, {
    int? maxBytes,
  }) async {
    await targetFile.parent.create(recursive: true);
    final partialFile = File('${targetFile.path}.part');
    var sizeBytes = 0;
    IOSink? sink;
    try {
      if (await partialFile.exists()) {
        await partialFile.delete();
      }
      sink = partialFile.openWrite();
      await for (final chunk in stream.timeout(timeout)) {
        sizeBytes += chunk.length;
        if (maxBytes != null && sizeBytes > maxBytes) {
          throw LibraryImportFailure(
            LibraryImportFailureKind.invalidBundle,
            'Library bundle exceeds the configured size limit of $maxBytes bytes.',
          );
        }
        sink.add(chunk);
      }
      await sink.close();
      if (await targetFile.exists()) {
        await targetFile.delete();
      }
      await partialFile.rename(targetFile.path);
      return sizeBytes;
    } on TimeoutException catch (error) {
      await sink?.close();
      await _deletePartialFile(partialFile);
      throw LibraryImportFailure(
        LibraryImportFailureKind.network,
        'Library bundle download timed out: $error',
      );
    } on http.ClientException catch (error) {
      await sink?.close();
      await _deletePartialFile(partialFile);
      throw LibraryImportFailure(
        LibraryImportFailureKind.network,
        'Library bundle download failed: $error',
      );
    } on FileSystemException catch (error) {
      await sink?.close();
      await _deletePartialFile(partialFile);
      throw LibraryImportFailure(
        LibraryImportFailureKind.invalidBundle,
        'Library bundle could not be written to local storage: $error',
      );
    } on SocketException catch (error) {
      await sink?.close();
      await _deletePartialFile(partialFile);
      throw LibraryImportFailure(
        LibraryImportFailureKind.network,
        'Library bundle download failed: ${error.message}',
      );
    } on HttpException catch (error) {
      await sink?.close();
      await _deletePartialFile(partialFile);
      throw LibraryImportFailure(
        LibraryImportFailureKind.network,
        'Library bundle download failed: ${error.message}',
      );
    } on HandshakeException catch (error) {
      await sink?.close();
      await _deletePartialFile(partialFile);
      throw LibraryImportFailure(
        LibraryImportFailureKind.network,
        'Library bundle download failed: ${error.message}',
      );
    } on TlsException catch (error) {
      await sink?.close();
      await _deletePartialFile(partialFile);
      throw LibraryImportFailure(
        LibraryImportFailureKind.network,
        'Library bundle download failed: ${error.message}',
      );
    } on IOException catch (error) {
      await sink?.close();
      await _deletePartialFile(partialFile);
      throw LibraryImportFailure(
        LibraryImportFailureKind.network,
        'Library bundle download failed: $error',
      );
    } on LibraryImportFailure {
      await sink?.close();
      await _deletePartialFile(partialFile);
      rethrow;
    } on Object {
      await sink?.close();
      await _deletePartialFile(partialFile);
      rethrow;
    }
  }

  Future<http.Response> _send(Future<http.Response> Function() request) async {
    try {
      return await request().timeout(timeout);
    } on TimeoutException catch (error) {
      throw LibraryImportFailure(
        LibraryImportFailureKind.network,
        'Library request timed out: $error',
      );
    } on http.ClientException catch (error) {
      throw LibraryImportFailure(
        LibraryImportFailureKind.network,
        'Library request failed: $error',
      );
    } on SocketException catch (error) {
      throw LibraryImportFailure(
        LibraryImportFailureKind.network,
        'Library request failed: ${error.message}',
      );
    } on HttpException catch (error) {
      throw LibraryImportFailure(
        LibraryImportFailureKind.network,
        'Library request failed: ${error.message}',
      );
    } on HandshakeException catch (error) {
      throw LibraryImportFailure(
        LibraryImportFailureKind.network,
        'Library request failed: ${error.message}',
      );
    } on TlsException catch (error) {
      throw LibraryImportFailure(
        LibraryImportFailureKind.network,
        'Library request failed: ${error.message}',
      );
    } on IOException catch (error) {
      throw LibraryImportFailure(
        LibraryImportFailureKind.network,
        'Library request failed: $error',
      );
    }
  }

  Future<http.StreamedResponse> _sendStreamed(http.BaseRequest request) async {
    try {
      return await _httpClient.send(request).timeout(timeout);
    } on TimeoutException catch (error) {
      throw LibraryImportFailure(
        LibraryImportFailureKind.network,
        'Library request timed out: $error',
      );
    } on http.ClientException catch (error) {
      throw LibraryImportFailure(
        LibraryImportFailureKind.network,
        'Library request failed: $error',
      );
    } on SocketException catch (error) {
      throw LibraryImportFailure(
        LibraryImportFailureKind.network,
        'Library request failed: ${error.message}',
      );
    } on HttpException catch (error) {
      throw LibraryImportFailure(
        LibraryImportFailureKind.network,
        'Library request failed: ${error.message}',
      );
    } on HandshakeException catch (error) {
      throw LibraryImportFailure(
        LibraryImportFailureKind.network,
        'Library request failed: ${error.message}',
      );
    } on TlsException catch (error) {
      throw LibraryImportFailure(
        LibraryImportFailureKind.network,
        'Library request failed: ${error.message}',
      );
    } on IOException catch (error) {
      throw LibraryImportFailure(
        LibraryImportFailureKind.network,
        'Library request failed: $error',
      );
    }
  }

  Future<void> _deletePartialFile(File file) async {
    try {
      if (await file.exists()) {
        await file.delete();
      }
    } on FileSystemException {
      // Best effort cleanup; preserve the original failure for the caller.
    }
  }

  void close() {
    if (_ownsHttpClient) {
      _httpClient.close();
    }
  }

  Uri _mobileUri(Uri serverBaseUri, String mobilePath) {
    final basePath = serverBaseUri.path.endsWith('/')
        ? serverBaseUri.path.substring(0, serverBaseUri.path.length - 1)
        : serverBaseUri.path;
    return serverBaseUri.replace(path: '$basePath/api/mobile$mobilePath');
  }

  Map<String, String> _headers(String token) => {
        'Authorization': 'Bearer $token',
        'Accept': 'application/json',
      };

  JsonMap _decodeJson(http.Response response) {
    final Object? decoded;
    try {
      decoded = jsonDecode(utf8.decode(response.bodyBytes));
    } on FormatException {
      throw const LibraryImportFailure(
        LibraryImportFailureKind.server,
        'Server returned invalid library JSON.',
      );
    }
    if (decoded is! Map) {
      throw const LibraryImportFailure(
        LibraryImportFailureKind.server,
        'Server returned a non-object JSON response.',
      );
    }
    return Map<String, Object?>.from(decoded);
  }

  void _throwForStatus(http.Response response) {
    _throwForStatusCode(response.statusCode);
  }

  void _throwForStatusCode(int statusCode) {
    if (statusCode >= 200 && statusCode < 300) {
      return;
    }
    switch (statusCode) {
      case 401:
        throw const LibraryImportFailure(
          LibraryImportFailureKind.unauthorized,
          'Session expired or unauthorized.',
        );
      case 404:
        throw const LibraryImportFailure(
          LibraryImportFailureKind.noActiveLibrary,
          'No active library has been built on the server.',
        );
      default:
        throw LibraryImportFailure(
          LibraryImportFailureKind.server,
          'Library server request failed with HTTP $statusCode.',
        );
    }
  }
}
