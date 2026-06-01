import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:sqflite_common/sqlite_api.dart';

final class BundleFixture {
  const BundleFixture({
    required this.bytes,
    required this.sha256Hex,
    required this.assetSha256Hex,
  });

  final Uint8List bytes;
  final String sha256Hex;
  final String assetSha256Hex;
}

final class FixtureGroup {
  const FixtureGroup({
    required this.id,
    required this.name,
    required this.sortOrder,
  });

  final String id;
  final String name;
  final int sortOrder;
}

final class FixtureCard {
  const FixtureCard({
    required this.cardKey,
    required this.frenchWord,
    this.groupIds = const ['animals'],
    this.gender = 'm',
    this.zhTranslation,
    this.enTranslation,
    this.conceptExplanation,
    this.mascSingular,
    this.mascPlural,
    this.femSingular,
    this.femPlural,
    this.initialFamiliarity = 2,
    this.includeImage = false,
    this.includeMissingAudio = false,
    this.includeEmptyExample2 = false,
  });

  final String cardKey;
  final String frenchWord;
  final List<String> groupIds;
  final String gender;
  final String? zhTranslation;
  final String? enTranslation;
  final String? conceptExplanation;
  final String? mascSingular;
  final String? mascPlural;
  final String? femSingular;
  final String? femPlural;
  final int initialFamiliarity;
  final bool includeImage;
  final bool includeMissingAudio;
  final bool includeEmptyExample2;
}

const m22FixtureGroups = <FixtureGroup>[
  FixtureGroup(id: 'animals', name: 'Animals', sortOrder: 1),
  FixtureGroup(id: 'daily-food', name: 'Daily Food', sortOrder: 2),
];

const m22FixtureCards = <FixtureCard>[
  FixtureCard(
    cardKey: 'chat_fr',
    frenchWord: 'chat',
    gender: 'm',
    zhTranslation: '猫',
    enTranslation: 'cat',
    mascSingular: 'un chat',
    mascPlural: 'des chats',
    femSingular: '0',
    femPlural: '0',
    initialFamiliarity: 3,
    includeImage: true,
  ),
  FixtureCard(
    cardKey: 'chien_fr',
    frenchWord: 'chien',
    gender: 'm',
    zhTranslation: '狗',
    enTranslation: 'dog',
    mascSingular: 'un chien',
    mascPlural: 'des chiens',
    femSingular: 'une chienne',
    femPlural: 'des chiennes',
    initialFamiliarity: 1,
    includeMissingAudio: true,
  ),
  FixtureCard(
    cardKey: 'souris_fr',
    frenchWord: 'souris',
    gender: 'f',
    zhTranslation: '老鼠',
    enTranslation: 'mouse',
    mascSingular: '0',
    mascPlural: '0',
    femSingular: 'une souris',
    femPlural: 'des souris',
  ),
  FixtureCard(
    cardKey: 'aigle_fr',
    frenchWord: 'aigle',
    gender: 'mf',
    zhTranslation: '鹰',
    enTranslation: 'eagle',
    mascSingular: 'un aigle',
    mascPlural: 'des aigles',
    femSingular: 'une aigle',
    femPlural: 'des aigles',
    initialFamiliarity: 0,
  ),
  FixtureCard(
    cardKey: 'poulet_fr',
    frenchWord: 'poulet',
    groupIds: ['animals', 'daily-food'],
    gender: 'm',
    zhTranslation: '鸡',
    enTranslation: 'chicken',
    conceptExplanation: 'Shared across Animals and Daily Food.',
    mascSingular: 'un poulet',
    mascPlural: 'des poulets',
    femSingular: '0',
    femPlural: '0',
    initialFamiliarity: 4,
  ),
  FixtureCard(
    cardKey: 'pain_fr',
    frenchWord: 'pain',
    groupIds: ['daily-food'],
    gender: 'm',
    zhTranslation: '面包',
    enTranslation: 'bread',
    mascSingular: 'un pain',
    mascPlural: 'des pains',
    femSingular: '0',
    femPlural: '0',
    initialFamiliarity: 6,
  ),
  FixtureCard(
    cardKey: 'pomme_fr',
    frenchWord: 'pomme',
    groupIds: ['daily-food'],
    gender: 'f',
    zhTranslation: '苹果',
    enTranslation: 'apple',
    mascSingular: '0',
    mascPlural: '0',
    femSingular: 'une pomme',
    femPlural: 'des pommes',
    initialFamiliarity: 5,
    includeEmptyExample2: true,
  ),
  FixtureCard(
    cardKey: 'cafe_fr',
    frenchWord: 'cafe',
    groupIds: ['daily-food'],
    gender: 'm',
    zhTranslation: '咖啡',
    enTranslation: 'coffee',
    mascSingular: 'un cafe',
    mascPlural: 'des cafes',
    femSingular: '0',
    femPlural: '0',
    initialFamiliarity: 8,
  ),
];

