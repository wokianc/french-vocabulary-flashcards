import 'package:french_vocab_mobile/data/models/models.dart' as model;
import 'package:french_vocab_mobile/data/repositories/group_repository.dart';
import 'package:french_vocab_mobile/data/repositories/repository_base.dart';
import 'package:french_vocab_mobile/data/repositories/user_state_repository.dart';
import 'package:french_vocab_mobile/features/search/domain/global_search_models.dart';

abstract interface class GlobalSearchRepository {
  Future<List<GlobalSearchResult>> search(GlobalSearchQuery query);

  Future<void> restoreCard(GlobalSearchRestoreRequest request);
}

final class SnapshotGlobalSearchRepository implements GlobalSearchRepository {
  SnapshotGlobalSearchRepository(
    this._groupRepository, {
    Map<String, Map<String, String?>> textOverridesByCardKey =
        const <String, Map<String, String?>>{},
    Map<String, List<model.Example>> examplesByCardKey =
        const <String, List<model.Example>>{},
  })  : _textOverridesByCardKey = textOverridesByCardKey,
        _examplesByCardKey = examplesByCardKey;

  final GroupRepository _groupRepository;
  final Map<String, Map<String, String?>> _textOverridesByCardKey;
  final Map<String, List<model.Example>> _examplesByCardKey;
  final Set<String> _restoredCardKeys = <String>{};

  @override
  Future<List<GlobalSearchResult>> search(GlobalSearchQuery query) async {
    if (query.isBlank) {
      return const <GlobalSearchResult>[];
    }

    final snapshot = await _groupRepository.loadSnapshot(query.userId);
    final groupsById = {for (final group in snapshot.groups) group.id: group};
    final groupNamesByCardKey = <String, List<String>>{};
    for (final membership in snapshot.memberships) {
      final group = groupsById[membership.groupId];
      if (group == null) {
        continue;
      }
      groupNamesByCardKey
          .putIfAbsent(membership.cardKey, () => <String>[])
          .add(group.name);
    }

    final statesByCardKey = <String, model.UserCardState>{};
    for (final state in snapshot.userCardStates) {
      if (state.userId != query.userId) {
        continue;
      }
      statesByCardKey[state.cardKey] = _restoredCardKeys.contains(state.cardKey)
          ? model.UserCardState(
              userId: state.userId,
              cardKey: state.cardKey,
              familiarity: state.familiarity,
              isMastered: state.isMastered,
              isDeletedGlobal: false,
              lastStudiedAt: state.lastStudiedAt,
              updatedAt: state.updatedAt,
              syncStatus: state.syncStatus,
            )
          : state;
    }
    final removedGroupIdsByCardKey = <String, List<String>>{};
    for (final removal in snapshot.userGroupRemovals) {
      if (removal.userId != query.userId ||
          !removal.isRemoved ||
          _restoredCardKeys.contains(removal.cardKey)) {
        continue;
      }
      removedGroupIdsByCardKey
          .putIfAbsent(removal.cardKey, () => <String>[])
          .add(removal.groupId);
    }

    return _searchCards(
      query: query,
      cards: snapshot.cards.where((card) => !card.archived),
      statesByCardKey: statesByCardKey,
      groupNamesByCardKey: groupNamesByCardKey,
      removedGroupIdsByCardKey: removedGroupIdsByCardKey,
      textOverridesByCardKey: _textOverridesByCardKey,
      examplesByCardKey: _examplesByCardKey,
    );
  }

  @override
  Future<void> restoreCard(GlobalSearchRestoreRequest request) async {
    _restoredCardKeys.add(request.cardKey);
  }
}

