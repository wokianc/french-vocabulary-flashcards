import '../models/models.dart';
import 'repository_base.dart';

final class CardWithDetails {
  const CardWithDetails({
    required this.card,
    required this.nounDetails,
  });

  final Card card;
  final NounDetails nounDetails;
}

final class CardRepository extends RepositoryBase {
  CardRepository(super.appDatabase);

  Future<CardWithDetails?> getCard(String cardKey) async {
    final cards = await cardsWithDetails([cardKey]);
    return cards[cardKey];
  }

  Future<Map<String, CardWithDetails>> cardsWithDetails(
    Iterable<String> cardKeys,
  ) async {
    final keys = _uniqueCardKeys(cardKeys);
    if (keys.isEmpty) {
      return const <String, CardWithDetails>{};
    }
    final db = await database;
    final placeholders = List.filled(keys.length, '?').join(', ');
    final rows = await db.rawQuery(
      '''
      SELECT
        cards.card_key,
        cards.library_id,
        cards.word_type,
        cards.french_word,
        cards.zh_translation,
        cards.en_translation,
        cards.concept_explanation,
        cards.initial_familiarity,
        cards.archived,
        noun_details.gender,
        noun_details.masc_singular,
        noun_details.masc_plural,
        noun_details.fem_singular,
        noun_details.fem_plural
      FROM cards
      JOIN noun_details ON noun_details.card_key = cards.card_key
      WHERE cards.card_key IN ($placeholders)
      ''',
      keys,
    );
    return <String, CardWithDetails>{
      for (final row in rows)
        row['card_key']! as String: CardWithDetails(
          card: _cardFromRow(row),
          nounDetails: _nounDetailsFromRow(row),
        ),
    };
  }

  Future<List<Card>> listCardsForGroup(String groupId) async {
    final db = await database;
    final rows = await db.rawQuery(
      '''
      SELECT cards.*
      FROM card_group_memberships
      JOIN cards ON cards.card_key = card_group_memberships.card_key
      WHERE card_group_memberships.group_id = ?
        AND cards.archived = 0
      ORDER BY card_group_memberships.sort_order ASC, cards.card_key ASC
      ''',
      [groupId],
    );
    return rows.map(_cardFromRow).toList(growable: false);
  }

  Future<List<Example>> examplesForCard(String cardKey) async {
    final examples = await examplesForCards([cardKey]);
    return examples[cardKey] ?? const <Example>[];
  }

  Future<Map<String, List<Example>>> examplesForCards(
    Iterable<String> cardKeys,
  ) async {
    final keys = _uniqueCardKeys(cardKeys);
    if (keys.isEmpty) {
      return const <String, List<Example>>{};
    }
    final db = await database;
    final placeholders = List.filled(keys.length, '?').join(', ');
    final rows = await db.query(
      'examples',
      where: 'card_key IN ($placeholders)',
      whereArgs: keys,
      orderBy: 'card_key ASC, example_index ASC',
    );
    final grouped = <String, List<Example>>{
      for (final key in keys) key: <Example>[],
    };
    for (final row in rows) {
      grouped[row['card_key']! as String]!.add(_exampleFromRow(row));
    }
    return _freezeGrouped(grouped);
  }

  Future<List<MediaAsset>> mediaForCard(String cardKey) async {
    final media = await mediaForCards([cardKey]);
    return media[cardKey] ?? const <MediaAsset>[];
  }

  Future<Map<String, List<MediaAsset>>> mediaForCards(
    Iterable<String> cardKeys,
  ) async {
    final keys = _uniqueCardKeys(cardKeys);
    if (keys.isEmpty) {
      return const <String, List<MediaAsset>>{};
    }
    final db = await database;
    final placeholders = List.filled(keys.length, '?').join(', ');
    final rows = await db.query(
      'media_assets',
      where: 'card_key IN ($placeholders)',
      whereArgs: keys,
      orderBy: 'card_key ASC, type ASC, asset_index ASC',
    );
    final grouped = <String, List<MediaAsset>>{
      for (final key in keys) key: <MediaAsset>[],
    };
    for (final row in rows) {
      grouped[row['card_key']! as String]!.add(_mediaFromRow(row));
    }
    return _freezeGrouped(grouped);
  }
}

List<String> _uniqueCardKeys(Iterable<String> cardKeys) {
  final seen = <String>{};
  return <String>[
    for (final key in cardKeys)
      if (seen.add(key)) key,
  ];
}

Map<String, List<T>> _freezeGrouped<T>(Map<String, List<T>> grouped) {
  return Map<String, List<T>>.unmodifiable(
    <String, List<T>>{
      for (final entry in grouped.entries)
        entry.key: List<T>.unmodifiable(entry.value),
    },
  );
}

Card _cardFromRow(Map<String, Object?> row) {
  return Card(
    cardKey: row['card_key']! as String,
    libraryId: row['library_id']! as String,
    wordType: row['word_type']! as String,
    frenchWord: row['french_word']! as String,
    zhTranslation: row['zh_translation'] as String?,
    enTranslation: row['en_translation'] as String?,
    conceptExplanation: row['concept_explanation'] as String?,
    initialFamiliarity: (row['initial_familiarity']! as num).toInt(),
    archived: intToBool(row['archived']),
  );
}

NounDetails _nounDetailsFromRow(Map<String, Object?> row) {
  return NounDetails(
    cardKey: row['card_key']! as String,
    gender: Gender.parse(row['gender']! as String),
    mascSingular: row['masc_singular']! as String,
    mascPlural: row['masc_plural']! as String,
    femSingular: row['fem_singular']! as String,
    femPlural: row['fem_plural']! as String,
  );
}

Example _exampleFromRow(Map<String, Object?> row) {
  return Example(
    id: row['id']! as String,
    cardKey: row['card_key']! as String,
    exampleIndex: (row['example_index']! as num).toInt(),
    fr: row['fr'] as String?,
    zh: row['zh'] as String?,
    en: row['en'] as String?,
    audioAssetId: row['audio_asset_id'] as String?,
  );
}

MediaAsset _mediaFromRow(Map<String, Object?> row) {
  return MediaAsset(
    id: row['id']! as String,
    cardKey: row['card_key']! as String,
    type: MediaAssetType.parse(row['type']! as String),
    index: _nullableAssetIndex(row['asset_index']),
    localPath: row['local_path']! as String,
    remotePath: row['remote_path'] as String?,
    sha256: row['sha256'] as String?,
    mimeType: row['mime_type'] as String?,
    sizeBytes: (row['size_bytes'] as num?)?.toInt() ?? 0,
    isMissing: intToBool(row['is_missing']),
  );
}

int? _nullableAssetIndex(Object? value) {
  final index = (value as num?)?.toInt();
  if (index == null || index == 0) {
    return null;
  }
  return index;
}
