import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:french_vocab_mobile/app/mobile_feature_boundaries.dart';
import 'package:french_vocab_mobile/app/router.dart';
import 'package:french_vocab_mobile/core/design/design.dart';

void main() {
  test('M24 policy records every explicitly cancelled mobile feature', () {
    final ids = MobileFeatureBoundaries.cancelledFeatures
        .map((feature) => feature.id)
        .toSet();

    expect(
      ids,
      containsAll(<String>{
        'custom_card_display_template_system',
        'ten_saved_templates',
        'custom_element_size_editor',
        'mobile_card_group_switching',
        'page_indicator_dots',
        'tap_ten_confirmation_dialog',
        'tts_fallback',
        'image_editing',
        'audio_editing',
        'qr_code_first_connection_flow',
        'visible_grid_border_hand_sketch_ui',
        'random_colorful_theme',
        'cloud_sharing',
        'public_vocabulary_marketplace',
        'advanced_spaced_repetition',
      }),
    );
  });

  test('active route paths do not expose cancelled feature surfaces', () {
    final matches = MobileFeatureBoundaries.findForbiddenRouteFragments(
      AppRoutes.guardedRoutePaths,
    );

    expect(matches, isEmpty);
  });

  test('representative cancelled route paths are caught by the guard', () {
    final matches =
        MobileFeatureBoundaries.findForbiddenRouteFragments(<String>[
          '/templates',
          '/tts',
          '/cloud-sharing',
          '/marketplace',
          '/spaced-repetition',
          '/qr-code-connect',
        ]);

    expect(matches, isNotEmpty);
    expect(matches.map((match) => match.split(' -> ').first).toSet(), {
      '/templates',
      '/tts',
      '/cloud-sharing',
      '/marketplace',
      '/spaced-repetition',
      '/qr-code-connect',
    });
  });

  test('pubspec avoids packages for M24 cancelled capabilities', () {
    final pubspec = _projectFile('pubspec.yaml').readAsStringSync();

    for (final packageName in MobileFeatureBoundaries.forbiddenPackageNames) {
      expect(
        RegExp(
          '^\\s*${RegExp.escape(packageName)}\\s*:',
          multiLine: true,
        ).hasMatch(pubspec),
        isFalse,
        reason: '$packageName must not be declared by the mobile app.',
      );
    }
  });

  test('mobile source does not import packages for cancelled capabilities', () {
    final libDirectory = _projectDirectory('lib');
    final dartFiles = libDirectory
        .listSync(recursive: true)
        .whereType<File>()
        .where((file) => file.path.endsWith('.dart'))
        .where((file) => !file.path.endsWith('mobile_feature_boundaries.dart'));

    for (final file in dartFiles) {
      final source = file.readAsStringSync();
      for (final packageName in MobileFeatureBoundaries.forbiddenPackageNames) {
        expect(
          source.contains('package:$packageName/'),
          isFalse,
          reason: '${file.path} imports a cancelled-feature package.',
        );
      }
    }
  });

  testWidgets('tapping familiarity 10 commits directly without a dialog', (
    tester,
  ) async {
    var selected = 0;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: FamiliarityRatingBar(
            selectedValue: null,
            onSelected: (value) => selected = value,
          ),
        ),
      ),
    );

    await tester.tap(find.text('10'));
    await tester.pump();

    expect(selected, 10);
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.byType(Dialog), findsNothing);
  });

  testWidgets('disabled audio remains visible without any TTS fallback', (
    tester,
  ) async {
    var taps = 0;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: Scaffold(
          body: AudioControlButton(
            semanticLabel: 'Word audio',
            state: AudioControlState.disabled,
            onPressed: () => taps += 1,
          ),
        ),
      ),
    );

    expect(find.byIcon(Icons.volume_off_rounded), findsOneWidget);

    await tester.tap(find.byIcon(Icons.volume_off_rounded));
    await tester.pump();

    expect(taps, 0);
  });
}

File _projectFile(String path) {
  final direct = File(path);
  if (direct.existsSync()) {
    return direct;
  }
  return File('APP/mobile_app/$path');
}

Directory _projectDirectory(String path) {
  final direct = Directory(path);
  if (direct.existsSync()) {
    return direct;
  }
  return Directory('APP/mobile_app/$path');
}