final class SqliteGlobalSearchRepository extends RepositoryBase
    implements GlobalSearchRepository {
  SqliteGlobalSearchRepository(
    super.appDatabase, {
    UserStateRepository? userStateRepository,
  }) : _userStateRepository =
            userStateRepository ?? UserStateRepository(appDatabase);

  final UserStateRepository _userStateRepository;

  @override
  Future<List<GlobalSearchResult>> search(GlobalSearchQuery query) async {
    if (query.isBlank) {
      return const <GlobalSearchResult>[];
    }

    final db = await database;
    final cardRows = await db.query(
      'cards',
      where: 'archived = 0',
      orderBy: 'french_word COLLATE NOCASE ASC, card_key ASC',
    );
    final cards = [
      for (final row in cardRows) model.Card.fromJson(Map.of(row)),
    ];

    final stateRows = await db.query(
      'user_card_states',
      where: 'user_id = ?',
      whereArgs: [query.userId],
    );
    final statesByCardKey = {
      for (final row in stateRows)
        model.UserCardState.fromJson(Map.of(row)).cardKey:
            model.UserCardState.fromJson(Map.of(row)),
    };

    final groupRows = await db.rawQuery('''
      SELECT
        card_group_memberships.card_key AS card_key,
        vocabulary_groups.name AS group_name
      FROM card_group_memberships
      JOIN vocabulary_groups
        ON vocabulary_groups.id = card_group_memberships.group_id
      JOIN cards ON cards.card_key = card_group_memberships.card_key
      WHERE cards.archived = 0
      ORDER BY
        vocabulary_groups.sort_order ASC,
        card_group_memberships.sort_order ASC,
        vocabulary_groups.name ASC
      ''');
    final groupNamesByCardKey = <String, List<String>>{};
    for (final row in groupRows) {
      groupNamesByCardKey
          .putIfAbsent(row['card_key']! as String, () => <String>[])
          .add(row['group_name']! as String);
    }

    final removalRows = await db.query(
      'user_group_removals',
      columns: ['card_key', 'group_id'],
      where: 'user_id = ? AND is_removed = 1',
      whereArgs: [query.userId],
    );
    final removedGroupIdsByCardKey = <String, List<String>>{};
    for (final row in removalRows) {
      removedGroupIdsByCardKey
          .putIfAbsent(row['card_key']! as String, () => <String>[])
          .add(row['group_id']! as String);
    }

    final overrideRows = await db.query(
      'user_text_overrides',
      columns: ['card_key', 'field_key', 'override_text'],
      where: 'user_id = ?',
      whereArgs: [query.userId],
    );
    final textOverridesByCardKey = <String, Map<String, String?>>{};
    for (final row in overrideRows) {
      textOverridesByCardKey.putIfAbsent(
        row['card_key']! as String,
        () => <String, String?>{},
      )[row['field_key']! as String] = row['override_text'] as String?;
    }

    final exampleRows = await db.query(
      'examples',
      orderBy: 'card_key ASC, example_index ASC',
    );
    final examplesByCardKey = <String, List<model.Example>>{};
    for (final row in exampleRows) {
      final example = model.Example.fromJson(Map.of(row));
      examplesByCardKey
          .putIfAbsent(example.cardKey, () => <model.Example>[])
          .add(example);
    }

    return _searchCards(
      query: query,
      cards: cards,
      statesByCardKey: statesByCardKey,
      groupNamesByCardKey: groupNamesByCardKey,
      removedGroupIdsByCardKey: removedGroupIdsByCardKey,
      textOverridesByCardKey: textOverridesByCardKey,
      examplesByCardKey: examplesByCardKey,
    );
  }

  @override
  Future<void> restoreCard(GlobalSearchRestoreRequest request) async {
    final db = await database;
    final cardStateRows = await db.query(
      'user_card_states',
      columns: ['is_deleted_global'],
      where: 'user_id = ? AND card_key = ?',
      whereArgs: [request.userId, request.cardKey],
      limit: 1,
    );
    if (cardStateRows.isNotEmpty &&
        intToBool(cardStateRows.single['is_deleted_global'])) {
      await _userStateRepository.saveGlobalDeletion(
        userId: request.userId,
        cardKey: request.cardKey,
        isDeletedGlobal: false,
      );
    }

    final removalRows = await db.query(
      'user_group_removals',
      columns: ['group_id'],
      where: 'user_id = ? AND card_key = ? AND is_removed = 1',
      whereArgs: [request.userId, request.cardKey],
    );
    for (final row in removalRows) {
      await _userStateRepository.saveGroupRemoval(
        userId: request.userId,
        groupId: row['group_id']! as String,
        cardKey: request.cardKey,
        isRemoved: false,
      );
    }
  }
}

List<GlobalSearchResult> _searchCards({
  required GlobalSearchQuery query,
  required Iterable<model.Card> cards,
  required Map<String, model.UserCardState> statesByCardKey,
  required Map<String, List<String>> groupNamesByCardKey,
  required Map<String, List<String>> removedGroupIdsByCardKey,
  required Map<String, Map<String, String?>> textOverridesByCardKey,
  required Map<String, List<model.Example>> examplesByCardKey,
}) {
  final normalizedQuery = _normalize(query.text);
  final results = <GlobalSearchResult>[];

  for (final card in cards) {
    if (!card.cardKey.endsWith('_fr')) {
      continue;
    }
    final result = _resultForCard(
      query: query,
      normalizedQuery: normalizedQuery,
      card: card,
      state: statesByCardKey[card.cardKey],
      groupNames: groupNamesByCardKey[card.cardKey] ?? const <String>[],
      removedGroupIds:
          removedGroupIdsByCardKey[card.cardKey] ?? const <String>[],
      overrides:
          textOverridesByCardKey[card.cardKey] ?? const <String, String?>{},
      examples: examplesByCardKey[card.cardKey] ?? const <model.Example>[],
    );
    if (result != null) {
      results.add(result);
    }
  }

  results.sort((left, right) {
    final byFrench = left.frenchWord.compareTo(right.frenchWord);
    if (byFrench != 0) {
      return byFrench;
    }
    return left.cardKey.compareTo(right.cardKey);
  });
  return results;
}

