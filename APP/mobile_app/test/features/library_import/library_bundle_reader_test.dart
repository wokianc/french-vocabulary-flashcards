import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:french_vocab_mobile/features/library_import/library_import.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'library_bundle_fixture.dart';

void main() {
  setUpAll(sqfliteFfiInit);

  test('reads server content sqlite bundle and materializes assets', () async {
    final temp = await Directory.systemTemp.createTemp('m04_bundle_reader_');
    addTearDown(() => temp.delete(recursive: true));
    final fixture = await createSqliteLibraryBundle(
      tempDirectory: temp,
      databaseFactory: databaseFactoryFfi,
    );
    final reader = LibraryBundleReader(databaseFactory: databaseFactoryFfi);

    final result = await reader.readBundle(
      bundleBytes: fixture.bytes,
      scratchDirectory: Directory('${temp.path}/scratch'),
      assetRootDirectory: Directory('${temp.path}/assets'),
      expectedBundleSha256: fixture.sha256Hex,
    );

    expect(result.bundle.library.version, '20260513T120000Z_a1b2c3d4');
    expect(result.bundle.cards.map((card) => card.cardKey), [
      'aigle_fr',
      'cafe_fr',
      'chat_fr',
      'chien_fr',
      'pain_fr',
      'pomme_fr',
      'poulet_fr',
      'souris_fr',
    ]);
    expect(result.bundle.groups.map((group) => group.name), [
      'Animals',
      'Daily Food',
    ]);
    final image = result.bundle.mediaAssets.singleWhere(
      (asset) => asset.cardKey == 'chat_fr',
    );
    expect(image.isMissing, isFalse);
    expect(await File(image.localPath).exists(), isTrue);
    expect(image.sha256, fixture.assetSha256Hex);
    final audio = result.bundle.mediaAssets.singleWhere(
      (asset) => asset.cardKey == 'chien_fr',
    );
    expect(audio.isMissing, isTrue);
    expect(audio.localPath, isEmpty);
  });

  test('reuses unchanged asset file by checksum', () async {
    final temp = await Directory.systemTemp.createTemp('m04_asset_reuse_');
    addTearDown(() => temp.delete(recursive: true));
    final fixture = await createSqliteLibraryBundle(
      tempDirectory: temp,
      databaseFactory: databaseFactoryFfi,
    );
    final reader = LibraryBundleReader(databaseFactory: databaseFactoryFfi);
    final first = await reader.readBundle(
      bundleBytes: fixture.bytes,
      scratchDirectory: Directory('${temp.path}/scratch1'),
      assetRootDirectory: Directory('${temp.path}/assets'),
    );
    final second = await reader.readBundle(
      bundleBytes: fixture.bytes,
      scratchDirectory: Directory('${temp.path}/scratch2'),
      assetRootDirectory: Directory('${temp.path}/assets'),
    );

    final firstPath = first.bundle.mediaAssets
        .singleWhere((asset) => asset.cardKey == 'chat_fr')
        .localPath;
    final secondPath = second.bundle.mediaAssets
        .singleWhere((asset) => asset.cardKey == 'chat_fr')
        .localPath;
    expect(secondPath, firstPath);
  });

  test('rejects unsafe zip paths', () async {
    final temp = await Directory.systemTemp.createTemp('m04_unsafe_zip_');
    addTearDown(() => temp.delete(recursive: true));
    final fixture = await createSqliteLibraryBundle(
      tempDirectory: temp,
      databaseFactory: databaseFactoryFfi,
      includeUnsafePath: true,
    );
    final reader = LibraryBundleReader(databaseFactory: databaseFactoryFfi);

    expect(
      () => reader.readBundle(
        bundleBytes: fixture.bytes,
        scratchDirectory: Directory('${temp.path}/scratch'),
        assetRootDirectory: Directory('${temp.path}/assets'),
      ),
      throwsA(
        isA<LibraryImportFailure>().having(
          (failure) => failure.kind,
          'kind',
          LibraryImportFailureKind.invalidBundle,
        ),
      ),
    );
  });

  test('rejects mismatched bundle checksum', () async {
    final temp = await Directory.systemTemp.createTemp('m04_bad_checksum_');
    addTearDown(() => temp.delete(recursive: true));
    final fixture = await createSqliteLibraryBundle(
      tempDirectory: temp,
      databaseFactory: databaseFactoryFfi,
    );
    final reader = LibraryBundleReader(databaseFactory: databaseFactoryFfi);

    expect(
      () => reader.readBundle(
        bundleBytes: fixture.bytes,
        scratchDirectory: Directory('${temp.path}/scratch'),
        assetRootDirectory: Directory('${temp.path}/assets'),
        expectedBundleSha256: List.filled(64, '0').join(),
      ),
      throwsA(
        isA<LibraryImportFailure>().having(
          (failure) => failure.kind,
          'kind',
          LibraryImportFailureKind.checksumMismatch,
        ),
      ),
    );
  });

  test('rejects bundles larger than configured byte limit', () async {
    final temp = await Directory.systemTemp.createTemp('m04_bundle_size_');
    addTearDown(() => temp.delete(recursive: true));
    final fixture = await createSqliteLibraryBundle(
      tempDirectory: temp,
      databaseFactory: databaseFactoryFfi,
    );
    final reader = LibraryBundleReader(
      databaseFactory: databaseFactoryFfi,
      maxBundleBytes: fixture.bytes.lengthInBytes - 1,
    );

    expect(
      () => reader.readBundle(
        bundleBytes: fixture.bytes,
        scratchDirectory: Directory('${temp.path}/scratch'),
        assetRootDirectory: Directory('${temp.path}/assets'),
      ),
      throwsA(
        isA<LibraryImportFailure>().having(
          (failure) => failure.kind,
          'kind',
          LibraryImportFailureKind.invalidBundle,
        ),
      ),
    );
  });

  test('rejects bundles with excessive archive expansion', () async {
    final temp = await Directory.systemTemp.createTemp('m04_bundle_expand_');
    addTearDown(() => temp.delete(recursive: true));
    final fixture = await createSqliteLibraryBundle(
      tempDirectory: temp,
      databaseFactory: databaseFactoryFfi,
    );
    final reader = LibraryBundleReader(
      databaseFactory: databaseFactoryFfi,
      maxArchiveEntries: 1,
    );

    expect(
      () => reader.readBundle(
        bundleBytes: fixture.bytes,
        scratchDirectory: Directory('${temp.path}/scratch'),
        assetRootDirectory: Directory('${temp.path}/assets'),
      ),
      throwsA(
        isA<LibraryImportFailure>().having(
          (failure) => failure.kind,
          'kind',
          LibraryImportFailureKind.invalidBundle,
        ),
      ),
    );
  });
}
