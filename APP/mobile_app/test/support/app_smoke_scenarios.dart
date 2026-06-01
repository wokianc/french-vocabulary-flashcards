import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:french_vocab_mobile/app/app.dart';
import 'package:french_vocab_mobile/app/app_state.dart';
import 'package:french_vocab_mobile/features/learning/data/mock_flashcard_content_repository.dart';

void runLocalAppSmokeScenarios({bool useCompactViewport = true}) {
  testWidgets(
    'local app smoke reaches learning and management surfaces',
    (tester) async {
      if (useCompactViewport) {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(390, 844);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
      }

      final appStateController = AppStateController.readyForTesting();
      addTearDown(appStateController.dispose);

      await tester.pumpWidget(
        FrenchVocabularyApp(
          appStateController: appStateController,
          flashcardContentRepository: const MockFlashcardContentRepository(),
          initialLocation: '/',
        ),
      );
      await _pumpStable(tester);
      _expectNoUnhandledFlutterError(tester);

      expect(find.text('French Nouns'), findsOneWidget);
      expect(find.text('Animals'), findsOneWidget);

      await tester.tap(find.text('Animals'));
      await _pumpStable(tester);
      _expectNoUnhandledFlutterError(tester);

      expect(find.text('chat'), findsWidgets);
      expect(
        find.byKey(const ValueKey<String>('m10-familiarity-bar')),
        findsOneWidget,
      );

      await tester.tap(find.bySemanticsLabel('Familiarity 1'));
      await _pumpStable(tester);
      _expectNoUnhandledFlutterError(tester);

      await _openDrawerDestination(tester, 'Global Search');
      expect(find.text('Global Search'), findsOneWidget);
      expect(find.text('Search local library'), findsOneWidget);
      _expectNoUnhandledFlutterError(tester);

      await _openDrawerDestination(tester, 'Mastered Cards');
      expect(find.text('Mastered Cards'), findsOneWidget);
      _expectNoUnhandledFlutterError(tester);

      await _openDrawerDestination(tester, 'Deleted / Removed');
      expect(find.text('Deleted / Removed Cards'), findsOneWidget);
      _expectNoUnhandledFlutterError(tester);

      await _openDrawerDestination(tester, 'Settings');
      expect(find.text('Settings'), findsOneWidget);
      expect(find.text('Translation'), findsOneWidget);
      _expectNoUnhandledFlutterError(tester);

      await _openDrawerDestination(tester, 'Server Connection');
      expect(find.text('Server Connection Detail'), findsOneWidget);
      _expectNoUnhandledFlutterError(tester);
    },
    timeout: const Timeout(Duration(seconds: 45)),
  );

  testWidgets(
    'login-required smoke reaches auth and manual connection gates',
    (tester) async {
      final appStateController = AppStateController.loginRequiredForTesting();
      addTearDown(appStateController.dispose);

      await tester.pumpWidget(
        FrenchVocabularyApp(appStateController: appStateController),
      );
      await _pumpStable(tester);
      _expectNoUnhandledFlutterError(tester);

      expect(find.text('Login'), findsWidgets);
      expect(find.text('Local server learning account'), findsOneWidget);

      await tester.tap(find.text('Register'));
      await _pumpStable(tester);
      expect(
          find.text('Server-controlled mobile registration'), findsOneWidget);
      _expectNoUnhandledFlutterError(tester);
    },
    timeout: const Timeout(Duration(seconds: 30)),
  );
}

Future<void> _openDrawerDestination(WidgetTester tester, String label) async {
  await tester.tap(find.byIcon(Icons.menu_rounded).first);
  await _pumpStable(tester);
  await tester.tap(find.text(label).last);
  await _pumpStable(tester);
}

Future<void> _pumpStable(WidgetTester tester) async {
  for (var frame = 0; frame < 12; frame += 1) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void _expectNoUnhandledFlutterError(WidgetTester tester) {
  expect(tester.takeException(), isNull);
}
