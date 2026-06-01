import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:french_vocab_mobile/app/app.dart';
import 'package:french_vocab_mobile/app/app_state.dart';
import 'package:french_vocab_mobile/app/router.dart';
import 'package:french_vocab_mobile/features/learning/data/mock_flashcard_content_repository.dart';

void main() {
  test('M06 shell exposes required navigation surfaces', () {
    expect(AppRoutes.home, '/');
    expect(AppRoutes.search, '/search');
    expect(AppRoutes.mastered, '/mastered');
    expect(AppRoutes.deleted, '/deleted-removed');
    expect(AppRoutes.settings, '/settings');
    expect(AppRoutes.serverConnection, '/server-connection');
    expect(AppRoutes.cardDetail('chat_fr'), '/card/chat_fr');
    expect(AppRoutes.cardEdit('chat_fr'), '/edit/chat_fr');
  });

  testWidgets('learning back returns home and records sync attempt', (
    tester,
  ) async {
    final controller = AppStateController.readyForTesting();

    await tester.pumpWidget(
      FrenchVocabularyApp(
        appStateController: controller,
        flashcardContentRepository: const MockFlashcardContentRepository(),
        initialLocation: '/',
      ),
    );
    await _pumpStable(tester);

    await tester.tap(find.text('Animals'));
    await _pumpStable(tester);
    expect(find.text('chat'), findsWidgets);
    expect(controller.state.syncAttemptCount, 0);

    await tester.tap(
      find.byKey(const ValueKey<String>('learning-back-sync-first')),
    );
    await _pumpStable(tester);

    expect(find.text('French Nouns'), findsOneWidget);
    expect(controller.state.syncAttemptCount, 1);
    expect(controller.state.lastSyncAttemptGroupId, 'animals');
    expect(find.text('1 changes waiting to sync'), findsWidgets);
  });

  testWidgets('locked state blocks learning content', (tester) async {
    final controller = AppStateController.lockedForTesting();

    await tester.pumpWidget(
      FrenchVocabularyApp(
        appStateController: controller,
        initialLocation: '/learning/animals?name=Animals',
      ),
    );
    await _pumpStable(tester);

    expect(find.text('Login Required'), findsOneWidget);
    expect(find.text(controller.state.statusText), findsWidgets);
    expect(
      find.text(
        'Local library, user progress, and pending sync changes stay on this device.',
      ),
      findsOneWidget,
    );
    expect(find.text('chat'), findsNothing);
  });

  testWidgets('locked state cannot be bypassed by placeholder login', (
    tester,
  ) async {
    final controller = AppStateController.lockedForTesting();

    await tester.pumpWidget(
      FrenchVocabularyApp(
        appStateController: controller,
        initialLocation: AppRoutes.login,
      ),
    );
    await _pumpStable(tester);

    expect(find.text('Login'), findsWidgets);
    expect(find.text('Sign in again from Server Connection'), findsOneWidget);

    await tester.tap(find.text('Login').last);
    await _pumpStable(tester);

    expect(controller.state.isLocked, isTrue);
    expect(find.text('Sign in again from Server Connection'), findsOneWidget);
  });

  testWidgets('manual logout lock uses login-required copy without expiry text',
      (
    tester,
  ) async {
    final controller = AppStateController(
      initialState: AppState.locked(
        statusText: 'Login required',
        statusLevel: AppStatusLevel.neutral,
        pendingSyncCount: 2,
      ),
    );

    await tester.pumpWidget(
      FrenchVocabularyApp(
        appStateController: controller,
        initialLocation: '/learning/animals?name=Animals',
      ),
    );
    await _pumpStable(tester);

    expect(find.text('Login Required'), findsOneWidget);
    expect(find.text('Login required'), findsWidgets);
    expect(find.text('2 changes will sync after login.'), findsOneWidget);
    expect(find.text('chat'), findsNothing);
  });

  testWidgets(
    'login and register routes are available when login is required',
    (tester) async {
      final controller = AppStateController.loginRequiredForTesting();

      await tester.pumpWidget(
        FrenchVocabularyApp(appStateController: controller),
      );
      await _pumpStable(tester);

      expect(find.text('Login'), findsWidgets);
      expect(find.text('Local server learning account'), findsOneWidget);

      await tester.tap(find.text('Register'));
      await _pumpStable(tester);

      expect(find.text('Register'), findsWidgets);
      expect(
        find.text('Server-controlled mobile registration'),
        findsOneWidget,
      );
    },
  );
}

Future<void> _pumpStable(WidgetTester tester) async {
  for (var i = 0; i < 12; i += 1) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}
