import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:french_vocab_mobile/core/design/design.dart';

void main() {
  testWidgets('familiarity bar renders two stable rows of five buttons', (
    tester,
  ) async {
    int? selected;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: FamiliarityRatingBar(
            selectedValue: 4,
            onSelected: (value) => selected = value,
          ),
        ),
      ),
    );

    for (var value = 1; value <= 10; value += 1) {
      expect(find.text('$value'), findsOneWidget);
    }

    expect(
      tester
          .getSize(find.byKey(const ValueKey<String>('familiarity-row-1')))
          .height,
      greaterThanOrEqualTo(AppSpacing.touchTarget),
    );
    expect(
      tester
          .getSize(find.byKey(const ValueKey<String>('familiarity-row-2')))
          .height,
      greaterThanOrEqualTo(AppSpacing.touchTarget),
    );

    await tester.tap(find.text('10'));
    expect(selected, 10);
  });

  testWidgets('disabled audio button stays visible and does not invoke tap', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    var taps = 0;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: Scaffold(
          body: AudioControlButton(
            key: const ValueKey<String>('word-audio'),
            semanticLabel: 'Word audio',
            state: AudioControlState.disabled,
            onPressed: () => taps += 1,
          ),
        ),
      ),
    );

    expect(find.byIcon(Icons.volume_off_rounded), findsOneWidget);
    expect(
      tester.getSemantics(find.bySemanticsLabel('Word audio unavailable')),
      matchesSemantics(
        label: 'Word audio unavailable',
        isButton: true,
        hasEnabledState: true,
        isEnabled: false,
      ),
    );
    expect(
      tester.getSize(find.byKey(const ValueKey<String>('word-audio'))).height,
      greaterThanOrEqualTo(AppSpacing.touchTarget),
    );

    await tester.tap(find.byKey(const ValueKey<String>('word-audio')));
    expect(taps, 0);
    semantics.dispose();
  });

  testWidgets(
    'mixed gender surface uses a soft gradient without hard borders',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: AppGenderCardSurface(
              key: ValueKey<String>('mixed-card'),
              gender: NounGender.mixed,
              child: SizedBox(width: 120, height: 80),
            ),
          ),
        ),
      );

      final decoration = tester
          .widgetList<Container>(find.byType(Container))
          .map((container) => container.decoration)
          .whereType<BoxDecoration>()
          .firstWhere((decoration) => decoration.gradient != null);

      expect(decoration.color, isNull);
      expect(decoration.gradient, isA<LinearGradient>());
      expect(decoration.border, isNull);
    },
  );

  testWidgets('icon-only buttons expose labels and 44dp targets', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    var taps = 0;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: AppIconButton(
            key: const ValueKey<String>('settings-button'),
            icon: Icons.settings_rounded,
            semanticLabel: 'Open settings',
            onPressed: () => taps += 1,
          ),
        ),
      ),
    );

    expect(
      tester.getSemantics(find.bySemanticsLabel('Open settings')),
      matchesSemantics(
        label: 'Open settings',
        isButton: true,
        hasEnabledState: true,
        isEnabled: true,
        hasTapAction: true,
      ),
    );
    expect(
      tester.getSize(find.byKey(const ValueKey<String>('settings-button'))),
      const Size(AppSpacing.touchTarget, AppSpacing.touchTarget),
    );

    await tester.tap(find.byKey(const ValueKey<String>('settings-button')));
    expect(taps, 1);
    semantics.dispose();
  });

  testWidgets('polished reveal uses soft fade and scale transitions', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: AppPolishedReveal(visible: false, child: Text('Noun details')),
        ),
      ),
    );

    expect(find.text('Noun details'), findsNothing);

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: AppPolishedReveal(visible: true, child: Text('Noun details')),
        ),
      ),
    );
    await tester.pump();

    expect(find.byType(FadeTransition), findsWidgets);
    expect(find.byType(ScaleTransition), findsWidgets);

    await tester.pumpAndSettle();
    expect(find.text('Noun details'), findsOneWidget);
  });
}
