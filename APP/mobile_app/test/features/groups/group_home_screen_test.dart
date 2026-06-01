import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:french_vocab_mobile/app/app.dart';
import 'package:french_vocab_mobile/data/models/models.dart' as models;
import 'package:french_vocab_mobile/data/repositories/group_repository.dart';
import 'package:french_vocab_mobile/features/learning/data/mock_flashcard_content_repository.dart';

void main() {
  group('GroupHomeScreen', () {
    testWidgets('renders empty library state', (tester) async {
      await tester.pumpWidget(
        FrenchVocabularyApp(
          groupRepository: _FakeGroupRepository(
            snapshot: const GroupRepositorySnapshot(
              library: null,
              groups: <models.VocabularyGroup>[],
              cards: <models.Card>[],
              memberships: <models.CardGroupMembership>[],
              userCardStates: <models.UserCardState>[],
              userGroupRemovals: <models.UserGroupRemoval>[],
              pendingSyncGroupIds: <String>{},
              syncStatusText: 'Server offline · Local mode',
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('French Vocabulary'), findsOneWidget);
      expect(find.text('No vocabulary library found.'), findsOneWidget);
      expect(
        find.text('Connect to your local server to download one.'),
        findsOneWidget,
      );
      expect(find.byTooltip('Settings'), findsOneWidget);
    });

    testWidgets('renders progress, active counts, and empty group state', (
      tester,
    ) async {
      await tester.pumpWidget(
        FrenchVocabularyApp(
          groupRepository: _FakeGroupRepository(snapshot: _loadedSnapshot()),
          flashcardContentRepository: const MockFlashcardContentRepository(),
        ),
      );
      await tester.pump();

      expect(find.text('French Nouns'), findsOneWidget);
      expect(find.text('Connected · Synced'), findsOneWidget);
      expect(find.text('Daily'), findsOneWidget);
      expect(find.text('2 active cards'), findsOneWidget);
      expect(find.text('65.0%'), findsOneWidget);
      expect(find.text('Review'), findsOneWidget);
      expect(find.text('No active cards in this group.'), findsOneWidget);
      expect(find.text('0.0%'), findsOneWidget);
      expect(find.text('Pending sync'), findsOneWidget);
    });

    testWidgets('group rows expose single accessible summaries', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();

      await tester.pumpWidget(
        FrenchVocabularyApp(
          groupRepository: _FakeGroupRepository(snapshot: _loadedSnapshot()),
          flashcardContentRepository: const MockFlashcardContentRepository(),
        ),
      );
      await tester.pump();

      expect(
        tester.getSemantics(
          find.bySemanticsLabel('Daily, 2 active cards, 65.0%'),
        ),
        matchesSemantics(
          label: 'Daily, 2 active cards, 65.0%',
          isButton: true,
          hasEnabledState: true,
          isEnabled: true,
          hasTapAction: true,
        ),
      );
      semantics.dispose();
    });

    testWidgets('opens learning screen for enabled group only', (tester) async {
      await tester.pumpWidget(
        FrenchVocabularyApp(
          groupRepository: _FakeGroupRepository(snapshot: _loadedSnapshot()),
          flashcardContentRepository: const MockFlashcardContentRepository(),
        ),
      );
      await tester.pump();

      await tester.tap(find.text('Review'));
      await tester.pumpAndSettle();
      expect(find.text('Learning'), findsNothing);

      await tester.tap(find.text('Daily'));
      await tester.pumpAndSettle();
      expect(find.text('chat'), findsWidgets);
      expect(
        find.byKey(const ValueKey<String>('m10-translation-text')),
        findsWidgets,
      );

      await tester.tap(
        find.byKey(const ValueKey<String>('learning-back-sync-first')),
      );
      await tester.pumpAndSettle();
      expect(find.text('French Nouns'), findsOneWidget);
    });

    testWidgets('settings icon opens settings shell', (tester) async {
      await tester.pumpWidget(
        FrenchVocabularyApp(
          groupRepository: _FakeGroupRepository(snapshot: _loadedSnapshot()),
        ),
      );
      await tester.pump();

      await tester.tap(find.byTooltip('Settings'));
      await tester.pumpAndSettle();

      expect(find.text('Settings'), findsOneWidget);
    });

    testWidgets('fits a compact iPhone portrait viewport without overflow', (
      tester,
    ) async {
      final previousOnError = FlutterError.onError;
      final errors = <FlutterErrorDetails>[];
      FlutterError.onError = errors.add;
      addTearDown(() {
        FlutterError.onError = previousOnError;
      });

      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        FrenchVocabularyApp(
          groupRepository: _FakeGroupRepository(snapshot: _loadedSnapshot()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('French Nouns'), findsOneWidget);
      expect(find.text('Daily'), findsOneWidget);
      expect(find.text('65.0%'), findsOneWidget);
      expect(
        errors.where((error) {
          return error.exceptionAsString().contains('overflowed');
        }),
        isEmpty,
      );
    });
  });
}

GroupRepositorySnapshot _loadedSnapshot() {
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
        initialFamiliarity: 0,
        archived: false,
      ),
      models.Card(
        cardKey: 'pain_fr',
        libraryId: 'library',
        wordType: 'noun',
        frenchWord: 'pain',
        initialFamiliarity: 0,
        archived: false,
      ),
    ],
    memberships: <models.CardGroupMembership>[
      models.CardGroupMembership(groupId: 'daily', cardKey: 'chat_fr'),
      models.CardGroupMembership(groupId: 'daily', cardKey: 'pain_fr'),
      models.CardGroupMembership(groupId: 'review', cardKey: 'pain_fr'),
    ],
    userCardStates: <models.UserCardState>[
      models.UserCardState(
        userId: 'local-user',
        cardKey: 'chat_fr',
        familiarity: 8,
        isMastered: false,
        isDeletedGlobal: false,
        updatedAt: now,
        syncStatus: models.SyncStatus.pending,
      ),
      models.UserCardState(
        userId: 'local-user',
        cardKey: 'pain_fr',
        familiarity: 5,
        isMastered: false,
        isDeletedGlobal: false,
        updatedAt: now,
        syncStatus: models.SyncStatus.synced,
      ),
    ],
    userGroupRemovals: <models.UserGroupRemoval>[
      models.UserGroupRemoval(
        userId: 'local-user',
        groupId: 'review',
        cardKey: 'pain_fr',
        isRemoved: true,
        updatedAt: now,
      ),
    ],
    pendingSyncGroupIds: const <String>{},
    syncStatusText: 'Connected · Synced',
  );
}

class _FakeGroupRepository implements GroupRepository {
  const _FakeGroupRepository({required this.snapshot});

  final GroupRepositorySnapshot snapshot;

  @override
  Future<GroupRepositorySnapshot> loadSnapshot(String userId) async {
    return snapshot;
  }
}
