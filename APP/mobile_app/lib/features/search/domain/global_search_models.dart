import 'package:flutter/foundation.dart';

enum SearchTranslationLanguage { chinese, english }

enum SearchCardStatus { active, mastered, deleted, removed }

extension SearchCardStatusLabel on SearchCardStatus {
  String get label {
    return switch (this) {
      SearchCardStatus.active => 'Active',
      SearchCardStatus.mastered => 'Mastered',
      SearchCardStatus.deleted => 'Deleted',
      SearchCardStatus.removed => 'Removed',
    };
  }

  bool get canRestore {
    return this == SearchCardStatus.deleted || this == SearchCardStatus.removed;
  }
}

@immutable
final class GlobalSearchQuery {
  const GlobalSearchQuery({
    required this.userId,
    required this.text,
    this.translationLanguage = SearchTranslationLanguage.chinese,
  });

  final String userId;
  final String text;
  final SearchTranslationLanguage translationLanguage;

  bool get isBlank => text.trim().isEmpty;
}

@immutable
final class GlobalSearchResult {
  const GlobalSearchResult({
    required this.cardKey,
    required this.frenchWord,
    required this.translation,
    required this.groupNames,
    required this.familiarity,
    required this.status,
    required this.matchedSnippet,
    this.removedGroupIds = const <String>[],
  });

  final String cardKey;
  final String frenchWord;
  final String translation;
  final List<String> groupNames;
  final int familiarity;
  final SearchCardStatus status;
  final String matchedSnippet;
  final List<String> removedGroupIds;

  bool get canRestore => status.canRestore;

  String get groupLabel {
    if (groupNames.isEmpty) {
      return 'No group';
    }
    return groupNames.join(' · ');
  }

  String get familiarityLabel => 'Familiarity $familiarity/10';
}

@immutable
final class GlobalSearchRestoreRequest {
  const GlobalSearchRestoreRequest({
    required this.userId,
    required this.cardKey,
  });

  final String userId;
  final String cardKey;
}
