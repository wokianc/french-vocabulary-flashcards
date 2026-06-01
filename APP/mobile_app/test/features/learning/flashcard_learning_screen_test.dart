import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:french_vocab_mobile/app/app.dart';
import 'package:french_vocab_mobile/app/app_state.dart';
import 'package:french_vocab_mobile/core/design/design.dart';
import 'package:french_vocab_mobile/data/repositories/group_repository.dart';
import 'package:french_vocab_mobile/features/learning/data/mock_flashcard_content_repository.dart';
import 'package:french_vocab_mobile/features/learning/domain/flashcard_content.dart';
import 'package:french_vocab_mobile/features/learning/presentation/flashcard_learning_screen.dart';

void main() {
  group('FlashcardLearningScreen M10', () {
    testWidgets('renders first page and fixed bottom familiarity bar', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        FrenchVocabularyApp(
          appStateController: AppStateController.readyForTesting(),
          flashcardContentRepository: const MockFlashcardContentRepository(),
          initialLocation: '/learning/daily-core?name=Daily%20Core',
        ),
      );
      await _pumpLoaded(tester);

      expect(
        find.byKey(const ValueKey<String>('m10-main-page-view')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('m10-first-page')),
        findsWidgets,
      );
      expect(find.text('chat'), findsWidgets);
      expect(
        find.byKey(const ValueKey<String>('m10-translation-text')),
        findsWidgets,
      );
      expect(find.textContaining('cat'), findsWidgets);
      expect(
        find.byKey(const ValueKey<String>('m10-concept-block')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('m10-image-dot-1')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('m10-image-dot-3')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('m10-image-dot-4')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey<String>('m10-familiarity-bar')),
        findsOneWidget,
      );
      for (var value = 1; value <= 10; value += 1) {
        expect(find.text('$value'), findsOneWidget);
      }

      final imageBlockSize = tester.getSize(
        find.byKey(const ValueKey<String>('m10-image-block')),
      );
      expect(imageBlockSize.height, greaterThanOrEqualTo(160));
      expect(find.byType(TabPageSelector), findsNothing);

      await tester.tap(find.text('10'));
      await tester.pump(const Duration(milliseconds: 240));
      expect(find.byType(AlertDialog), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('horizontal swipe changes page without moving bottom buttons', (
      tester,
    ) async {
      await tester.pumpWidget(
        FrenchVocabularyApp(
          appStateController: AppStateController.readyForTesting(),
          flashcardContentRepository: const MockFlashcardContentRepository(),
          initialLocation: '/learning/daily-core?name=Daily%20Core',
        ),
      );
      await _pumpLoaded(tester);

      final barFinder = find.byKey(
        const ValueKey<String>('m10-familiarity-bar'),
      );
      final barTopBefore = tester.getTopLeft(barFinder).dy;

      await tester.drag(
        find.byKey(const ValueKey<String>('m10-main-page-view')),
        const Offset(-320, 0),
      );
      await tester.pump(const Duration(milliseconds: 420));

      expect(
        find.byKey(const ValueKey<String>('m10-example-1-fr-row')),
        findsOneWidget,
      );
      expect(find.text('Le chat dort sur le canapé.'), findsOneWidget);
      expect(tester.getTopLeft(barFinder).dy, closeTo(barTopBefore, 1));
    });

    testWidgets('hides empty second-page fields and keeps disabled audio', (
      tester,
    ) async {
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: AppTheme.navyTheme(),
            home: Scaffold(
              backgroundColor: AppColors.appBackgroundNavy,
              body: SafeArea(
                child: FlashcardLearningScreen(
                  group: const LearningGroupRouteArgument(
                    groupId: 'missing-fields',
                    groupName: 'Missing Fields',
                  ),
                  repository: _FakeFlashcardContentRepository(
                    content: const FlashcardContent(
                      cardKey: 'pain_fr',
                      groupId: 'missing-fields',
                      groupName: 'Missing Fields',
                      frenchWord: 'pain',
                      gender: NounGender.masculine,
                      zhTranslation: '面包',
                      enTranslation: 'bread',
                      conceptExplanation:
                          'A common masculine noun for bread in French.',
                      translationMode: TranslationDisplayMode.chineseOnly,
                      examples: <FlashcardExampleContent>[
                        FlashcardExampleContent(
                          index: 1,
                          frenchText: 'Du pain chaud.',
                          zhTranslation: '热面包。',
                        ),
                        FlashcardExampleContent(index: 2),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await _pumpLoaded(tester);

      expect(find.text('面包'), findsOneWidget);
      expect(find.text('bread'), findsNothing);
      expect(
        find.byKey(const ValueKey<String>('word-audio-first')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('m10-image-placeholder')),
        findsOneWidget,
      );

      await tester.drag(
        find.byKey(const ValueKey<String>('m10-main-page-view')),
        const Offset(-320, 0),
      );
      await tester.pump(const Duration(milliseconds: 420));

      expect(find.text('Du pain chaud.'), findsOneWidget);
      expect(find.text('热面包。'), findsOneWidget);
      expect(find.text('Fresh bread.'), findsNothing);
      expect(
        find.byKey(const ValueKey<String>('m10-example-2-block')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey<String>('example-1-audio-second')),
        findsOneWidget,
      );
      expect(find.byIcon(Icons.volume_off_rounded), findsWidgets);
    });

    testWidgets('treats initial familiarity 0 as no selected button', (
      tester,
    ) async {
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: AppTheme.navyTheme(),
            home: Scaffold(
              backgroundColor: AppColors.appBackgroundNavy,
              body: SafeArea(
                child: FlashcardLearningScreen(
                  group: const LearningGroupRouteArgument(
                    groupId: 'new-card',
                    groupName: 'New Card',
                  ),
                  repository: _FakeFlashcardContentRepository(
                    content: const FlashcardContent(
                      cardKey: 'livre_fr',
                      groupId: 'new-card',
                      groupName: 'New Card',
                      frenchWord: 'livre',
                      gender: NounGender.masculine,
                      zhTranslation: '书',
                      enTranslation: 'book',
                      conceptExplanation: 'A masculine noun for book.',
                      initialFamiliarity: 0,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await _pumpLoaded(tester);

      expect(find.text('livre'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('1'));
      await tester.pump(const Duration(milliseconds: 240));
      expect(tester.takeException(), isNull);
    });

    testWidgets('hides image dot rail when there is only one image', (
      tester,
    ) async {
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: AppTheme.navyTheme(),
            home: Scaffold(
              backgroundColor: AppColors.appBackgroundNavy,
              body: SafeArea(
                child: FlashcardLearningScreen(
                  group: const LearningGroupRouteArgument(
                    groupId: 'single-image',
                    groupName: 'Single Image',
                  ),
                  repository: _FakeFlashcardContentRepository(
                    content: const FlashcardContent(
                      cardKey: 'image_fr',
                      groupId: 'single-image',
                      groupName: 'Single Image',
                      frenchWord: 'image',
                      gender: NounGender.feminine,
                      images: <FlashcardImageContent>[
                        FlashcardImageContent(
                          id: 'image-1',
                          label: 'Image 1',
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await _pumpLoaded(tester);

      expect(find.text('Image 1 of 1'), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('m10-image-dot-1')),
        findsNothing,
      );
    });

    testWidgets('commits selected familiarity through the group repository', (
      tester,
    ) async {
      final groupRepository = _RecordingFamiliarityRepository();

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: AppTheme.navyTheme(),
            home: Scaffold(
              backgroundColor: AppColors.appBackgroundNavy,
              body: SafeArea(
                child: FlashcardLearningScreen(
                  group: const LearningGroupRouteArgument(
                    groupId: 'daily',
                    groupName: 'Daily',
                  ),
                  groupRepository: groupRepository,
                  repository: _FakeFlashcardContentRepository(
                    content: const FlashcardContent(
                      cardKey: 'chat_fr',
                      groupId: 'daily',
                      groupName: 'Daily',
                      frenchWord: 'chat',
                      gender: NounGender.masculine,
                    ),
                  ),
                  userId: 'user-1',
                ),
              ),
            ),
          ),
        ),
      );
      await _pumpLoaded(tester);

      await tester.tap(find.text('10'));
      await tester.pump(const Duration(milliseconds: 240));

      expect(groupRepository.commits, hasLength(1));
      expect(groupRepository.commits.single.userId, 'user-1');
      expect(groupRepository.commits.single.cardKey, 'chat_fr');
      expect(groupRepository.commits.single.familiarity, 10);
      expect(find.byType(AlertDialog), findsNothing);
    });

    testWidgets('uses progressive loading order for current and next cards', (
      tester,
    ) async {
      final repository = _RecordingProgressiveFlashcardRepository();

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: AppTheme.navyTheme(),
            home: Scaffold(
              backgroundColor: AppColors.appBackgroundNavy,
              body: SafeArea(
                child: FlashcardLearningScreen(
                  group: const LearningGroupRouteArgument(
                    groupId: 'daily',
                    groupName: 'Daily',
                  ),
                  repository: repository,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(repository.calls.take(6), <String>[
        'cards:daily',
        'surface:a_fr',
        'surface:b_fr',
        'surface:c_fr',
        'deferred:a_fr',
        'page:a_fr:2',
      ]);
      expect(find.text('a'), findsOneWidget);

      await tester.tap(find.text('10'));
      await tester.pumpAndSettle();

      expect(
          repository.calls,
          containsAllInOrder(<String>[
            'surface:d_fr',
            'deferred:b_fr',
            'page:b_fr:2',
          ]));
      expect(find.text('b'), findsOneWidget);
    });
  });
}

final class _FakeFlashcardContentRepository
    implements FlashcardContentRepository {
  const _FakeFlashcardContentRepository({required this.content});

  final FlashcardContent content;

  @override
  Future<List<FlashcardContent>> cardsForGroup({
    required String groupId,
    required String groupName,
  }) async {
    return <FlashcardContent>[content];
  }
}

final class _RecordingProgressiveFlashcardRepository
    implements ProgressiveFlashcardContentRepository {
  final List<String> calls = <String>[];

  @override
  Future<List<FlashcardContent>> cardsForGroup({
    required String groupId,
    required String groupName,
  }) async {
    calls.add('cards:$groupId');
    return <FlashcardContent>[
      _shell('a_fr', 'a', groupId: groupId, groupName: groupName),
      _shell('b_fr', 'b', groupId: groupId, groupName: groupName),
      _shell('c_fr', 'c', groupId: groupId, groupName: groupName),
      _shell('d_fr', 'd', groupId: groupId, groupName: groupName),
    ];
  }

  @override
  Future<FlashcardContent> loadFirstPageSurface({
    required FlashcardContent content,
  }) async {
    calls.add('surface:${content.cardKey}');
    return content.copyWith(
      images: <FlashcardImageContent>[
        FlashcardImageContent(
          id: '${content.cardKey}:image:1',
          label: 'Image 1',
        ),
      ],
    );
  }

  @override
  Future<FlashcardContent> loadCurrentFirstPageDeferred({
    required FlashcardContent content,
  }) async {
    calls.add('deferred:${content.cardKey}');
    return content.copyWith(
      hasWordAudio: true,
      images: <FlashcardImageContent>[
        ...content.images,
        FlashcardImageContent(
          id: '${content.cardKey}:image:2',
          label: 'Image 2',
        ),
      ],
    );
  }

  @override
  Future<FlashcardContent> loadPageContent({
    required FlashcardContent content,
    required int pageIndex,
  }) async {
    calls.add('page:${content.cardKey}:$pageIndex');
    return content.copyWith(
      examples: <FlashcardExampleContent>[
        FlashcardExampleContent(
          index: 1,
          frenchText: '${content.frenchWord.toUpperCase()} example',
        ),
      ],
    );
  }

  FlashcardContent _shell(
    String cardKey,
    String word, {
    required String groupId,
    required String groupName,
  }) {
    return FlashcardContent(
      cardKey: cardKey,
      groupId: groupId,
      groupName: groupName,
      frenchWord: word,
      gender: NounGender.masculine,
      zhTranslation: '$word zh',
      enTranslation: word,
      conceptExplanation: '$word concept',
    );
  }
}

final class _FamiliarityCommit {
  const _FamiliarityCommit({
    required this.userId,
    required this.cardKey,
    required this.familiarity,
  });

  final String userId;
  final String cardKey;
  final int familiarity;
}

final class _RecordingFamiliarityRepository
    implements GroupRepository, CardFamiliarityUpdater {
  final List<_FamiliarityCommit> commits = <_FamiliarityCommit>[];

  @override
  Future<GroupRepositorySnapshot> loadSnapshot(String userId) async {
    return const GroupRepositorySnapshot(
      library: null,
      groups: <Never>[],
      cards: <Never>[],
      memberships: <Never>[],
      userCardStates: <Never>[],
      userGroupRemovals: <Never>[],
      pendingSyncGroupIds: <String>{},
      syncStatusText: 'Connected',
    );
  }

  @override
  Future<void> setCardFamiliarity({
    required String userId,
    required String cardKey,
    required int familiarity,
    DateTime? updatedAt,
  }) async {
    commits.add(
      _FamiliarityCommit(
        userId: userId,
        cardKey: cardKey,
        familiarity: familiarity,
      ),
    );
  }
}

Future<void> _pumpLoaded(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 120));
}
