import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:french_vocab_mobile/app/app.dart';
import 'package:french_vocab_mobile/app/app_state.dart';
import 'package:french_vocab_mobile/core/design/noun_gender.dart';
import 'package:french_vocab_mobile/data/models/models.dart' as models;
import 'package:french_vocab_mobile/data/repositories/group_repository.dart';
import 'package:french_vocab_mobile/features/learning/domain/flashcard_content.dart';

void main() {
  testWidgets('long-press drag recovers previous only from non-image area', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      FrenchVocabularyApp(
        appStateController: AppStateController.readyForTesting(),
        flashcardContentRepository: const _GestureFlashcardContentRepository(),
        groupRepository: _FakeGroupRepository(snapshot: _snapshot()),
        initialLocation: '/learning/daily?name=Daily',
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey<String>('m10-main-page-view')),
      findsOneWidget,
    );
    expect(find.text('chat'), findsOneWidget);

    await tester.tap(find.text('2'));
    await tester.pumpAndSettle();
    expect(find.text('pain'), findsOneWidget);
    expect(find.text('chat'), findsNothing);

    await _longPressDrag(
      tester,
      find.byKey(const ValueKey<String>('learning-image-area')),
    );
    await tester.pumpAndSettle();
    expect(find.text('pain'), findsOneWidget);
    expect(find.text('chat'), findsNothing);

    await _longPressDrag(
      tester,
      find.byKey(const ValueKey<String>('learning-non-image-area')),
    );
    await tester.pumpAndSettle();
    expect(find.text('chat'), findsOneWidget);

    await tester.tap(find.text('8'));
    await tester.pumpAndSettle();
    expect(find.text('pain'), findsOneWidget);
    expect(find.text('chat'), findsNothing);
  });
}

Future<void> _longPressDrag(WidgetTester tester, Finder finder) async {
  final gesture = await tester.startGesture(tester.getCenter(finder));
  await tester.pump(kLongPressTimeout + const Duration(milliseconds: 80));
  await gesture.moveBy(const Offset(0, 96));
  await tester.pump();
  await gesture.up();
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
    groups: const <models.VocabularyGroup>[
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
        wordType: models.WordTypes.noun,
        frenchWord: 'chat',
        zhTranslation: 'cat zh',
        enTranslation: 'cat',
        initialFamiliarity: 0,
        archived: false,
      ),
      models.Card(
        cardKey: 'pain_fr',
        libraryId: 'library',
        wordType: models.WordTypes.noun,
        frenchWord: 'pain',
        zhTranslation: 'bread zh',
        enTranslation: 'bread',
        initialFamiliarity: 0,
        archived: false,
      ),
    ],
    memberships: const <models.CardGroupMembership>[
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
    ],
    userCardStates: const <models.UserCardState>[],
    userGroupRemovals: const <models.UserGroupRemoval>[],
    pendingSyncGroupIds: const <String>{},
    syncStatusText: 'Connected',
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

final class _GestureFlashcardContentRepository
    implements FlashcardContentRepository {
  const _GestureFlashcardContentRepository();

  @override
  Future<List<FlashcardContent>> cardsForGroup({
    required String groupId,
    required String groupName,
  }) async {
    return <FlashcardContent>[
      FlashcardContent(
        cardKey: 'chat_fr',
        groupId: groupId,
        groupName: groupName,
        frenchWord: 'chat',
        gender: NounGender.masculine,
        zhTranslation: 'cat zh',
        enTranslation: 'cat',
        initialFamiliarity: 0,
        images: const <FlashcardImageContent>[
          FlashcardImageContent(id: 'chat-image', label: 'Image 1'),
        ],
      ),
      FlashcardContent(
        cardKey: 'pain_fr',
        groupId: groupId,
        groupName: groupName,
        frenchWord: 'pain',
        gender: NounGender.masculine,
        zhTranslation: 'bread zh',
        enTranslation: 'bread',
        initialFamiliarity: 0,
      ),
    ];
  }
}
