import 'package:flutter_test/flutter_test.dart';
import 'package:french_vocab_mobile/data/models/models.dart' as models;
import 'package:french_vocab_mobile/data/repositories/group_repository.dart';
import 'package:french_vocab_mobile/features/recovery/application/deleted_removed_recovery_data.dart';

void main() {
  test('builds separate deleted and removed recovery sections', () {
    final data = buildDeletedRemovedRecoveryData(
      snapshot: _snapshot(),
      userId: 'user-1',
    );

    expect(data.globallyDeleted, hasLength(1));
    expect(data.globallyDeleted.single.cardKey, 'chat_fr');
    expect(data.globallyDeleted.single.sourceGroupLabel, 'Daily / Review');
    expect(data.globallyDeleted.single.familiarity, 7);

    expect(data.removedFromGroups, hasLength(1));
    expect(data.removedFromGroups.single.cardKey, 'pain_fr');
    expect(data.removedFromGroups.single.sourceGroupLabel, 'Daily');
    expect(data.removedFromGroups.single.familiarity, 3);
  });
}

GroupRepositorySnapshot _snapshot() {
  final now = DateTime.utc(2026, 5, 13);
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
      models.Card(
        cardKey: 'archive_fr',
        libraryId: 'library',
        wordType: 'noun',
        frenchWord: 'archive',
        initialFamiliarity: 0,
        archived: true,
      ),
    ],
    memberships: <models.CardGroupMembership>[
      models.CardGroupMembership(groupId: 'daily', cardKey: 'chat_fr'),
      models.CardGroupMembership(groupId: 'review', cardKey: 'chat_fr'),
      models.CardGroupMembership(groupId: 'daily', cardKey: 'pain_fr'),
      models.CardGroupMembership(groupId: 'daily', cardKey: 'archive_fr'),
    ],
    userCardStates: <models.UserCardState>[
      models.UserCardState(
        userId: 'user-1',
        cardKey: 'chat_fr',
        familiarity: 7,
        isDeletedGlobal: true,
        updatedAt: now,
      ),
      models.UserCardState(
        userId: 'user-1',
        cardKey: 'pain_fr',
        familiarity: 3,
        isDeletedGlobal: false,
        updatedAt: now,
      ),
      models.UserCardState(
        userId: 'user-2',
        cardKey: 'pain_fr',
        familiarity: 10,
        isDeletedGlobal: true,
        updatedAt: now,
      ),
      models.UserCardState(
        userId: 'user-1',
        cardKey: 'archive_fr',
        familiarity: 5,
        isDeletedGlobal: true,
        updatedAt: now,
      ),
    ],
    userGroupRemovals: <models.UserGroupRemoval>[
      models.UserGroupRemoval(
        userId: 'user-1',
        groupId: 'daily',
        cardKey: 'pain_fr',
        isRemoved: true,
        updatedAt: now,
      ),
      models.UserGroupRemoval(
        userId: 'user-2',
        groupId: 'daily',
        cardKey: 'chat_fr',
        isRemoved: true,
        updatedAt: now,
      ),
      models.UserGroupRemoval(
        userId: 'user-1',
        groupId: 'daily',
        cardKey: 'archive_fr',
        isRemoved: true,
        updatedAt: now,
      ),
    ],
    pendingSyncGroupIds: const <String>{},
    syncStatusText: 'Connected',
  );
}
