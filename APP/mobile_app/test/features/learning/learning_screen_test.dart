import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:french_vocab_mobile/app/app_providers.dart';
import 'package:french_vocab_mobile/core/design/design.dart';
import 'package:french_vocab_mobile/data/models/models.dart' as models;
import 'package:french_vocab_mobile/data/repositories/group_repository.dart';
import 'package:french_vocab_mobile/features/learning/application/learning_session_controller.dart';
import 'package:french_vocab_mobile/features/learning/presentation/learning_placeholder_screen.dart';

void main() {
  testWidgets('M12 screen saves score and advances with fixed bottom buttons', (
    tester,
  ) async {
    final committer = _RecordingCommitter();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          groupRepositoryProvider.overrideWithValue(
            _FakeGroupRepository(_snapshot()),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.navyTheme(),
          home: Scaffold(
            backgroundColor: AppColors.appBackgroundNavy,
            body: LearningPlaceholderScreen(
              group: const LearningGroupRouteArgument(
                groupId: 'daily',
                groupName: 'Daily',
              ),
              committer: committer,
              transitionDuration: const Duration(milliseconds: 320),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Learning'), findsOneWidget);
    expect(find.text('pain'), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('familiarity-row-1')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('familiarity-row-2')),
      findsOneWidget,
    );

    await tester.tap(find.text('10'));
    await tester.pump();

    expect(committer.commits, hasLength(1));
    expect(committer.commits.single.cardKey, 'pain_fr');
    expect(committer.commits.single.familiarity, 10);
    expect(find.byType(AlertDialog), findsNothing);

    await tester.pump(const Duration(milliseconds: 160));
    expect(find.text('chat'), findsOneWidget);

    await tester.pumpAndSettle();
    expect(find.text('pain'), findsNothing);
    expect(find.text('chat'), findsOneWidget);
  });

  testWidgets('M12 screen ignores rapid repeat taps during transition', (
    tester,
  ) async {
    final committer = _RecordingCommitter();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          groupRepositoryProvider.overrideWithValue(
            _FakeGroupRepository(_snapshot()),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.navyTheme(),
          home: Scaffold(
            backgroundColor: AppColors.appBackgroundNavy,
            body: LearningPlaceholderScreen(
              group: const LearningGroupRouteArgument(
                groupId: 'daily',
                groupName: 'Daily',
              ),
              committer: committer,
              transitionDuration: const Duration(milliseconds: 320),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('9'));
    await tester.pump();
    await tester.tap(find.text('8'));
    await tester.pump();

    expect(committer.commits, hasLength(1));
    expect(committer.commits.single.familiarity, 9);
    expect(find.text('chat'), findsOneWidget);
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
    ],
    cards: <models.Card>[_card('chat_fr', 'chat'), _card('pain_fr', 'pain')],
    memberships: const <models.CardGroupMembership>[
      models.CardGroupMembership(groupId: 'daily', cardKey: 'chat_fr'),
      models.CardGroupMembership(groupId: 'daily', cardKey: 'pain_fr'),
    ],
    userCardStates: <models.UserCardState>[
      _state('chat_fr', 3, now),
      _state('pain_fr', 1, now),
    ],
    userGroupRemovals: const <models.UserGroupRemoval>[],
    pendingSyncGroupIds: const <String>{},
    syncStatusText: 'Connected',
  );
}

models.Card _card(String cardKey, String word) {
  return models.Card(
    cardKey: cardKey,
    libraryId: 'library',
    wordType: models.WordTypes.noun,
    frenchWord: word,
    initialFamiliarity: 0,
    archived: false,
  );
}

models.UserCardState _state(String cardKey, int familiarity, DateTime now) {
  return models.UserCardState(
    userId: 'local-user',
    cardKey: cardKey,
    familiarity: familiarity,
    updatedAt: now,
  );
}

final class _FakeGroupRepository implements GroupRepository {
  const _FakeGroupRepository(this.snapshot);

  final GroupRepositorySnapshot snapshot;

  @override
  Future<GroupRepositorySnapshot> loadSnapshot(String userId) async => snapshot;
}

final class _RecordingCommitter implements LearningCardStateCommitter {
  final List<LearningFamiliarityCommit> commits = <LearningFamiliarityCommit>[];

  @override
  Future<void> commitFamiliarity(LearningFamiliarityCommit commit) async {
    commits.add(commit);
  }
}
