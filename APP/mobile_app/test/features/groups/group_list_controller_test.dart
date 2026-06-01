import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:french_vocab_mobile/data/models/models.dart' as models;
import 'package:french_vocab_mobile/data/repositories/group_repository.dart';
import 'package:french_vocab_mobile/features/groups/application/group_list_controller.dart';

void main() {
  group('GroupListController', () {
    test('ignores repository completion after dispose', () async {
      final repository = _PendingGroupRepository();
      final controller = GroupListController(
        groupRepository: repository,
        userId: 'local-user',
      );

      final loadFuture = controller.load();
      controller.dispose();
      repository.completeNext(_snapshot(libraryName: 'French Nouns'));

      await expectLater(loadFuture, completes);
    });

    test('keeps the newest load result when older load completes later',
        () async {
      final repository = _PendingGroupRepository();
      final controller = GroupListController(
        groupRepository: repository,
        userId: 'local-user',
      );
      addTearDown(controller.dispose);

      final olderLoad = controller.load();
      final newerLoad = controller.load();

      repository.completeLatest(_snapshot(libraryName: 'Current Library'));
      await newerLoad;

      expect(controller.state, isA<GroupListLoaded>());
      expect(
        (controller.state as GroupListLoaded).data.libraryName,
        'Current Library',
      );

      repository.completeNext(_emptySnapshot());
      await olderLoad;

      expect(controller.state, isA<GroupListLoaded>());
      expect(
        (controller.state as GroupListLoaded).data.libraryName,
        'Current Library',
      );
    });
  });
}

class _PendingGroupRepository implements GroupRepository {
  final _pending = <Completer<GroupRepositorySnapshot>>[];

  @override
  Future<GroupRepositorySnapshot> loadSnapshot(String userId) {
    final completer = Completer<GroupRepositorySnapshot>();
    _pending.add(completer);
    return completer.future;
  }

  void completeNext(GroupRepositorySnapshot snapshot) {
    final completer = _pending.removeAt(0);
    completer.complete(snapshot);
  }

  void completeLatest(GroupRepositorySnapshot snapshot) {
    final completer = _pending.removeLast();
    completer.complete(snapshot);
  }
}

GroupRepositorySnapshot _snapshot({required String libraryName}) {
  final now = DateTime.utc(2026, 5, 13);
  return GroupRepositorySnapshot(
    library: models.Library(
      id: 'library',
      version: 'test',
      name: libraryName,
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
    ],
    cards: <models.Card>[
      models.Card(
        cardKey: 'chat_fr',
        libraryId: 'library',
        wordType: 'noun',
        frenchWord: 'chat',
        initialFamiliarity: 4,
        archived: false,
      ),
    ],
    memberships: <models.CardGroupMembership>[
      models.CardGroupMembership(groupId: 'daily', cardKey: 'chat_fr'),
    ],
    userCardStates: const <models.UserCardState>[],
    userGroupRemovals: const <models.UserGroupRemoval>[],
    pendingSyncGroupIds: const <String>{},
    syncStatusText: 'Connected',
  );
}

GroupRepositorySnapshot _emptySnapshot() {
  return const GroupRepositorySnapshot(
    library: null,
    groups: <models.VocabularyGroup>[],
    cards: <models.Card>[],
    memberships: <models.CardGroupMembership>[],
    userCardStates: <models.UserCardState>[],
    userGroupRemovals: <models.UserGroupRemoval>[],
    pendingSyncGroupIds: <String>{},
    syncStatusText: 'Offline',
  );
}
