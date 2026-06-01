import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as path;
import 'package:sqflite_common/sqlite_api.dart';

import '../../data/api/mobile_contracts.dart';
import '../../data/models/models.dart' as model;
import 'library_import_failures.dart';

const String defaultContentDatabaseName = 'content.sqlite';
const String defaultManifestName = 'manifest.json';
const int defaultMaxLibraryBundleBytes = 512 * 1024 * 1024;
const int defaultMaxLibraryBundleArchiveEntries = 5000;
const int defaultMaxLibraryBundleUncompressedBytes = 1024 * 1024 * 1024;

final class LibraryBundleReadResult {
  const LibraryBundleReadResult({
    required this.bundle,
    required this.bundleSha256,
    required this.manifest,
  });

  final model.LocalLibraryBundle bundle;
  final String bundleSha256;
  final LibraryManifest manifest;
}

final class LibraryBundleReader {
  LibraryBundleReader({
    required DatabaseFactory databaseFactory,
    Directory? scratchRoot,
    Directory? assetRoot,
    int maxBundleBytes = defaultMaxLibraryBundleBytes,
    int maxArchiveEntries = defaultMaxLibraryBundleArchiveEntries,
    int maxUncompressedBytes = defaultMaxLibraryBundleUncompressedBytes,
  }) : _databaseFactory = databaseFactory,
       _scratchRoot = scratchRoot,
       _assetRoot = assetRoot,
       _maxBundleBytes = maxBundleBytes,
       _maxArchiveEntries = maxArchiveEntries,
       _maxUncompressedBytes = maxUncompressedBytes;

  final DatabaseFactory _databaseFactory;
  final Directory? _scratchRoot;
  final Directory? _assetRoot;
  final int _maxBundleBytes;
  final int _maxArchiveEntries;
  final int _maxUncompressedBytes;

  Future<LibraryBundleReadResult> read({
    required Uint8List bundleBytes,
    String? expectedBundleSha256,
  }) {
    return readBundle(
      bundleBytes: bundleBytes,
      expectedBundleSha256: expectedBundleSha256,
    );
  }

  Future<LibraryBundleReadResult> readBundleFile({
    required File bundleFile,
    Directory? scratchDirectory,
    Directory? assetRootDirectory,
    String? expectedBundleSha256,
  }) async {
    final sizeBytes = await bundleFile.length();
    if (sizeBytes > _maxBundleBytes) {
      throw LibraryImportFailure(
        LibraryImportFailureKind.invalidBundle,
        'Library bundle exceeds the configured size limit of $_maxBundleBytes bytes.',
      );
    }
    return readBundle(
      bundleBytes: await bundleFile.readAsBytes(),
      scratchDirectory: scratchDirectory,
      assetRootDirectory: assetRootDirectory,
      expectedBundleSha256: expectedBundleSha256,
    );
  }

  Future<LibraryBundleReadResult> readBundle({
    required Uint8List bundleBytes,
    Directory? scratchDirectory,
    Directory? assetRootDirectory,
    String? expectedBundleSha256,
  }) async {
    final scratch = scratchDirectory ?? _scratchRoot;
    final assetRoot = assetRootDirectory ?? _assetRoot;
    if (scratch == null || assetRoot == null) {
      throw const LibraryImportFailure(
        LibraryImportFailureKind.invalidBundle,
        'LibraryBundleReader requires scratch and asset root directories.',
      );
    }
    if (bundleBytes.lengthInBytes > _maxBundleBytes) {
      throw LibraryImportFailure(
        LibraryImportFailureKind.invalidBundle,
        'Library bundle exceeds the configured size limit of $_maxBundleBytes bytes.',
      );
    }

    final bundleSha256 = sha256.convert(bundleBytes).toString();
    if (expectedBundleSha256 != null &&
        expectedBundleSha256.isNotEmpty &&
        expectedBundleSha256.toLowerCase() != bundleSha256) {
      throw const LibraryImportFailure(
        LibraryImportFailureKind.checksumMismatch,
        'Downloaded library bundle checksum does not match manifest.',
      );
    }

    final archive = _decodeArchive(bundleBytes);
    _validateArchiveLimits(archive);
    final files = <String, ArchiveFile>{};
    for (final file in archive.files) {
      if (!file.isFile) {
        continue;
      }
      final safeName = _safeArchivePath(file.name);
      files[safeName] = file;
    }

    final manifestFile = files[defaultManifestName];
    if (manifestFile == null) {
      throw const LibraryImportFailure(
        LibraryImportFailureKind.invalidBundle,
        'Library bundle is missing manifest.json.',
      );
    }

    final manifestJson =
        jsonDecode(utf8.decode(_fileBytes(manifestFile))) as model.JsonMap;
    final manifest = LibraryManifest.fromJson(manifestJson);
    final contentName =
        model.readOptionalString(manifestJson, 'content_database') ??
        defaultContentDatabaseName;

    model.LocalLibraryBundle bundle;
    if (files.containsKey(contentName)) {
      bundle = await _readSqliteContent(
        files[contentName]!,
        manifest: manifest,
        manifestJson: manifestJson,
        scratchDirectory: scratch,
        archiveFiles: files,
        assetRootDirectory: assetRoot,
      );
    } else if (files.containsKey('content.json')) {
      final json =
          jsonDecode(utf8.decode(_fileBytes(files['content.json']!)))
              as model.JsonMap;
      bundle = model.LocalLibraryBundle.fromJson(json);
    } else {
      throw const LibraryImportFailure(
        LibraryImportFailureKind.invalidBundle,
        'Library bundle has no content.sqlite or content.json.',
      );
    }

    return LibraryBundleReadResult(
      bundle: bundle,
      bundleSha256: bundleSha256,
      manifest: manifest,
    );
  }

