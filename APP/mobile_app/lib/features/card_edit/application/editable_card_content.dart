import 'package:french_vocab_mobile/data/models/models.dart';
import 'package:french_vocab_mobile/data/repositories/repositories.dart';

enum EditableCardFieldGroup {
  basic('Basic'),
  translations('Translations'),
  concept('Concept'),
  examples('Examples'),
  nounForms('Noun Forms');

  const EditableCardFieldGroup(this.label);

  final String label;
}

final class EditableCardField {
  const EditableCardField({
    required this.key,
    required this.label,
    required this.group,
    required this.defaultText,
    this.maxLines = 1,
  });

  final String key;
  final String label;
  final EditableCardFieldGroup group;
  final String defaultText;
  final int maxLines;
}

final class EditableCardContent {
  const EditableCardContent({
    required this.cardKey,
    required this.fields,
    required this.overrides,
  });

  final String cardKey;
  final List<EditableCardField> fields;
  final Map<String, String> overrides;

  String defaultText(String fieldKey) {
    return fields.firstWhere((field) => field.key == fieldKey).defaultText;
  }

  String effectiveText(String fieldKey) {
    return overrides[fieldKey] ?? defaultText(fieldKey);
  }

  bool hasOverride(String fieldKey) {
    return overrides.containsKey(fieldKey);
  }

  EditableCardContent copyWithOverride(String fieldKey, String? overrideText) {
    final nextOverrides = Map<String, String>.from(overrides);
    if (overrideText == null) {
      nextOverrides.remove(fieldKey);
    } else {
      nextOverrides[fieldKey] = overrideText;
    }
    return EditableCardContent(
      cardKey: cardKey,
      fields: fields,
      overrides: nextOverrides,
    );
  }
}

Future<EditableCardContent?> loadEditableCardContent({
  required CardRepository cardRepository,
  required TextOverrideRepository textOverrideRepository,
  required String userId,
  required String cardKey,
}) async {
  if (!cardKey.endsWith('_fr')) {
    throw ArgumentError.value(cardKey, 'cardKey', 'French card_key required.');
  }

  final cardWithDetails = await cardRepository.getCard(cardKey);
  if (cardWithDetails == null) {
    return null;
  }
  if (!cardWithDetails.card.isSupportedWordType) {
    throw StateError('Only French noun cards are editable.');
  }

  final examples = await cardRepository.examplesForCard(cardKey);
  final overrides = await textOverrideRepository.overridesForCard(
    userId: userId,
    cardKey: cardKey,
  );

  return EditableCardContent(
    cardKey: cardKey,
    fields: _fieldsFor(cardWithDetails, examples),
    overrides: {
      for (final entry in overrides.entries)
        if (entry.value != null) entry.key: entry.value!,
    },
  );
}

List<EditableCardField> _fieldsFor(
  CardWithDetails cardWithDetails,
  List<Example> examples,
) {
  final card = cardWithDetails.card;
  final nounDetails = cardWithDetails.nounDetails;
  final examplesByIndex = {
    for (final example in examples) example.exampleIndex: example,
  };
  final example1 = examplesByIndex[1];
  final example2 = examplesByIndex[2];

  return <EditableCardField>[
    EditableCardField(
      key: EditableFieldKeys.frenchWord,
      label: 'French word',
      group: EditableCardFieldGroup.basic,
      defaultText: card.frenchWord,
    ),
    EditableCardField(
      key: EditableFieldKeys.zhTranslation,
      label: 'Chinese translation',
      group: EditableCardFieldGroup.translations,
      defaultText: card.zhTranslation ?? '',
    ),
    EditableCardField(
      key: EditableFieldKeys.enTranslation,
      label: 'English translation',
      group: EditableCardFieldGroup.translations,
      defaultText: card.enTranslation ?? '',
    ),
    EditableCardField(
      key: EditableFieldKeys.conceptExplanation,
      label: 'Concept explanation',
      group: EditableCardFieldGroup.concept,
      defaultText: card.conceptExplanation ?? '',
      maxLines: 3,
    ),
    EditableCardField(
      key: EditableFieldKeys.example1Fr,
      label: 'Example 1 French',
      group: EditableCardFieldGroup.examples,
      defaultText: example1?.fr ?? '',
      maxLines: 2,
    ),
    EditableCardField(
      key: EditableFieldKeys.example1Zh,
      label: 'Example 1 Chinese',
      group: EditableCardFieldGroup.examples,
      defaultText: example1?.zh ?? '',
      maxLines: 2,
    ),
    EditableCardField(
      key: EditableFieldKeys.example1En,
      label: 'Example 1 English',
      group: EditableCardFieldGroup.examples,
      defaultText: example1?.en ?? '',
      maxLines: 2,
    ),
    EditableCardField(
      key: EditableFieldKeys.example2Fr,
      label: 'Example 2 French',
      group: EditableCardFieldGroup.examples,
      defaultText: example2?.fr ?? '',
      maxLines: 2,
    ),
    EditableCardField(
      key: EditableFieldKeys.example2Zh,
      label: 'Example 2 Chinese',
      group: EditableCardFieldGroup.examples,
      defaultText: example2?.zh ?? '',
      maxLines: 2,
    ),
    EditableCardField(
      key: EditableFieldKeys.example2En,
      label: 'Example 2 English',
      group: EditableCardFieldGroup.examples,
      defaultText: example2?.en ?? '',
      maxLines: 2,
    ),
    EditableCardField(
      key: EditableFieldKeys.mascSingular,
      label: 'Masculine singular',
      group: EditableCardFieldGroup.nounForms,
      defaultText: nounDetails.mascSingular,
    ),
    EditableCardField(
      key: EditableFieldKeys.mascPlural,
      label: 'Masculine plural',
      group: EditableCardFieldGroup.nounForms,
      defaultText: nounDetails.mascPlural,
    ),
    EditableCardField(
      key: EditableFieldKeys.femSingular,
      label: 'Feminine singular',
      group: EditableCardFieldGroup.nounForms,
      defaultText: nounDetails.femSingular,
    ),
    EditableCardField(
      key: EditableFieldKeys.femPlural,
      label: 'Feminine plural',
      group: EditableCardFieldGroup.nounForms,
      defaultText: nounDetails.femPlural,
    ),
  ];
}
