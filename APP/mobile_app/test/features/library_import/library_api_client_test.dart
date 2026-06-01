import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:french_vocab_mobile/features/library_import/library_api_client.dart';
import 'package:french_vocab_mobile/features/library_import/library_import_failures.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('streams bundle downloads into the requested file', () async {
    final temp = await Directory.systemTemp.createTemp('library_api_client_');
    addTearDown(() async {
      if (await temp.exists()) {
        await temp.delete(recursive: true);
      }
    });
    final target = File('${temp.path}${Platform.pathSeparator}bundle.zip');
    final httpClient = _StreamingBundleClient();
    final apiClient = LibraryApiClient(httpClient: httpClient);

    final download = await apiClient.downloadBundleToFile(
      serverBaseUri: Uri.parse('http://127.0.0.1:8765'),
      sessionToken: 'session-token',
      targetFile: target,
    );

    expect(download.file.path, target.path);
    expect(download.bundleSha256, 'sha-from-server');
    expect(download.sizeBytes, 'chunk-one-chunk-two'.length);
    expect(await target.readAsString(), 'chunk-one-chunk-two');
    expect(httpClient.requestedAuthorization, 'Bearer session-token');
  });

  test('does not close an injected HTTP client it does not own', () {
    final httpClient = _CloseTrackingClient();
    final apiClient = LibraryApiClient(httpClient: httpClient);

    apiClient.close();

    expect(httpClient.closed, isFalse);
  });

  test('maps socket failures to library network failures', () async {
    final apiClient = LibraryApiClient(
      httpClient: MockClient(
        (_) async => throw const SocketException('connection reset'),
      ),
    );

    await expectLater(
      apiClient.fetchVersion(
        serverBaseUri: Uri.parse('http://127.0.0.1:8765'),
        sessionToken: 'session-token',
      ),
      throwsA(
        isA<LibraryImportFailure>().having(
          (failure) => failure.kind,
          'kind',
          LibraryImportFailureKind.network,
        ),
      ),
    );
  });

  test('maps malformed JSON responses to library server failures', () async {
    final apiClient = LibraryApiClient(
      httpClient: MockClient((_) async => http.Response('not-json', 200)),
    );

    await expectLater(
      apiClient.fetchManifest(
        serverBaseUri: Uri.parse('http://127.0.0.1:8765'),
        sessionToken: 'session-token',
      ),
      throwsA(
        isA<LibraryImportFailure>()
            .having(
              (failure) => failure.kind,
              'kind',
              LibraryImportFailureKind.server,
            )
            .having(
              (failure) => failure.message,
              'message',
              contains('invalid library JSON'),
            ),
      ),
    );
  });

  test('cleans partial bundle files after stream network failures', () async {
    final temp = await Directory.systemTemp.createTemp('library_api_client_');
    addTearDown(() async {
      if (await temp.exists()) {
        await temp.delete(recursive: true);
      }
    });
    final target = File('${temp.path}${Platform.pathSeparator}bundle.zip');
    final apiClient = LibraryApiClient(httpClient: _FailingStreamClient());

    await expectLater(
      apiClient.downloadBundleToFile(
        serverBaseUri: Uri.parse('http://127.0.0.1:8765'),
        sessionToken: 'session-token',
        targetFile: target,
      ),
      throwsA(
        isA<LibraryImportFailure>().having(
          (failure) => failure.kind,
          'kind',
          LibraryImportFailureKind.network,
        ),
      ),
    );
    expect(await target.exists(), isFalse);
    expect(await File('${target.path}.part').exists(), isFalse);
  });
}

final class _CloseTrackingClient extends http.BaseClient {
  bool closed = false;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    return http.StreamedResponse(Stream<List<int>>.value(const <int>[]), 500);
  }

  @override
  void close() {
    closed = true;
    super.close();
  }
}

final class _StreamingBundleClient extends http.BaseClient {
  String? requestedAuthorization;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    requestedAuthorization = request.headers['Authorization'];
    return http.StreamedResponse(
      Stream<List<int>>.fromIterable(<List<int>>[
        utf8.encode('chunk-one-'),
        utf8.encode('chunk-two'),
      ]),
      200,
      headers: const <String, String>{'x-bundle-sha256': 'sha-from-server'},
    );
  }
}

final class _FailingStreamClient extends http.BaseClient {
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    return http.StreamedResponse(_failingBundleStream(), 200);
  }
}

Stream<List<int>> _failingBundleStream() async* {
  yield utf8.encode('partial-bytes');
  throw const SocketException('connection reset');
}
