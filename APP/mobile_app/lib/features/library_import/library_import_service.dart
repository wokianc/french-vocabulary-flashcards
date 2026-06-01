import 'dart:io';

import 'package:sqflite_common/sqlite_api.dart';

import '../../data/repositories/learning_state_repository.dart';
import '../../data/repositories/library_repository.dart';
import '../../data/repositories/settings_repository.dart';
import 'library_api_client.dart';
import 'library_bundle_reader.dart';
import 'library_download_policy.dart';
import 'library_import_failures.dart';

const String currentLibraryVersionSettingKey = 'current_library_version';
const String currentLibraryBundleSha256SettingKey =
    'current_library_bundle_sha256';
const String autoDownloadLibraryUpdatesSettingKey =
    'auto_download_library_updates';

final class LibraryImportResult {
  const LibraryImportResult({
    required this.libraryId,
    required this.version,
    required this.bundleSha256,
    required this.cardCount,
  });

  final String libraryId;
  final String version;
  final String bundleSha256;
  final int cardCount;
}

final class LibraryImportService {
  LibraryImportService({
    required LibraryApiClient apiClient,
    LibraryBundleReader? bundleReader,
    required LibraryRepository libraryRepository,
    required LearningStateRepository learningStateRepository,
    required SettingsRepository settingsRepository,
    DatabaseFactory? databaseFactory,
    Directory? scratchDirectory,
    Directory? assetRootDirectory,
    LibraryDownloadPolicy downloadPolicy = const LibraryDownloadPolicy(),
  }) : _apiClient = apiClient,
       _scratchDirectory = scratchDirectory,
       _bundleReader =
           bundleReader ??
           (databaseFactory == null
               ? null
               : LibraryBundleReader(
                   databaseFactory: databaseFactory,
                   scratchRoot: scratchDirectory,
                   assetRoot: assetRootDirectory,
                 )),
       _libraryRepository = libraryRepository,
       _learningStateRepository = learningStateRepository,
       _settingsRepository = settingsRepository,
       _downloadPolicy = downloadPolicy;

  final LibraryApiClient _apiClient;
  final Directory? _scratchDirectory;
  final LibraryBundleReader? _bundleReader;
  final LibraryRepository _libraryRepository;
  final LearningStateRepository _learningStateRepository;
  final SettingsRepository _settingsRepository;
  final LibraryDownloadPolicy _downloadPolicy;

  Future<LibraryUpdateCheck> checkForUpdate({
    required Uri serverBaseUri,
    required String sessionToken,
  }) async {
    final remote = await _apiClient.fetchVersion(
      serverBaseUri: serverBaseUri,
      sessionToken: sessionToken,
    );
    if (!remote.hasActiveLibrary) {
      throw const LibraryImportFailure(
        LibraryImportFailureKind.noActiveLibrary,
        'No active library has been built on the server.',
      );
    }
    final currentVersion = await _settingsRepository.getString(
      currentLibraryVersionSettingKey,
    );
    final currentSha256 = await _settingsRepository.getString(
      currentLibraryBundleSha256SettingKey,
    );
    final sameVersion = currentVersion == remote.libraryVersion;
    final sameBundle =
        remote.bundleSha256 == null ||
        remote.bundleSha256!.isEmpty ||
        currentSha256 == remote.bundleSha256;
    final hasUpdate = !(sameVersion && sameBundle);
    return LibraryUpdateCheck(
      remoteVersion: remote.libraryVersion,
      localVersion: currentVersion,
      hasUpdate: hasUpdate,
      decision: hasUpdate
          ? LibraryUpdateDecision.canDownload
          : LibraryUpdateDecision.upToDate,
    );
  }

  Future<LibraryImportResult> downloadAndImportLatest({
    required Uri serverBaseUri,
    required String sessionToken,
    required String userId,
    NetworkCondition network = const NetworkCondition.wifi(),
    NetworkCondition? networkCondition,
    bool userConfirmedUpdate = false,
    bool userConfirmedLargeDownload = false,
  }) async {
    final effectiveNetwork = networkCondition ?? network;
    final update = await checkForUpdate(
      serverBaseUri: serverBaseUri,
      sessionToken: sessionToken,
    );
    if (!update.hasUpdate) {
      final version = update.localVersion ?? update.remoteVersion ?? '';
      final sha = await _settingsRepository.getString(
        currentLibraryBundleSha256SettingKey,
      );
      return LibraryImportResult(
        libraryId: '',
        version: version,
        bundleSha256: sha ?? '',
        cardCount: 0,
      );
    }

    final autoDownload = await _settingsRepository.getBool(
      autoDownloadLibraryUpdatesSettingKey,
      fallback: true,
    );
    if (!autoDownload && !userConfirmedUpdate) {
      throw const LibraryImportFailure(
        LibraryImportFailureKind.confirmationRequired,
        'Library update requires user confirmation.',
      );
    }

    final manifest = await _apiClient.fetchManifest(
      serverBaseUri: serverBaseUri,
      sessionToken: sessionToken,
    );
    if (_downloadPolicy.requiresLargeDownloadConfirmation(
          manifest: manifest,
          network: effectiveNetwork,
        ) &&
        !userConfirmedLargeDownload) {
      throw const LibraryImportFailure(
        LibraryImportFailureKind.largeDownloadConfirmationRequired,
        'Large library download over non-Wi-Fi requires confirmation.',
      );
    }

    final reader = _bundleReader;
    if (reader == null) {
      throw const LibraryImportFailure(
        LibraryImportFailureKind.invalidBundle,
        'Library import requires a bundle reader.',
      );
    }

    final downloadDirectory =
        _scratchDirectory ??
        await Directory.systemTemp.createTemp('french_vocab_bundle_');
    await downloadDirectory.create(recursive: true);
    final downloadFile = File(
      '${downloadDirectory.path}${Platform.pathSeparator}'
      'library_bundle_${DateTime.now().microsecondsSinceEpoch}.zip',
    );

    late final LibraryBundleReadResult parsed;
    try {
      final download = await _apiClient.downloadBundleToFile(
        serverBaseUri: serverBaseUri,
        sessionToken: sessionToken,
        targetFile: downloadFile,
        bundleUrl: manifest.bundleUrl,
      );
      final expectedSha256 = manifest.bundleSha256 ?? download.bundleSha256;
      parsed = await reader.readBundleFile(
        bundleFile: download.file,
        expectedBundleSha256: expectedSha256,
      );
    } finally {
      if (_scratchDirectory == null) {
        if (await downloadDirectory.exists()) {
          await downloadDirectory.delete(recursive: true);
        }
      } else if (await downloadFile.exists()) {
        await downloadFile.delete();
      }
    }

    await _libraryRepository.importBundle(parsed.bundle);
    await _learningStateRepository.ensureInitialStatesForLibrary(
      userId: userId,
      libraryId: parsed.bundle.library.id,
    );
    await _settingsRepository.setString(
      currentLibraryVersionSettingKey,
      parsed.bundle.library.version,
    );
    await _settingsRepository.setString(
      currentLibraryBundleSha256SettingKey,
      parsed.bundleSha256,
    );
    return LibraryImportResult(
      libraryId: parsed.bundle.library.id,
      version: parsed.bundle.library.version,
      bundleSha256: parsed.bundleSha256,
      cardCount: parsed.bundle.cards.length,
    );
  }
}
