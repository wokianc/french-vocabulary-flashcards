import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:french_vocab_mobile/data/db/app_database.dart';
import 'package:french_vocab_mobile/data/models/models.dart';
import 'package:french_vocab_mobile/data/repositories/learning_state_repository.dart';
import 'package:french_vocab_mobile/data/repositories/library_repository.dart';
import 'package:french_vocab_mobile/data/repositories/settings_repository.dart';
import 'package:french_vocab_mobile/features/library_import/library_import.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'library_bundle_fixture.dart';

void main() {
  setUpAll(sqfliteFfiInit);

  test(
    'downloads, imports, seeds initial user state, and stores version',
    () async {
      final harness = await _ServiceHarness.create();
      addTearDown(harness.dispose);
      final fixture = await createSqliteLibraryBundle(
        tempDirectory: harness.temp,
        databaseFactory: databaseFactoryFfi,
      );
      harness.queueVersion(
        version: '20260513T120000Z_a1b2c3d4',
        sha: fixture.sha256Hex,
      );
      harness.queueManifest(
        version: '20260513T120000Z_a1b2c3d4',
        sha: fixture.sha256Hex,
      );
      harness.queueBundle(fixture.bytes, sha: fixture.sha256Hex);

      final result = await harness.service.downloadAndImportLatest(
        serverBaseUri: Uri.parse('http://127.0.0.1:19000'),
        sessionToken: 'token',
        userId: 'user-1',
      );

      expect(result.cardCount, 8);
      expect(
        await harness.settings.getString(currentLibraryVersionSettingKey),
        '20260513T120000Z_a1b2c3d4',
      );
      final chatState = await harness.learning.getCardState(
        userId: 'user-1',
        cardKey: 'chat_fr',
      );
      expect(chatState?.familiarity, 3);
      expect((await harness.library.listCards()).length, 8);
    },
  );

  test('library update preserves familiarity and text overrides', () async {
    final harness = await _ServiceHarness.create();
    addTearDown(harness.dispose);
    final first = await createSqliteLibraryBundle(
      tempDirectory: harness.temp,
      databaseFactory: databaseFactoryFfi,
      version: 'v1',
    );
    harness.queueVersion(version: 'v1', sha: first.sha256Hex);
    harness.queueManifest(version: 'v1', sha: first.sha256Hex);
    harness.queueBundle(first.bytes, sha: first.sha256Hex);
    await harness.service.downloadAndImportLatest(
      serverBaseUri: Uri.parse('http://127.0.0.1:19000'),
      sessionToken: 'token',
      userId: 'user-1',
    );
    await harness.learning.upsertCardState(
      UserCardState(
        userId: 'user-1',
        cardKey: 'chat_fr',
        familiarity: 9,
        isMastered: false,
        isDeletedGlobal: false,
        lastStudiedAt: null,
        updatedAt: DateTime.utc(2026, 5, 13),
        syncStatus: SyncStatus.pending,
      ),
    );
    await harness.learning.upsertTextOverride(
      userId: 'user-1',
      cardKey: 'chat_fr',
      fieldKey: 'zh_translation',
      overrideText: '猫咪',
    );

    final second = await createSqliteLibraryBundle(
      tempDirectory: harness.temp,
      databaseFactory: databaseFactoryFfi,
      version: 'v2',
      cards: const [
        FixtureCard(
          cardKey: 'chat_fr',
          frenchWord: 'chaton',
          includeImage: true,
        ),
      ],
    );
    harness.queueVersion(version: 'v2', sha: second.sha256Hex);
    harness.queueManifest(
      version: 'v2',
      sha: second.sha256Hex,
      cardCount: 1,
      assetCount: 1,
    );
    harness.queueBundle(second.bytes, sha: second.sha256Hex);

    await harness.service.downloadAndImportLatest(
      serverBaseUri: Uri.parse('http://127.0.0.1:19000'),
      sessionToken: 'token',
      userId: 'user-1',
    );

    final chat = await harness.library.getCard('chat_fr');
    final chien = await harness.library.getCard('chien_fr');
    final state = await harness.learning.getCardState(
      userId: 'user-1',
      cardKey: 'chat_fr',
    );
    final override = await harness.learning.getTextOverride(
      userId: 'user-1',
      cardKey: 'chat_fr',
      fieldKey: 'zh_translation',
    );
    expect(chat?.frenchWord, 'chaton');
    expect(chien?.archived, isTrue);
    expect(state?.familiarity, 9);
    expect(override, '猫咪');
  });

  test(
    'ask-before-update setting blocks download until user confirms',
    () async {
      final harness = await _ServiceHarness.create();
      addTearDown(harness.dispose);
      await harness.settings.setBool(
        autoDownloadLibraryUpdatesSettingKey,
        false,
      );
      harness.queueVersion(version: 'v1', sha: 'abc');

      expect(
        () => harness.service.downloadAndImportLatest(
          serverBaseUri: Uri.parse('http://127.0.0.1:19000'),
          sessionToken: 'token',
          userId: 'user-1',
        ),
        throwsA(
          isA<LibraryImportFailure>().having(
            (failure) => failure.kind,
            'kind',
            LibraryImportFailureKind.confirmationRequired,
          ),
        ),
      );
    },
  );

  test('large non-Wi-Fi download requires explicit confirmation', () async {
    final harness = await _ServiceHarness.create();
    addTearDown(harness.dispose);
    harness.queueVersion(version: 'v1', sha: 'abc');
    harness.queueManifest(version: 'v1', sha: 'abc', bundleSizeBytes: 100);

    expect(
      () => harness.service.downloadAndImportLatest(
        serverBaseUri: Uri.parse('http://127.0.0.1:19000'),
        sessionToken: 'token',
        userId: 'user-1',
        network: const NetworkCondition.mobile(),
      ),
      throwsA(
        isA<LibraryImportFailure>().having(
          (failure) => failure.kind,
          'kind',
          LibraryImportFailureKind.largeDownloadConfirmationRequired,
        ),
      ),
    );
  });

  test(
    'same version with missing local checksum still checks for update',
    () async {
      final harness = await _ServiceHarness.create();
      addTearDown(harness.dispose);
      await harness.settings.setString(currentLibraryVersionSettingKey, 'v1');
      harness.queueVersion(version: 'v1', sha: 'remote-sha');

      final check = await harness.service.checkForUpdate(
        serverBaseUri: Uri.parse('http://127.0.0.1:19000'),
        sessionToken: 'token',
      );

      expect(check.hasUpdate, isTrue);
    },
  );
}

