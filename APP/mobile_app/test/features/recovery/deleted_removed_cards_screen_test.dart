import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:french_vocab_mobile/app/app.dart';
import 'package:french_vocab_mobile/app/app_state.dart';
import 'package:french_vocab_mobile/app/router.dart';
import 'package:french_vocab_mobile/core/design/noun_gender.dart';
import 'package:french_vocab_mobile/data/models/models.dart' as models;
import 'package:french_vocab_mobile/data/repositories/group_repository.dart';
import 'package:french_vocab_mobile/features/learning/domain/flashcard_content.dart';
import 'package:french_vocab_mobile/features/recovery/data/card_recovery_actions.dart';

void main() {
  testWidgets('restores globally deleted and group-removed cards', (
    tester,
  ) async {
    final store = _MutableRecoveryStore();
    final controller = AppStateController.readyForTesting();

    await tester.pumpWidget(
      FrenchVocabularyApp(
        appStateController: controller,
        initialLocation: AppRoutes.deleted,
        groupRepository: store,
        cardRecoveryActions: store,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Globally deleted cards'), findsOneWidget);
    expect(find.text('Removed from group cards'), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('restore-global-chat_fr')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('restore-group-daily-pain_fr')),
      findsOneWidget,
    );

    await tester.tap(
      find.byKey(const ValueKey<String>('restore-global-chat_fr')),
    );
    await tester.pumpAndSettle();

    expect(store.isChatDeleted, isFalse);
    expect(
      find.byKey(const ValueKey<String>('restore-global-chat_fr')),
      findsNothing,
    );
    expect(find.text('No globally deleted cards.'), findsOneWidget);

    await tester.tap(
      find.byKey(const ValueKey<String>('restore-group-daily-pain_fr')),
    );
    await tester.pumpAndSettle();

    expect(store.isPainRemovedFromDaily, isFalse);
    expect(
      find.byKey(const ValueKey<String>('restore-group-daily-pain_fr')),
      findsNothing,
    );
    expect(find.text('No group-removed cards.'), findsOneWidget);
  });

  testWidgets('learning card delete menu targets current card for both modes', (
    tester,
  ) async {
    final store = _MutableRecoveryStore(
      isChatDeleted: false,
      isPainRemovedFromDaily: false,
    );

    await _pumpLearningRecoveryApp(tester, store);

    await tester.tap(
      find.byKey(const ValueKey<String>('learning-edit-menu')),
    );
    await tester.pumpAndSettle();

    expect(find.text('Edit card text'), findsOneWidget);
    expect(find.text('Remove from this group'), findsOneWidget);
    expect(find.text('Delete from all groups'), findsOneWidget);
    expect(find.text('Cancel'), findsOneWidget);

    await tester.tap(find.text('Remove from this group'));
    await tester.pumpAndSettle();

    expect(store.groupRemovalCalls.single.cardKey, 'pain_fr');
    expect(store.groupRemovalCalls.single.groupId, 'daily');
    expect(store.groupRemovalCalls.single.isRemoved, isTrue);
    expect(store.isPainRemovedFromDaily, isTrue);

    final globalStore = _MutableRecoveryStore(
      isChatDeleted: false,
      isPainRemovedFromDaily: false,
    );
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    await _pumpLearningRecoveryApp(tester, globalStore);

    await tester.tap(
      find.byKey(const ValueKey<String>('learning-edit-menu')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete from all groups'));
    await tester.pumpAndSettle();

    expect(globalStore.globalDeletionCalls.single.cardKey, 'pain_fr');
    expect(globalStore.globalDeletionCalls.single.isDeletedGlobal, isTrue);
    expect(globalStore.isPainDeleted, isTrue);
  });
}

Future<void> _pumpLearningRecoveryApp(
  WidgetTester tester,
  _MutableRecoveryStore store,
) async {
  final controller = AppStateController.readyForTesting();
  addTearDown(controller.dispose);

  await tester.pumpWidget(
    FrenchVocabularyApp(
      appStateController: controller,
      initialLocation: AppRoutes.learning('daily', groupName: 'Daily'),
      groupRepository: store,
      cardRecoveryActions: store,
      flashcardContentRepository: const _PainFlashcardContentRepository(),
    ),
  );
  await tester.pumpAndSettle();
}

final class _PainFlashcardContentRepository
    implements FlashcardContentRepository {
  const _PainFlashcardContentRepository();

  @override
  Future<List<FlashcardContent>> cardsForGroup({
    required String groupId,
    required String groupName,
  }) async {
    return <FlashcardContent>[
      FlashcardContent(
        cardKey: 'pain_fr',
        groupId: groupId,
        groupName: groupName,
        frenchWord: 'pain',
        gender: NounGender.masculine,
        zhTranslation: 'bread',
        enTranslation: 'bread',
        initialFamiliarity: 3,
      ),
    ];
  }
}

final class _MutableRecoveryStore
    implements GroupRepository, CardRecoveryActions {
  _MutableRecoveryStore({
    this.isChatDeleted = true,
    this.isPainRemovedFromDaily = true,
  });

  bool isChatDeleted;
  bool isPainDeleted = false;
  bool isChatRemovedFromDaily = false;
  bool isPainRemovedFromDaily;

  final List<_GlobalDeletionCall> globalDeletionCalls = <_GlobalDeletionCall>[];
  final List<_GroupRemovalCall> groupRemovalCalls = <_GroupRemovalCall>[];

  @override
  Future<GroupRepositorySnapshot> loadSnapshot(String userId) async {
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
      ],
      memberships: <models.CardGroupMembership>[
        models.CardGroupMembership(
          groupId: 'daily',
          cardKey: 'chat_fr',
          sortOrder: 1,
        ),
        models.CardGroupMembership(
          groupId: 'daily',
          cardKey: 'pain_fr',
          sortOrder: 2,
        ),
        models.CardGroupMembership(
          groupId: 'review',
          cardKey: 'chat_fr',
          sortOrder: 1,
        ),
      ],
      userCardStates: <models.UserCardState>[
        models.UserCardState(
          userId: userId,
          cardKey: 'chat_fr',
          familiarity: 7,
          isDeletedGlobal: isChatDeleted,
          updatedAt: now,
        ),
        models.UserCardState(
          userId: userId,
          cardKey: 'pain_fr',
          familiarity: 3,
          isDeletedGlobal: isPainDeleted,
          updatedAt: now,
        ),
      ],
      userGroupRemovals: <models.UserGroupRemoval>[
        if (isChatRemovedFromDaily)
          models.UserGroupRemoval(
            userId: userId,
            groupId: 'daily',
            cardKey: 'chat_fr',
            isRemoved: true,
            updatedAt: now,
          ),
        if (isPainRemovedFromDaily)
          models.UserGroupRemoval(
            userId: userId,
            groupId: 'daily',
            cardKey: 'pain_fr',
            isRemoved: true,
            updatedAt: now,
          ),
      ],
      pendingSyncGroupIds: const <String>{},
      syncStatusText: 'Connected',
    );
  }

  @override
  Future<void> saveGlobalDeletion({
    required String userId,
    required String cardKey,
    required bool isDeletedGlobal,
    DateTime? updatedAt,
  }) async {
    globalDeletionCalls.add(
      _GlobalDeletionCall(cardKey: cardKey, isDeletedGlobal: isDeletedGlobal),
    );
    if (cardKey == 'chat_fr') {
      isChatDeleted = isDeletedGlobal;
    }
    if (cardKey == 'pain_fr') {
      isPainDeleted = isDeletedGlobal;
    }
  }

  @override
  Future<void> saveGroupRemoval({
    required String userId,
    required String groupId,
    required String cardKey,
    required bool isRemoved,
    DateTime? updatedAt,
  }) async {
    groupRemovalCalls.add(
      _GroupRemovalCall(
        groupId: groupId,
        cardKey: cardKey,
        isRemoved: isRemoved,
      ),
    );
    if (groupId == 'daily' && cardKey == 'chat_fr') {
      isChatRemovedFromDaily = isRemoved;
    }
    if (groupId == 'daily' && cardKey == 'pain_fr') {
      isPainRemovedFromDaily = isRemoved;
    }
  }
}

final class _GlobalDeletionCall {
  const _GlobalDeletionCall({
    required this.cardKey,
    required this.isDeletedGlobal,
  });

  final String cardKey;
  final bool isDeletedGlobal;
}

final class _GroupRemovalCall {
  const _GroupRemovalCall({
    required this.groupId,
    required this.cardKey,
    required this.isRemoved,
  });

  final String groupId;
  final String cardKey;
  final bool isRemoved;
}
