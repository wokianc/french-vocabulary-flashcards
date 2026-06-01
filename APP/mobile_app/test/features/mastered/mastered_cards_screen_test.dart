import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:french_vocab_mobile/app/app.dart';
import 'package:french_vocab_mobile/data/models/models.dart' as models;
import 'package:french_vocab_mobile/data/repositories/group_repository.dart';

void main() {
  group('MasteredCardsScreen', () {
    testWidgets('lists only non-deleted mastered French noun cards', (
      tester,
    ) async {
      await tester.pumpWidget(
        FrenchVocabularyApp(
          groupRepository: _MutableGroupRepository(snapshot: _snapshot()),
          initialLocation: '/mastered',
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Mastered Cards'), findsOneWidget);
      expect(find.text('ami'), findsOneWidget);
      expect(find.textContaining('friend'), findsOneWidget);
      expect(find.text('pain'), findsNothing);
      expect(find.text('chat'), findsNothing);
      expect(find.text('Last studied: 2026-05-13'), findsOneWidget);
    });

    testWidgets('filters mastered cards by group and search query', (
      tester,
    ) async {
      await tester.pumpWidget(
        FrenchVocabularyApp(
          groupRepository: _MutableGroupRepository(snapshot: _snapshot()),
          initialLocation: '/mastered',
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(ChoiceChip, 'Review'));
      await tester.pumpAndSettle();
      expect(find.text('ami'), findsOneWidget);
      expect(find.text('livre'), findsNothing);

      await tester.enterText(
        find.byKey(const ValueKey<String>('mastered-search')),
        'friend',
      );
      await tester.pumpAndSettle();
      expect(find.text('ami'), findsOneWidget);

      await tester.enterText(
        find.byKey(const ValueKey<String>('mastered-search')),
        'book',
      );
      await tester.pumpAndSettle();
      expect(find.text('ami'), findsNothing);
      expect(find.text('No mastered cards.'), findsOneWidget);
    });

    testWidgets('re-rating below 10 moves a mastered card out of the list', (
      tester,
    ) async {
      final repository = _MutableGroupRepository(snapshot: _snapshot());

      await tester.pumpWidget(
        FrenchVocabularyApp(
          groupRepository: repository,
          initialLocation: '/mastered',
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Open full card').first);
      await tester.pumpAndSettle();
      expect(find.text('Full Card'), findsOneWidget);
      expect(find.text('ami'), findsOneWidget);

      await tester.tap(find.text('8'));
      await tester.pumpAndSettle();

      expect(repository.lastUpdatedCardKey, 'ami_fr');
      expect(repository.lastUpdatedFamiliarity, 8);
      expect(find.text('Mastered Cards'), findsOneWidget);
      expect(find.text('ami'), findsNothing);
    });
  });
}

class _MutableGroupRepository
    implements GroupRepository, CardFamiliarityUpdater {
  _MutableGroupRepository({required GroupRepositorySnapshot snapshot})
      : _snapshot = snapshot;

  GroupRepositorySnapshot _snapshot;
  String? lastUpdatedCardKey;
  int? lastUpdatedFamiliarity;

  @override
  Future<GroupRepositorySnapshot> loadSnapshot(String userId) async {
    return _snapshot;
  }

  @override
  Future<void> setCardFamiliarity({
    required String userId,
    required String cardKey,
    required int familiarity,
    DateTime? updatedAt,
  }) async {
    lastUpdatedCardKey = cardKey;
    lastUpdatedFamiliarity = familiarity;
    final timestamp = updatedAt ?? DateTime.utc(2026, 5, 13);
    final states = <models.UserCardState>[
      for (final state in _snapshot.userCardStates)
        if (state.userId == userId && state.cardKey == cardKey)
          models.UserCardState(
            userId: userId,
            cardKey: cardKey,
            familiarity: familiarity,
            isDeletedGlobal: state.isDeletedGlobal,
            lastStudiedAt: timestamp,
            updatedAt: timestamp,
            syncStatus: models.SyncStatus.pending,
          )
        else
          state,
    ];
    _snapshot = GroupRepositorySnapshot(
      library: _snapshot.library,
      groups: _snapshot.groups,
      cards: _snapshot.cards,
      memberships: _snapshot.memberships,
      userCardStates: states,
      userGroupRemovals: _snapshot.userGroupRemovals,
      pendingSyncGroupIds: _snapshot.pendingSyncGroupIds,
      syncStatusText: '1 changes waiting to sync',
    );
  }
}

GroupRepositorySnapshot _snapshot() {
  final now = DateTime.utc(2026, 5, 13);
  final yesterday = DateTime.utc(2026, 5, 12);
  return GroupRepositorySnapshot(
    library: models.Library(
      id: 'library',
      version: 'test',
      name: 'French Nouns',
      createdAt: now,
      updatedAt: now,
    ),
    groups: <models.VocabularyGroup>[
      models.VocabularyGroup(
        id: 'daily',
        libraryId: 'library',
        name: 'Daily',
        sortOrder: 1,
      ),
      models.VocabularyGroup(
        id: 'review',
        libraryId: 'library',
        name: 'Review',
        sortOrder: 2,
      ),
    ],
    cards: <models.Card>[
      models.Card(
        cardKey: 'livre_fr',
        libraryId: 'library',
        wordType: 'noun',
        frenchWord: 'livre',
        zhTranslation: '书',
        enTranslation: 'book',
        initialFamiliarity: 0,
        archived: false,
      ),
      models.Card(
        cardKey: 'ami_fr',
        libraryId: 'library',
        wordType: 'noun',
        frenchWord: 'ami',
        zhTranslation: '朋友',
        enTranslation: 'friend',
        initialFamiliarity: 0,
        archived: false,
      ),
      models.Card(
        cardKey: 'chat_fr',
        libraryId: 'library',
        wordType: 'noun',
        frenchWord: 'chat',
        zhTranslation: '猫',
        enTranslation: 'cat',
        initialFamiliarity: 0,
        archived: false,
      ),
      models.Card(
        cardKey: 'pain_fr',
        libraryId: 'library',
        wordType: 'noun',
        frenchWord: 'pain',
        zhTranslation: '面包',
        enTranslation: 'bread',
        initialFamiliarity: 0,
        archived: false,
      ),
    ],
    memberships: <models.CardGroupMembership>[
      models.CardGroupMembership(groupId: 'daily', cardKey: 'livre_fr'),
      models.CardGroupMembership(groupId: 'review', cardKey: 'ami_fr'),
      models.CardGroupMembership(groupId: 'daily', cardKey: 'chat_fr'),
      models.CardGroupMembership(groupId: 'daily', cardKey: 'pain_fr'),
    ],
    userCardStates: <models.UserCardState>[
      models.UserCardState(
        userId: 'local-user',
        cardKey: 'livre_fr',
        familiarity: 10,
        isDeletedGlobal: false,
        lastStudiedAt: yesterday,
        updatedAt: now,
      ),
      models.UserCardState(
        userId: 'local-user',
        cardKey: 'ami_fr',
        familiarity: 10,
        isDeletedGlobal: false,
        lastStudiedAt: now,
        updatedAt: now,
      ),
      models.UserCardState(
        userId: 'local-user',
        cardKey: 'chat_fr',
        familiarity: 8,
        isDeletedGlobal: false,
        updatedAt: now,
      ),
      models.UserCardState(
        userId: 'local-user',
        cardKey: 'pain_fr',
        familiarity: 10,
        isDeletedGlobal: true,
        updatedAt: now,
      ),
    ],
    userGroupRemovals: const <models.UserGroupRemoval>[],
    pendingSyncGroupIds: const <String>{},
    syncStatusText: 'Connected · Synced',
  );
}