final class _ServiceHarness {
  _ServiceHarness._({
    required this.temp,
    required this.database,
    required this.library,
    required this.learning,
    required this.settings,
    required this.service,
    required List<http.Response> responses,
  }) : _responses = responses;

  final Directory temp;
  final AppDatabase database;
  final LibraryRepository library;
  final LearningStateRepository learning;
  final SettingsRepository settings;
  final LibraryImportService service;
  final List<http.Response> _responses;

  static Future<_ServiceHarness> create() async {
    final temp = await Directory.systemTemp.createTemp('m04_service_');
    final database = AppDatabase(
      databaseFactory: databaseFactoryFfi,
      databasePath: '${temp.path}/mobile.sqlite',
    );
    final responses = <http.Response>[];
    final client = MockClient((request) async {
      if (responses.isEmpty) {
        return http.Response('unexpected request ${request.url}', 500);
      }
      return responses.removeAt(0);
    });
    final library = LibraryRepository(database);
    final learning = LearningStateRepository(database);
    final settings = SettingsRepository(database);
    return _ServiceHarness._(
      temp: temp,
      database: database,
      library: library,
      learning: learning,
      settings: settings,
      responses: responses,
      service: LibraryImportService(
        apiClient: LibraryApiClient(httpClient: client),
        bundleReader: LibraryBundleReader(
          databaseFactory: databaseFactoryFfi,
          scratchRoot: Directory('${temp.path}/scratch'),
          assetRoot: Directory('${temp.path}/assets'),
        ),
        libraryRepository: library,
        learningStateRepository: learning,
        settingsRepository: settings,
        downloadPolicy: const LibraryDownloadPolicy(
          largeDownloadThresholdBytes: 64,
        ),
      ),
    );
  }

  void queueVersion({required String version, required String sha}) {
    _responses.add(
      http.Response(
        jsonEncode({
          'has_active_library': true,
          'library_id': 'default',
          'library_version': version,
          'bundle_sha256': sha,
        }),
        200,
        headers: {'content-type': 'application/json'},
      ),
    );
  }

  void queueManifest({
    required String version,
    required String sha,
    int groupCount = 2,
    int cardCount = 8,
    int assetCount = 2,
    int? bundleSizeBytes,
  }) {
    _responses.add(
      http.Response(
        jsonEncode({
          'library_id': 'default',
          'library_name': 'Default French Library',
          'library_version': version,
          'group_count': groupCount,
          'card_count': cardCount,
          'asset_count': assetCount,
          'bundle_url': '/api/mobile/library/bundle',
          'bundle_sha256': sha,
          if (bundleSizeBytes != null) 'bundle_size_bytes': bundleSizeBytes,
        }),
        200,
        headers: {'content-type': 'application/json'},
      ),
    );
  }

  void queueBundle(List<int> bytes, {required String sha}) {
    _responses.add(
      http.Response.bytes(bytes, 200, headers: {'x-bundle-sha256': sha}),
    );
  }

  Future<void> dispose() async {
    await database.close();
    if (await temp.exists()) {
      await temp.delete(recursive: true);
    }
  }
}