Future<BundleFixture> createSqliteLibraryBundle({
  required Directory tempDirectory,
  required DatabaseFactory databaseFactory,
  String version = '20260513T120000Z_a1b2c3d4',
  List<FixtureGroup> groups = m22FixtureGroups,
  List<FixtureCard> cards = m22FixtureCards,
  bool includeUnsafePath = false,
}) async {
  final contentPath = '${tempDirectory.path}/content-$version.sqlite';
  final database = await databaseFactory.openDatabase(
    contentPath,
    options: OpenDatabaseOptions(version: 1, onCreate: _createContentSchema),
  );
  try {
    for (final group in groups) {
      await database.insert('mobile_groups', {
        'id': group.id,
        'name': group.name,
        'sort_order': group.sortOrder,
      });
    }

    final groupSortOrders = {for (final group in groups) group.id: 1};
    var sourceRowNumber = 2;
    for (final card in cards) {
      await database.insert('cards', {
        'card_key': card.cardKey,
        'word_type': 'noun',
        'french_word': card.frenchWord,
        'zh_translation': card.zhTranslation ?? '${card.frenchWord}-zh',
        'en_translation': card.enTranslation ?? '${card.frenchWord}-en',
        'concept_explanation':
            card.conceptExplanation ?? '${card.frenchWord} explanation',
        'initial_familiarity': card.initialFamiliarity,
        'source_excel_file': '${card.groupIds.first}.xlsx',
        'source_sheet_name': card.groupIds.first,
        'source_row_number': sourceRowNumber,
      });
      await database.insert('noun_details', {
        'card_key': card.cardKey,
        'gender': card.gender,
        'masc_singular':
            card.mascSingular ??
            (card.gender == 'f' ? '0' : 'un ${card.frenchWord}'),
        'masc_plural':
            card.mascPlural ??
            (card.gender == 'f' ? '0' : 'des ${card.frenchWord}s'),
        'fem_singular':
            card.femSingular ??
            (card.gender == 'm' ? '0' : 'une ${card.frenchWord}'),
        'fem_plural':
            card.femPlural ??
            (card.gender == 'm' ? '0' : 'des ${card.frenchWord}s'),
      });
      await database.insert('examples', {
        'id': '${card.cardKey}:1',
        'card_key': card.cardKey,
        'example_index': 1,
        'fr_text': 'Un ${card.frenchWord}.',
        'zh_text': '${card.frenchWord} 例句',
        'en_text': 'A ${card.frenchWord}.',
      });
      if (card.includeEmptyExample2) {
        await database.insert('examples', {
          'id': '${card.cardKey}:2',
          'card_key': card.cardKey,
          'example_index': 2,
          'fr_text': '',
          'zh_text': '',
          'en_text': '',
        });
      }
      for (final groupId in card.groupIds) {
        final sortOrder = groupSortOrders[groupId] ?? 1;
        await database.insert('card_group_memberships', {
          'mobile_group_id': groupId,
          'card_key': card.cardKey,
          'sort_order': sortOrder,
        });
        groupSortOrders[groupId] = sortOrder + 1;
      }
      if (card.includeImage) {
        final assetBytes = utf8.encode('image bytes ${card.cardKey}');
        await database.insert('media_assets', {
          'card_key': card.cardKey,
          'asset_type': 'image',
          'asset_role': 'image',
          'asset_index': 1,
          'original_filename': '${card.cardKey}.jpg',
          'relative_path': 'assets/images/${card.cardKey}.jpg',
          'sha256': sha256.convert(assetBytes).toString(),
          'mime_type': 'image/jpeg',
          'size_bytes': assetBytes.length,
          'is_missing': 0,
        });
      }
      if (card.includeMissingAudio) {
        await database.insert('media_assets', {
          'card_key': card.cardKey,
          'asset_type': 'word_audio',
          'asset_role': 'word_audio',
          'asset_index': 0,
          'original_filename': '${card.cardKey}.mp3',
          'relative_path': null,
          'sha256': null,
          'mime_type': 'audio/mpeg',
          'size_bytes': 0,
          'is_missing': 1,
        });
      }
      sourceRowNumber += 1;
    }
  } finally {
    await database.close();
  }

  final manifest = {
    'library_id': 'default',
    'library_name': 'Default French Library',
    'version': version,
    'library_version': version,
    'group_count': groups.length,
    'card_count': cards.length,
    'asset_count': cards
        .where((card) => card.includeImage || card.includeMissingAudio)
        .length,
    'bundle_url': '/api/mobile/library/bundle',
    'content_database': 'content.sqlite',
    'created_at': '2026-05-13T12:00:00Z',
    'updated_at': '2026-05-13T12:00:00Z',
  };

  final archive = Archive()
    ..addFile(ArchiveFile.string('manifest.json', jsonEncode(manifest)))
    ..addFile(
      ArchiveFile(
        'content.sqlite',
        await File(contentPath).length(),
        await File(contentPath).readAsBytes(),
      ),
    );
  var assetSha = '';
  for (final card in cards.where((card) => card.includeImage)) {
    final bytes = Uint8List.fromList(
      utf8.encode('image bytes ${card.cardKey}'),
    );
    assetSha = assetSha.isEmpty ? sha256.convert(bytes).toString() : assetSha;
    archive.addFile(
      ArchiveFile('assets/images/${card.cardKey}.jpg', bytes.length, bytes),
    );
  }
  if (includeUnsafePath) {
    archive.addFile(ArchiveFile.string('../evil.txt', 'bad'));
  }
  final encoded = Uint8List.fromList(ZipEncoder().encode(archive)!);
  return BundleFixture(
    bytes: encoded,
    sha256Hex: sha256.convert(encoded).toString(),
    assetSha256Hex: assetSha,
  );
}

