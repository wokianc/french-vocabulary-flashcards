import 'contract_values.dart';
import 'json_parsing.dart';

export 'contract_values.dart';
export 'json_parsing.dart';

final class Library {
  const Library({
    required this.id,
    required this.version,
    required this.name,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String version;
  final String name;
  final DateTime createdAt;
  final DateTime updatedAt;

  factory Library.fromJson(JsonMap json) {
    final createdAt = readOptionalDateTime(json, 'created_at') ??
        readOptionalDateTime(json, 'generated_at') ??
        DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
    return Library(
      id: readStringAlias(json, const ['id', 'library_id']),
      version: readStringAlias(
          json,
          const [
            'version',
            'library_version',
          ],
          defaultValue: ''),
      name: readStringAlias(
          json,
          const [
            'name',
            'library_name',
          ],
          defaultValue: 'French Vocabulary'),
      createdAt: createdAt,
      updatedAt: readOptionalDateTime(json, 'updated_at') ?? createdAt,
    );
  }

  JsonMap toJson() => {
        'id': id,
        'version': version,
        'name': name,
        'created_at': writeDateTime(createdAt),
        'updated_at': writeDateTime(updatedAt),
      };
}

final class VocabularyGroup {
  const VocabularyGroup({
    required this.id,
    required this.libraryId,
    required this.name,
    required this.sortOrder,
  });

  final String id;
  final String libraryId;
  final String name;
  final int sortOrder;

  factory VocabularyGroup.fromJson(JsonMap json, {String? libraryId}) {
    return VocabularyGroup(
      id: readString(json, 'id'),
      libraryId: libraryId ?? readString(json, 'library_id'),
      name: readString(json, 'name'),
      sortOrder: readInt(json, 'sort_order', defaultValue: 0),
    );
  }

  factory VocabularyGroup.fromContentRow(
    JsonMap json, {
    required String libraryId,
  }) {
    return VocabularyGroup.fromJson(json, libraryId: libraryId);
  }

  JsonMap toJson() => {
        'id': id,
        'library_id': libraryId,
        'name': name,
        'sort_order': sortOrder,
      };
}

final class Card {
  const Card({
    required this.cardKey,
    required this.libraryId,
    required this.wordType,
    required this.frenchWord,
    this.zhTranslation,
    this.enTranslation,
    this.conceptExplanation,
    required this.initialFamiliarity,
    required this.archived,
  });

  final String cardKey;
  final String libraryId;
  final String wordType;
  final String frenchWord;
  final String? zhTranslation;
  final String? enTranslation;
  final String? conceptExplanation;
  final int initialFamiliarity;
  final bool archived;

  bool get isSupportedWordType => wordType == WordTypes.noun;

  factory Card.fromJson(JsonMap json, {String? libraryId}) {
    return Card(
      cardKey: requireFrenchCardKey(readString(json, 'card_key')),
      libraryId: libraryId ?? readString(json, 'library_id'),
      wordType: readOptionalString(json, 'word_type') ?? WordTypes.noun,
      frenchWord: readString(json, 'french_word'),
      zhTranslation: readOptionalString(json, 'zh_translation'),
      enTranslation: readOptionalString(json, 'en_translation'),
      conceptExplanation: readOptionalString(json, 'concept_explanation'),
      initialFamiliarity: readInt(
        json,
        'initial_familiarity',
        defaultValue: 0,
        min: 0,
        max: 10,
      ),
      archived: readBool(json, 'archived', defaultValue: false),
    );
  }

  factory Card.fromContentRow(JsonMap json, {required String libraryId}) {
    return Card.fromJson(json, libraryId: libraryId);
  }

  JsonMap toJson() => withoutNulls({
        'card_key': cardKey,
        'library_id': libraryId,
        'word_type': wordType,
        'french_word': frenchWord,
        'zh_translation': zhTranslation,
        'en_translation': enTranslation,
        'concept_explanation': conceptExplanation,
        'initial_familiarity': initialFamiliarity,
        'archived': archived,
      });
}

final class NounDetails {
  const NounDetails({
    required this.cardKey,
    required this.gender,
    required this.mascSingular,
    required this.mascPlural,
    required this.femSingular,
    required this.femPlural,
  });

  final String cardKey;
  final Gender gender;
  final String mascSingular;
  final String mascPlural;
  final String femSingular;
  final String femPlural;

  factory NounDetails.fromJson(JsonMap json) {
    return NounDetails(
      cardKey: requireFrenchCardKey(readString(json, 'card_key')),
      gender: Gender.parse(readString(json, 'gender')),
      mascSingular: readString(json, 'masc_singular', allowEmpty: true),
      mascPlural: readString(json, 'masc_plural', allowEmpty: true),
      femSingular: readString(json, 'fem_singular', allowEmpty: true),
      femPlural: readString(json, 'fem_plural', allowEmpty: true),
    );
  }

  JsonMap toJson() => {
        'card_key': cardKey,
        'gender': gender.value,
        'masc_singular': mascSingular,
        'masc_plural': mascPlural,
        'fem_singular': femSingular,
        'fem_plural': femPlural,
      };
}

final class Example {
  const Example({
    required this.id,
    required this.cardKey,
    required this.exampleIndex,
    this.fr,
    this.zh,
    this.en,
    this.audioAssetId,
  });

  final String id;
  final String cardKey;
  final int exampleIndex;
  final String? fr;
  final String? zh;
  final String? en;
  final String? audioAssetId;

  factory Example.fromJson(JsonMap json) {
    return Example(
      id: readString(json, 'id'),
      cardKey: requireFrenchCardKey(readString(json, 'card_key')),
      exampleIndex: readInt(json, 'example_index', min: 1, max: 2),
      fr: readOptionalString(json, 'fr') ?? readOptionalString(json, 'fr_text'),
      zh: readOptionalString(json, 'zh') ?? readOptionalString(json, 'zh_text'),
      en: readOptionalString(json, 'en') ?? readOptionalString(json, 'en_text'),
      audioAssetId: readOptionalString(json, 'audio_asset_id'),
    );
  }

  JsonMap toJson() => withoutNulls({
        'id': id,
        'card_key': cardKey,
        'example_index': exampleIndex,
        'fr': fr,
        'zh': zh,
        'en': en,
        'audio_asset_id': audioAssetId,
      });
}

final class MediaAsset {
  const MediaAsset({
    required this.id,
    required this.cardKey,
    required this.type,
    this.index,
    required this.localPath,
    this.remotePath,
    this.sha256,
    this.mimeType,
    this.sizeBytes = 0,
    this.isMissing = false,
  });

  final String id;
  final String cardKey;
  final MediaAssetType type;
  final int? index;
  final String localPath;
  final String? remotePath;
  final String? sha256;
  final String? mimeType;
  final int sizeBytes;
  final bool isMissing;

  factory MediaAsset.fromJson(JsonMap json) {
    final role = readOptionalString(json, 'asset_role');
    return MediaAsset(
      id: readString(json, 'id'),
      cardKey: requireFrenchCardKey(readString(json, 'card_key')),
      type: role == null
          ? MediaAssetType.parse(readString(json, 'type'))
          : _typeFromAssetRole(role, readOptionalString(json, 'asset_type')),
      index: readOptionalInt(json, 'index') ??
          readOptionalInt(json, 'asset_index'),
      localPath: readString(json, 'local_path', allowEmpty: true),
      remotePath: readOptionalString(json, 'remote_path') ??
          readOptionalString(json, 'relative_path'),
      sha256: readOptionalString(json, 'sha256'),
      mimeType: readOptionalString(json, 'mime_type'),
      sizeBytes: readOptionalInt(json, 'size_bytes') ?? 0,
      isMissing: readBool(json, 'is_missing', defaultValue: false),
    );
  }

  JsonMap toJson() => withoutNulls({
        'id': id,
        'card_key': cardKey,
        'type': type.value,
        'index': index,
        'local_path': localPath,
        'remote_path': remotePath,
        'sha256': sha256,
        'mime_type': mimeType,
        'size_bytes': sizeBytes,
        'is_missing': isMissing,
      });
}

MediaAssetType _typeFromAssetRole(String role, String? assetType) {
  return switch (role) {
    'image' => MediaAssetType.image,
    'word_audio' => MediaAssetType.wordAudio,
    'example_audio' ||
    'example1_audio' ||
    'example2_audio' =>
      MediaAssetType.exampleAudio,
    _ => assetType == null
        ? throw FormatException('Unsupported asset_role "$role".')
        : MediaAssetType.parse(
            assetType == 'audio' ? 'word_audio' : assetType,
          ),
  };
}

final class CardGroupMembership {
  const CardGroupMembership({
    required this.groupId,
    required this.cardKey,
    this.sortOrder = 0,
  });

  final String groupId;
  final String cardKey;
  final int sortOrder;

  factory CardGroupMembership.fromJson(JsonMap json) {
    return CardGroupMembership(
      groupId: readStringAlias(json, const ['group_id', 'mobile_group_id']),
      cardKey: requireFrenchCardKey(readString(json, 'card_key')),
      sortOrder: readInt(json, 'sort_order', defaultValue: 0),
    );
  }

  JsonMap toJson() => {
        'group_id': groupId,
        'card_key': cardKey,
        'sort_order': sortOrder,
      };
}

final class LocalLibraryBundle {
  const LocalLibraryBundle({
    required this.library,
    required this.groups,
    required this.cards,
    required this.nounDetails,
    required this.examples,
    required this.mediaAssets,
    required this.memberships,
  });

  final Library library;
  final List<VocabularyGroup> groups;
  final List<Card> cards;
  final List<NounDetails> nounDetails;
  final List<Example> examples;
  final List<MediaAsset> mediaAssets;
  final List<CardGroupMembership> memberships;

  factory LocalLibraryBundle.fromJson(JsonMap json) {
    final library = Library.fromJson(readMap(json, 'library'));
    return LocalLibraryBundle(
      library: library,
      groups: readMapList(json, 'groups')
          .map((item) => VocabularyGroup.fromJson(item, libraryId: library.id))
          .toList(growable: false),
      cards: readMapList(json, 'cards')
          .map((item) => Card.fromJson(item, libraryId: library.id))
          .toList(growable: false),
      nounDetails: readMapList(
        json,
        'noun_details',
      ).map(NounDetails.fromJson).toList(growable: false),
      examples: readMapList(
        json,
        'examples',
      ).map(Example.fromJson).toList(growable: false),
      mediaAssets: readMapList(
        json,
        'media_assets',
      ).map(MediaAsset.fromJson).toList(growable: false),
      memberships: readMapList(
        json,
        'card_group_memberships',
      ).map(CardGroupMembership.fromJson).toList(growable: false),
    );
  }
}
