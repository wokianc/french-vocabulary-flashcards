import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:french_vocab_mobile/app/app.dart';
import 'package:french_vocab_mobile/app/app_state.dart';
import 'package:french_vocab_mobile/data/models/models.dart' as models;
import 'package:french_vocab_mobile/data/repositories/group_repository.dart';
import 'package:french_vocab_mobile/features/learning/data/mock_flashcard_content_repository.dart';
import 'package:french_vocab_mobile/features/recovery/data/card_recovery_actions.dart';

void main() {
  group('M11 flashcard interactions', () {
    testWidgets('handles reveal, audio, bubble, image, and page gestures', (
      tester,
    ) async {
      await _pumpLearningApp(tester);

      expect(find.text('chat'), findsOneWidget);
      expect(find.text('Image 1 of 3'), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('m10-image-dot-1')),
        findsOneWidget,
      );

      await tester.drag(
        find.byKey(const ValueKey<String>('image-block')),
        const Offset(0, -90),
      );
      await tester.pumpAndSettle();
      expect(find.text('Image 2 of 3'), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('m10-image-dot-2')),
        findsOneWidget,
      );

      await tester.longPress(find.byKey(const ValueKey<String>('french-word')));
      await tester.pumpAndSettle();
      expect(find.text('Masculine singular'), findsOneWidget);
      expect(find.text('Feminine singular'), findsOneWidget);
      expect(find.text('Not available'), findsWidgets);

      await tester.tapAt(
        tester.getBottomRight(
              find.byKey(const ValueKey<String>('noun-bubble-scrim')),
            ) -
            const Offset(12, 12),
      );
      await tester.pumpAndSettle();
      expect(find.text('Masculine singular'), findsNothing);

      await tester.tap(
        find.byKey(const ValueKey<String>('hideable-translation_block')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Translation hidden'), findsOneWidget);

      await tester.tap(find.byTooltip('Word audio'));
      await tester.pumpAndSettle();
      expect(find.text('Translation hidden'), findsOneWidget);

      await tester.drag(
        find.byKey(const ValueKey<String>('learning-main-area')),
        const Offset(-20, 0),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey<String>('first-page')), findsOneWidget);

      await tester.drag(
        find.byKey(const ValueKey<String>('learning-main-area')),
        const Offset(-100, 0),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey<String>('second-page')), findsOneWidget);
      expect(find.text('Le mot chat reste dans la phrase.'), findsOneWidget);
    });

    testWidgets(
      'moves with familiarity and recovers previous only outside image',
      (tester) async {
        await _pumpLearningApp(tester);

        await tester.tap(find.text('10'));
        await tester.pumpAndSettle();

        expect(find.byType(AlertDialog), findsNothing);
        expect(find.text('pain'), findsOneWidget);

        await _longPressDragDown(
          tester,
          find.byKey(const ValueKey<String>('image-block')),
        );
        expect(find.text('pain'), findsOneWidget);

        await _longPressDragDown(
          tester,
          find.byKey(const ValueKey<String>('previous-recovery-region')),
        );
        expect(find.text('chat'), findsOneWidget);
      },
    );

    testWidgets('delete menu targets the currently visible card', (
      tester,
    ) async {
      final recoveryActions = _RecordingCardRecoveryActions();
      await _pumpLearningApp(tester, cardRecoveryActions: recoveryActions);

      await tester.tap(find.text('10'));
      await tester.pumpAndSettle();
      expect(find.text('pain'), findsOneWidget);

      await tester
          .tap(find.byKey(const ValueKey<String>('learning-edit-menu')));
      await tester.pumpAndSettle();
      expect(find.text('Edit card text'), findsOneWidget);
      await tester.tap(find.text('Remove from this group'));
      await tester.pumpAndSettle();

      expect(recoveryActions.groupRemovals, hasLength(1));
      expect(recoveryActions.groupRemovals.single.groupId, 'daily');
      expect(recoveryActions.groupRemovals.single.cardKey, 'pain_fr');
      expect(recoveryActions.globalDeletions, isEmpty);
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

      await _pumpLearningApp(tester);

      expect(find.text('chat'), findsOneWidget);
      expect(find.byKey(const ValueKey<String>('first-page')), findsOneWidget);
      expect(
        errors.where((error) {
          return error.exceptionAsString().contains('overflowed');
        }),
        isEmpty,
      );
    });
  });
}

Future<void> _pumpLearningApp(
  WidgetTester tester, {
  CardRecoveryActions? cardRecoveryActions,
}) async {
  await tester.pumpWidget(
    FrenchVocabularyApp(
      appStateController: AppStateController.readyForTesting(),
      flashcardContentRepository: const MockFlashcardContentRepository(),
      groupRepository: const _FakeGroupRepository(),
      cardRecoveryActions: cardRecoveryActions,
      initialLocation: '/learning/daily?name=Daily',
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _longPressDragDown(WidgetTester tester, Finder finder) async {
  final gesture = await tester.startGesture(tester.getCenter(finder.first));
  await tester.pump(kLongPressTimeout + const Duration(milliseconds: 80));
  await gesture.moveBy(const Offset(0, 90));
  await tester.pump();
  await gesture.up();
  await tester.pumpAndSettle();
}

class _FakeGroupRepository implements GroupRepository {
  const _FakeGroupRepository();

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
      ],
      cards: <models.Card>[
        models.Card(
          cardKey: 'chat_fr',
          libraryId: 'library',
          wordType: models.WordTypes.noun,
          frenchWord: 'chat',
          zhTranslation: 'cat zh',
          enTranslation: 'cat',
          conceptExplanation: 'A compact noun card for chat.',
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
          conceptExplanation: 'A compact noun card for pain.',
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
      ],
      userCardStates: <models.UserCardState>[],
      userGroupRemovals: <models.UserGroupRemoval>[],
      pendingSyncGroupIds: const <String>{},
      syncStatusText: 'Connected',
    );
  }
}

final class _RecordedGroupRemoval {
  const _RecordedGroupRemoval({
    required this.groupId,
    required this.cardKey,
  });

  final String groupId;
  final String cardKey;
}

final class _RecordingCardRecoveryActions implements CardRecoveryActions {
  final groupRemovals = <_RecordedGroupRemoval>[];
  final globalDeletions = <String>[];

  @override
  Future<void> saveGlobalDeletion({
    required String userId,
    required String cardKey,
    required bool isDeletedGlobal,
    DateTime? updatedAt,
  }) async {
    globalDeletions.add(cardKey);
  }

  @override
  Future<void> saveGroupRemoval({
    required String userId,
    required String groupId,
    required String cardKey,
    required bool isRemoved,
    DateTime? updatedAt,
  }) async {
    groupRemovals.add(
      _RecordedGroupRemoval(groupId: groupId, cardKey: cardKey),
    );
  }
}