GlobalSearchResult? _resultForCard({
  required GlobalSearchQuery query,
  required String normalizedQuery,
  required model.Card card,
  required model.UserCardState? state,
  required List<String> groupNames,
  required List<String> removedGroupIds,
  required Map<String, String?> overrides,
  required List<model.Example> examples,
}) {
  final frenchWord = _effective(
    overrides,
    model.EditableFieldKeys.frenchWord,
    card.frenchWord,
  );
  final zhTranslation = _effective(
    overrides,
    model.EditableFieldKeys.zhTranslation,
    card.zhTranslation,
  );
  final enTranslation = _effective(
    overrides,
    model.EditableFieldKeys.enTranslation,
    card.enTranslation,
  );
  final conceptExplanation = _effective(
    overrides,
    model.EditableFieldKeys.conceptExplanation,
    card.conceptExplanation,
  );

  final fields = <_SearchField>[
    _SearchField('card_key', card.cardKey),
    _SearchField('French', frenchWord),
    _SearchField('Chinese', zhTranslation),
    _SearchField('English', enTranslation),
    _SearchField('Concept', conceptExplanation),
    for (final example in examples) ..._exampleFields(example, overrides),
  ];
  final matched = fields
      .where((field) => field.value.trim().isNotEmpty)
      .cast<_SearchField?>()
      .firstWhere(
        (field) => _normalize(field!.value).contains(normalizedQuery),
        orElse: () => null,
      );
  if (matched == null) {
    return null;
  }

  final familiarity = state?.familiarity ?? card.initialFamiliarity;
  final isMastered = state?.isMastered ?? familiarity == 10;
  final status = _statusFor(
    isDeletedGlobal: state?.isDeletedGlobal ?? false,
    isRemoved: removedGroupIds.isNotEmpty,
    isMastered: isMastered,
  );
  final translation = switch (query.translationLanguage) {
    SearchTranslationLanguage.chinese => zhTranslation.isEmpty
        ? _fallbackTranslation(enTranslation)
        : zhTranslation,
    SearchTranslationLanguage.english => enTranslation.isEmpty
        ? _fallbackTranslation(zhTranslation)
        : enTranslation,
  };

  return GlobalSearchResult(
    cardKey: card.cardKey,
    frenchWord: frenchWord,
    translation: translation,
    groupNames: List<String>.unmodifiable(groupNames),
    familiarity: familiarity.clamp(0, 10).toInt(),
    status: status,
    matchedSnippet: _formatSnippet(matched.label, matched.value),
    removedGroupIds: List<String>.unmodifiable(removedGroupIds),
  );
}

List<_SearchField> _exampleFields(
  model.Example example,
  Map<String, String?> overrides,
) {
  final prefix = example.exampleIndex == 1 ? 'example1' : 'example2';
  return <_SearchField>[
    _SearchField(
      'Example French',
      _effective(overrides, '${prefix}_fr', example.fr),
    ),
    _SearchField(
      'Example Chinese',
      _effective(overrides, '${prefix}_zh', example.zh),
    ),
    _SearchField(
      'Example English',
      _effective(overrides, '${prefix}_en', example.en),
    ),
  ];
}

SearchCardStatus _statusFor({
  required bool isDeletedGlobal,
  required bool isRemoved,
  required bool isMastered,
}) {
  if (isDeletedGlobal) {
    return SearchCardStatus.deleted;
  }
  if (isRemoved) {
    return SearchCardStatus.removed;
  }
  if (isMastered) {
    return SearchCardStatus.mastered;
  }
  return SearchCardStatus.active;
}

String _effective(
  Map<String, String?> overrides,
  String fieldKey,
  String? base,
) {
  final override = overrides[fieldKey];
  if (override != null) {
    return override;
  }
  return base ?? '';
}

String _fallbackTranslation(String value) {
  return value.isEmpty ? 'No translation' : value;
}

String _normalize(String value) {
  return value.trim().toLowerCase();
}

String _formatSnippet(String label, String value) {
  final compact = value.trim().replaceAll(RegExp(r'\s+'), ' ');
  if (compact.length <= 96) {
    return '$label: $compact';
  }
  return '$label: ${compact.substring(0, 93)}...';
}

final class _SearchField {
  const _SearchField(this.label, this.value);

  final String label;
  final String value;
}