Future<void> _createContentSchema(Database db, int version) async {
  await db.execute('''
CREATE TABLE mobile_groups (
  id TEXT PRIMARY KEY,
  name TEXT NOT NULL,
  sort_order INTEGER NOT NULL
)
''');
  await db.execute('''
CREATE TABLE cards (
  card_key TEXT PRIMARY KEY,
  word_type TEXT NOT NULL,
  french_word TEXT NOT NULL,
  zh_translation TEXT,
  en_translation TEXT,
  concept_explanation TEXT,
  initial_familiarity INTEGER NOT NULL,
  source_excel_file TEXT,
  source_sheet_name TEXT,
  source_row_number INTEGER
)
''');
  await db.execute('''
CREATE TABLE noun_details (
  card_key TEXT PRIMARY KEY,
  gender TEXT NOT NULL,
  masc_singular TEXT NOT NULL,
  masc_plural TEXT NOT NULL,
  fem_singular TEXT NOT NULL,
  fem_plural TEXT NOT NULL
)
''');
  await db.execute('''
CREATE TABLE examples (
  id TEXT PRIMARY KEY,
  card_key TEXT NOT NULL,
  example_index INTEGER NOT NULL,
  fr_text TEXT,
  zh_text TEXT,
  en_text TEXT,
  UNIQUE(card_key, example_index)
)
''');
  await db.execute('''
CREATE TABLE media_assets (
  card_key TEXT NOT NULL,
  asset_type TEXT NOT NULL,
  asset_role TEXT NOT NULL,
  asset_index INTEGER NOT NULL,
  original_filename TEXT NOT NULL,
  relative_path TEXT,
  sha256 TEXT,
  mime_type TEXT,
  size_bytes INTEGER NOT NULL,
  is_missing INTEGER NOT NULL,
  PRIMARY KEY(card_key, asset_role, asset_index)
)
''');
  await db.execute('''
CREATE TABLE card_group_memberships (
  mobile_group_id TEXT NOT NULL,
  card_key TEXT NOT NULL,
  sort_order INTEGER NOT NULL,
  PRIMARY KEY(mobile_group_id, card_key)
)
''');
}
