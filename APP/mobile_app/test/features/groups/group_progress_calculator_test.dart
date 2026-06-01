import 'package:flutter_test/flutter_test.dart';
import 'package:french_vocab_mobile/data/models/models.dart';
import 'package:french_vocab_mobile/data/repositories/group_repository.dart';
import 'package:french_vocab_mobile/features/groups/application/group_progress_calculator.dart';

void main() {
  group('GroupProgressCalculator', () {
    const calculator = GroupProgressCalculator();
    final now = DateTime.utc(2026, 5, 13);

    test('calculates progress from user state and excludes deleted cards', () {
      final data = calculator.calculate(
        userId: 'user-1',
        snapshot: _snapshot(
          now: now,
          groups: <VocabularyGroup>[
            VocabularyGroup(
              id: 'daily',
              libraryId: 'library',
              name: 'Daily',
              sortOrder: 1,
            ),
          ],
          cards: <Card>[
            Card(
              cardKey: 'chat_fr',
              libraryId: 'library',
              wordType: 'noun',
              frenchWord: 'chat',
              initialFamiliarity: 0,
              archived: false,
            ),
            Card(
              cardKey: 'pain_fr',
              libraryId: 'library',
              wordType: 'noun',
              frenchWord: 'pain',
              initialFamiliarity: 3,
              archived: false,
            ),
            Card(
              cardKey: 'livre_fr',
              libraryId: 'library',
              wordType: 'noun',
              frenchWord: 'livre',
              initialFamiliarity: 0,
              archived: false,
            ),
          ],
          memberships: <CardGroupMembership>[
            CardGroupMembership(groupId: 'daily', cardKey: 'chat_fr'),
            CardGroupMembership(groupId: 'daily', cardKey: 'pain_fr'),
            CardGroupMembership(groupId: 'daily', cardKey: 'livre_fr'),
          ],
          userCardStates: <UserCardState>[
            _state(
              now: now,
              cardKey: 'chat_fr',
              familiarity: 6,
            ),
            _state(
              now: now,
              cardKey: 'livre_fr',
              familiarity: 9,
              isDeletedGlobal: true,
            ),
          ],
        ),
      );

      expect(data.hasLibrary, isTrue);
      expect(data.groups.single.visibleCardCount, 2);
      expect(data.groups.single.progressPercent, 45.0);
      expect(data.groups.single.progressLabel, '45.0%');
    });

    test('uses shared card familiarity across groups', () {
      final data = calculator.calculate(
        userId: 'user-1',
        snapshot: _snapshot(
          now: now,
          groups: <VocabularyGroup>[
            VocabularyGroup(
              id: 'daily',
              libraryId: 'library',
              name: 'Daily',
              sortOrder: 1,
            ),
            VocabularyGroup(
              id: 'review',
              libraryId: 'library',
              name: 'Review',
              sortOrder: 2,
            ),
          ],
          cards: <Card>[
            Card(
              cardKey: 'chat_fr',
              libraryId: 'library',
              wordType: 'noun',
              frenchWord: 'chat',
              initialFamiliarity: 0,
              archived: false,
            ),
          ],
          memberships: <CardGroupMembership>[
            CardGroupMembership(groupId: 'daily', cardKey: 'chat_fr'),
            CardGroupMembership(groupId: 'review', cardKey: 'chat_fr'),
          ],
          userCardStates: <UserCardState>[
            _state(
              now: now,
              cardKey: 'chat_fr',
              familiarity: 7,
            ),
          ],
        ),
      );

      expect(data.groups[0].progressLabel, '70.0%');
      expect(data.groups[1].progressLabel, '70.0%');
    });

    test('applies group-specific removals only to the selected group', () {
      final data = calculator.calculate(
        userId: 'user-1',
        snapshot: _snapshot(
          now: now,
          groups: <VocabularyGroup>[
            VocabularyGroup(
              id: 'daily',
              libraryId: 'library',
              name: 'Daily',
              sortOrder: 1,
            ),
            VocabularyGroup(
              id: 'review',
              libraryId: 'library',
              name: 'Review',
              sortOrder: 2,
            ),
          ],
          cards: <Card>[
            Card(
              cardKey: 'chat_fr',
              libraryId: 'library',
              wordType: 'noun',
              frenchWord: 'chat',
              initialFamiliarity: 5,
              archived: false,
            ),
          ],
          memberships: <CardGroupMembership>[
            CardGroupMembership(groupId: 'daily', cardKey: 'chat_fr'),
            CardGroupMembership(groupId: 'review', cardKey: 'chat_fr'),
          ],
          userGroupRemovals: <UserGroupRemoval>[
            UserGroupRemoval(
              userId: 'user-1',
              groupId: 'daily',
              cardKey: 'chat_fr',
              isRemoved: true,
              updatedAt: now,
            ),
          ],
        ),
      );

      expect(data.groups[0].visibleCardCount, 0);
      expect(data.groups[0].progressLabel, '0.0%');
      expect(data.groups[0].isEnabled, isFalse);
      expect(data.groups[1].visibleCardCount, 1);
      expect(data.groups[1].progressLabel, '50.0%');
    });

    test('returns an empty dashboard when no library is downloaded', () {
      final data = calculator.calculate(
        userId: 'user-1',
        snapshot: const GroupRepositorySnapshot(
          library: null,
          groups: <VocabularyGroup>[],
          cards: <Card>[],
          memberships: <CardGroupMembership>[],
          userCardStates: <UserCardState>[],
          userGroupRemovals: <UserGroupRemoval>[],
          pendingSyncGroupIds: <String>{},
          syncStatusText: 'Server offline · Local mode',
        ),
      );

      expect(data.hasLibrary, isFalse);
      expect(data.groups, isEmpty);
      expect(data.libraryName, 'French Vocabulary');
    });
  });
}

GroupRepositorySnapshot _snapshot({
  required DateTime now,
  required List<VocabularyGroup> groups,
  required List<Card> cards,
  required List<CardGroupMembership> memberships,
  List<UserCardState> userCardStates = const <UserCardState>[],
  List<UserGroupRemoval> userGroupRemovals = const <UserGroupRemoval>[],
}) {
  return GroupRepositorySnapshot(
    library: Library(
      id: 'library',
      version: 'test',
      name: 'French Nouns',
      createdAt: now,
      updatedAt: now,
    ),
    groups: groups,
    cards: cards,
    memberships: memberships,
    userCardStates: userCardStates,
    userGroupRemovals: userGroupRemovals,
    pendingSyncGroupIds: const <String>{},
    syncStatusText: 'Connected · Synced',
  );
}

UserCardState _state({
  required DateTime now,
  required String cardKey,
  required int familiarity,
  bool isDeletedGlobal = false,
}) {
  return UserCardState(
    userId: 'user-1',
    cardKey: cardKey,
    familiarity: familiarity,
    isMastered: familiarity == 10,
    isDeletedGlobal: isDeletedGlobal,
    updatedAt: now,
    syncStatus: SyncStatus.synced,
  );
}
