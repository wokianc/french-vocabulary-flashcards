import 'json_parsing.dart';

abstract final class WordTypes {
  static const noun = 'noun';
}

enum Gender {
  masculine('m'),
  feminine('f'),
  masculineAndFeminine('mf');

  const Gender(this.value);

  final String value;
  String get code => value;

  static Gender parse(String value) {
    return switch (value) {
      'm' => Gender.masculine,
      'f' => Gender.feminine,
      'mf' => Gender.masculineAndFeminine,
      _ => throw FormatException('Unsupported gender "$value".'),
    };
  }

  static Gender fromValue(String value) => parse(value);
}

enum MediaAssetType {
  image('image'),
  wordAudio('word_audio'),
  exampleAudio('example_audio');

  const MediaAssetType(this.value);

  final String value;

  static MediaAssetType parse(String value) {
    return switch (value) {
      'image' => MediaAssetType.image,
      'word_audio' => MediaAssetType.wordAudio,
      'audio' => MediaAssetType.wordAudio,
      'example_audio' => MediaAssetType.exampleAudio,
      _ => throw FormatException('Unsupported media asset type "$value".'),
    };
  }

  static MediaAssetType fromValue(String value) => parse(value);
}

enum SyncStatus {
  pending('pending'),
  synced('synced'),
  conflict('conflict');

  const SyncStatus(this.value);

  final String value;

  static SyncStatus parse(String value) {
    return switch (value) {
      'pending' => SyncStatus.pending,
      'synced' => SyncStatus.synced,
      'conflict' => SyncStatus.conflict,
      _ => throw FormatException('Unsupported sync_status "$value".'),
    };
  }

  static SyncStatus fromValue(String value) => parse(value);
}

abstract final class ElementKeys {
  static const translationBlock = 'translation_block';
  static const conceptExplanation = 'concept_explanation';
  static const imageBlock = 'image_block';
  static const example1Fr = 'example1_fr';
  static const example1Zh = 'example1_zh';
  static const example1En = 'example1_en';
  static const example2Fr = 'example2_fr';
  static const example2Zh = 'example2_zh';
  static const example2En = 'example2_en';

  static const values = <String>{
    translationBlock,
    conceptExplanation,
    imageBlock,
    example1Fr,
    example1Zh,
    example1En,
    example2Fr,
    example2Zh,
    example2En,
  };

  // Read compatibility for the current W13/W14 server, which accepts these
  // visibility keys in addition to the M01 canonical mobile keys above.
  static const serverReadAliases = <String>{
    EditableFieldKeys.frenchWord,
    EditableFieldKeys.zhTranslation,
    EditableFieldKeys.enTranslation,
    EditableFieldKeys.mascSingular,
    EditableFieldKeys.mascPlural,
    EditableFieldKeys.femSingular,
    EditableFieldKeys.femPlural,
    'examples_block',
    'noun_forms_block',
    'image',
    'images',
    'word_audio',
    'example1_audio',
    'example2_audio',
  };

  static const acceptedWireValues = <String>{
    ...values,
    ...serverReadAliases,
  };

  static String requireAccepted(String value) {
    return requireAllowedString(
      value,
      key: 'element_key',
      allowed: acceptedWireValues,
    );
  }

  static void validate(String value) {
    requireAccepted(value);
  }
}

abstract final class EditableFieldKeys {
  static const frenchWord = 'french_word';
  static const zhTranslation = 'zh_translation';
  static const enTranslation = 'en_translation';
  static const conceptExplanation = 'concept_explanation';
  static const example1Fr = 'example1_fr';
  static const example1Zh = 'example1_zh';
  static const example1En = 'example1_en';
  static const example2Fr = 'example2_fr';
  static const example2Zh = 'example2_zh';
  static const example2En = 'example2_en';
  static const mascSingular = 'masc_singular';
  static const mascPlural = 'masc_plural';
  static const femSingular = 'fem_singular';
  static const femPlural = 'fem_plural';

  static const values = <String>{
    frenchWord,
    zhTranslation,
    enTranslation,
    conceptExplanation,
    example1Fr,
    example1Zh,
    example1En,
    example2Fr,
    example2Zh,
    example2En,
    mascSingular,
    mascPlural,
    femSingular,
    femPlural,
  };

  static String requireAllowed(String value) {
    return requireAllowedString(
      value,
      key: 'field_key',
      allowed: values,
    );
  }

  static void validate(String value) {
    requireAllowed(value);
  }
}