  Archive _decodeArchive(Uint8List bytes) {
    try {
      return ZipDecoder().decodeBytes(bytes, verify: true);
    } on Object catch (error) {
      throw LibraryImportFailure(
        LibraryImportFailureKind.invalidBundle,
        'Library bundle is not a valid zip archive: $error',
      );
    }
  }

  void _validateArchiveLimits(Archive archive) {
    if (archive.files.length > _maxArchiveEntries) {
      throw LibraryImportFailure(
        LibraryImportFailureKind.invalidBundle,
        'Library bundle contains too many archive entries: '
        '${archive.files.length} received, maximum is $_maxArchiveEntries.',
      );
    }

    var uncompressedBytes = 0;
    for (final file in archive.files) {
      if (!file.isFile) {
        continue;
      }
      uncompressedBytes += file.size;
      if (uncompressedBytes > _maxUncompressedBytes) {
        throw LibraryImportFailure(
          LibraryImportFailureKind.invalidBundle,
          'Library bundle exceeds the configured uncompressed size limit of '
          '$_maxUncompressedBytes bytes.',
        );
      }
    }
  }

  Future<model.LocalLibraryBundle> _readSqliteContent(
    ArchiveFile contentFile, {
    required LibraryManifest manifest,
    required model.JsonMap manifestJson,
    required Directory scratchDirectory,
    required Map<String, ArchiveFile> archiveFiles,
    required Directory assetRootDirectory,
  }) async {
    await scratchDirectory.create(recursive: true);
    final dbPath = path.join(
      scratchDirectory.path,
      'content-${DateTime.now().microsecondsSinceEpoch}.sqlite',
    );
    await File(dbPath).writeAsBytes(_fileBytes(contentFile), flush: true);
    final database = await _databaseFactory.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(readOnly: true),
    );
    try {
      final library = model.Library(
        id: manifest.libraryId,
        version: manifest.libraryVersion,
        name: manifest.libraryName,
        createdAt: _manifestDate(manifestJson, 'created_at'),
        updatedAt: _manifestDate(manifestJson, 'updated_at'),
      );
      final groups =
          (await database.query('mobile_groups', orderBy: 'sort_order, id'))
              .map(
                (row) => model.VocabularyGroup.fromJson({
                  'id': row['id'],
                  'library_id': library.id,
                  'name': row['name'],
                  'sort_order': row['sort_order'],
                }),
              )
              .toList(growable: false);
      final cards = (await database.query('cards', orderBy: 'card_key'))
          .map(
            (row) => model.Card.fromJson({
              'card_key': row['card_key'],
              'library_id': library.id,
              'word_type': row['word_type'],
              'french_word': row['french_word'],
              'zh_translation': row['zh_translation'],
              'en_translation': row['en_translation'],
              'concept_explanation': row['concept_explanation'],
              'initial_familiarity': row['initial_familiarity'],
              'archived': false,
            }),
          )
          .toList(growable: false);
      final details =
          (await database.query('noun_details', orderBy: 'card_key'))
              .map((row) => model.NounDetails.fromJson(Map.of(row)))
              .toList(growable: false);
      final examples =
          (await database.query('examples', orderBy: 'card_key, example_index'))
              .map(
                (row) => model.Example.fromJson({
                  'id': row['id'],
                  'card_key': row['card_key'],
                  'example_index': row['example_index'],
                  'fr_text': row['fr_text'],
                  'zh_text': row['zh_text'],
                  'en_text': row['en_text'],
                }),
              )
              .toList(growable: false);
      final memberships =
          (await database.query(
                'card_group_memberships',
                orderBy: 'mobile_group_id, sort_order',
              ))
              .map(
                (row) => model.CardGroupMembership.fromJson({
                  'group_id': row['mobile_group_id'],
                  'card_key': row['card_key'],
                  'sort_order': row['sort_order'],
                }),
              )
              .toList(growable: false);
      final mediaAssets = <model.MediaAsset>[];
      for (final row in await database.query(
        'media_assets',
        orderBy: 'card_key, asset_role, asset_index',
      )) {
        mediaAssets.add(
          await _mediaAssetFromRow(
            row,
            archiveFiles: archiveFiles,
            assetRootDirectory: assetRootDirectory,
          ),
        );
      }
      return model.LocalLibraryBundle(
        library: library,
        groups: groups,
        cards: cards,
        nounDetails: details,
        examples: examples,
        mediaAssets: mediaAssets,
        memberships: memberships,
      );
    } finally {
      await database.close();
      final file = File(dbPath);
      if (await file.exists()) {
        await file.delete();
      }
    }
  }

  Future<model.MediaAsset> _mediaAssetFromRow(
    Map<String, Object?> row, {
    required Map<String, ArchiveFile> archiveFiles,
    required Directory assetRootDirectory,
  }) async {
    final cardKey = row['card_key']! as String;
    final role = row['asset_role']! as String;
    final assetIndex = row['asset_index']! as int;
    final remotePath = row['relative_path'] as String?;
    final isMissing = (row['is_missing']! as int) != 0 || remotePath == null;
    final expectedSha = row['sha256'] as String?;
    if (isMissing) {
      return model.MediaAsset(
        id: '$cardKey:$role:$assetIndex',
        cardKey: cardKey,
        type: _mediaType(role, row['asset_type']! as String),
        index: assetIndex,
        localPath: '',
        remotePath: remotePath,
        sha256: expectedSha,
        mimeType: row['mime_type'] as String?,
        sizeBytes: row['size_bytes']! as int,
        isMissing: true,
      );
    }

    final safeRemotePath = _safeArchivePath(remotePath);
    final archiveFile = archiveFiles[safeRemotePath];
    if (archiveFile == null) {
      return model.MediaAsset(
        id: '$cardKey:$role:$assetIndex',
        cardKey: cardKey,
        type: _mediaType(role, row['asset_type']! as String),
        index: assetIndex,
        localPath: '',
        remotePath: remotePath,
        sha256: expectedSha,
        mimeType: row['mime_type'] as String?,
        sizeBytes: row['size_bytes']! as int,
        isMissing: true,
      );
    }

    final bytes = _fileBytes(archiveFile);
    final actualSha = sha256.convert(bytes).toString();
    if (expectedSha != null &&
        expectedSha.isNotEmpty &&
        expectedSha.toLowerCase() != actualSha) {
      throw LibraryImportFailure(
        LibraryImportFailureKind.checksumMismatch,
        'Media checksum mismatch for $safeRemotePath.',
      );
    }

    final shaDirectory = Directory(
      path.join(assetRootDirectory.path, 'media_by_sha', actualSha),
    );
    await shaDirectory.create(recursive: true);
    final target = File(
      path.join(shaDirectory.path, path.posix.basename(safeRemotePath)),
    );
    if (await target.exists()) {
      final existingSha = sha256.convert(await target.readAsBytes()).toString();
      if (existingSha != actualSha) {
        await target.writeAsBytes(bytes, flush: true);
      }
    } else {
      await target.writeAsBytes(bytes, flush: true);
    }

    return model.MediaAsset(
      id: '$cardKey:$role:$assetIndex',
      cardKey: cardKey,
      type: _mediaType(role, row['asset_type']! as String),
      index: assetIndex,
      localPath: target.path,
      remotePath: remotePath,
      sha256: expectedSha ?? actualSha,
      mimeType: row['mime_type'] as String?,
      sizeBytes: row['size_bytes']! as int,
      isMissing: false,
    );
  }

  DateTime _manifestDate(model.JsonMap json, String key) {
    final value = model.readOptionalString(json, key);
    if (value == null) {
      return DateTime.now().toUtc();
    }
    return DateTime.parse(value);
  }

  model.MediaAssetType _mediaType(String role, String assetType) {
    return switch (role) {
      'image' => model.MediaAssetType.image,
      'word_audio' => model.MediaAssetType.wordAudio,
      'example_audio' ||
      'example1_audio' ||
      'example2_audio' => model.MediaAssetType.exampleAudio,
      _ => model.MediaAssetType.parse(assetType),
    };
  }
}

Uint8List _fileBytes(ArchiveFile file) {
  final content = file.content;
  if (content is Uint8List) {
    return content;
  }
  if (content is List<int>) {
    return Uint8List.fromList(content);
  }
  throw const LibraryImportFailure(
    LibraryImportFailureKind.invalidBundle,
    'Archive file has unsupported content type.',
  );
}

String _safeArchivePath(String rawPath) {
  final normalized = rawPath.replaceAll('\\', '/');
  if (normalized.trim().isEmpty ||
      normalized.startsWith('/') ||
      normalized.contains(':')) {
    throw LibraryImportFailure(
      LibraryImportFailureKind.invalidBundle,
      'Unsafe archive path "$rawPath".',
    );
  }
  final parts = normalized.split('/');
  if (parts.any((part) => part.isEmpty || part == '.' || part == '..')) {
    throw LibraryImportFailure(
      LibraryImportFailureKind.invalidBundle,
      'Unsafe archive path "$rawPath".',
    );
  }
  return parts.join('/');
}
