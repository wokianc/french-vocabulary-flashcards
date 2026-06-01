import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:french_vocab_mobile/app/app_providers.dart';
import 'package:french_vocab_mobile/app/app_state.dart';
import 'package:french_vocab_mobile/core/design/app_colors.dart';
import 'package:french_vocab_mobile/core/design/app_theme.dart';
import 'package:french_vocab_mobile/data/db/app_database.dart';
import 'package:french_vocab_mobile/data/models/models.dart' as model;
import 'package:french_vocab_mobile/data/repositories/repositories.dart';
import 'package:french_vocab_mobile/features/card_edit/application/editable_card_content.dart';
import 'package:french_vocab_mobile/features/card_edit/presentation/card_edit_screen.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../fakes/seeded_mobile_database.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  late AppDatabase appDatabase;

  setUp(() async {
    appDatabase = await createSeededMobileDatabase();
  });

  tearDown(() async {
    await appDatabase.close();
  });

  testWidgets('M19 renders every editable field with restore controls', (
    tester,
  ) async {
    await _pumpEditScreen(tester, appDatabase);

    expect(find.text('Card Edit'), findsOneWidget);
    for (final label in <String>[
      'Basic',
      'French word',
      'Translations',
      'Chinese translation',
      'English translation',
      'Concept',
      'Concept explanation',
      'Examples',
      'Example 1 French',
      'Example 1 Chinese',
      'Example 1 English',
      'Example 2 French',
      'Example 2 Chinese',
      'Example 2 English',
      'Noun Forms',
      'Masculine singular',
      'Masculine plural',
      'Feminine singular',
      'Feminine plural',
    ]) {
      await _scrollUntilTextVisible(tester, label);
    }

    await _scrollToTop(tester);
    for (final key in model.EditableFieldKeys.values) {
      await _scrollUntilVisible(
        tester,
        find.byKey(ValueKey<String>('card-edit-restore-$key')),
      );
    }
  });

  testWidgets('saving an override refreshes the visible pending sync count', (
    tester,
  ) async {
    final appStateController = AppStateController(
      initialState: AppState.ready(userId: 'demo-user'),
      pendingSyncCountReader: _QueuePendingSyncCountReader(appDatabase),
    );
    addTearDown(appStateController.dispose);
    await tester.runAsync(appStateController.initialize);
    await _pumpEditScreen(
      tester,
      appDatabase,
      appStateController: appStateController,
    );

    await _scrollUntilVisible(
      tester,
      find.byKey(const ValueKey<String>('card-edit-field-zh_translation')),
    );
    await tester.enterText(
      find.byKey(const ValueKey<String>('card-edit-field-zh_translation')),
      'custom zh',
    );
    await _scrollUntilVisible(
      tester,
      find.byKey(const ValueKey<String>('card-edit-save')),
    );
    await tester.tap(find.byKey(const ValueKey<String>('card-edit-save')));
    await _pumpUntilVisible(tester, find.text('Saved 1 field change(s).'));

    expect(appStateController.state.pendingSyncCount, 1);
  });

  test('save writes only user text overrides and queues sync', () async {
    await UserStateRepository(appDatabase).saveTextOverride(
      userId: 'demo-user',
      cardKey: 'chat_fr',
      fieldKey: model.EditableFieldKeys.zhTranslation,
      overrideText: '鐚挭',
    );
    final db = await appDatabase.open();
    final overrides = await db.query(
      'user_text_overrides',
      where: 'user_id = ? AND card_key = ? AND field_key = ?',
      whereArgs: [
        'demo-user',
        'chat_fr',
        model.EditableFieldKeys.zhTranslation,
      ],
    );
    final contentRows = await db.query(
      'cards',
      columns: ['zh_translation'],
      where: 'card_key = ?',
      whereArgs: ['chat_fr'],
    );
    final queue = await SyncQueueRepository(
      appDatabase,
    ).pending(userId: 'demo-user');

    expect(overrides.single['override_text'], '鐚挭');
    expect(contentRows.single['zh_translation'], 'cat zh');
    expect(queue, hasLength(1));
    expect(queue.single.entityType, SyncEntityTypes.userTextOverride);
    expect(queue.single.entityKey, 'chat_fr:zh_translation');
    expect(queue.single.payload['override_text'], '鐚挭');
  });

  test('restore default clears one field override and queues sync', () async {
    await UserStateRepository(appDatabase).saveTextOverride(
      userId: 'demo-user',
      cardKey: 'chat_fr',
      fieldKey: model.EditableFieldKeys.enTranslation,
      overrideText: 'house cat',
    );
    await UserStateRepository(appDatabase).saveTextOverride(
      userId: 'demo-user',
      cardKey: 'chat_fr',
      fieldKey: model.EditableFieldKeys.enTranslation,
      overrideText: null,
    );

    final db = await appDatabase.open();
    final overrides = await db.query(
      'user_text_overrides',
      where: 'user_id = ? AND card_key = ? AND field_key = ?',
      whereArgs: [
        'demo-user',
        'chat_fr',
        model.EditableFieldKeys.enTranslation,
      ],
    );
    final queue = await SyncQueueRepository(
      appDatabase,
    ).pending(userId: 'demo-user');

    expect(overrides, isEmpty);
    expect(queue, hasLength(1));
    expect(queue.single.entityKey, 'chat_fr:en_translation');
    expect(queue.single.payload['override_text'], isNull);
  });

  test(
    'editable content uses saved text overrides for card/search display',
    () async {
      await UserStateRepository(appDatabase).saveTextOverride(
        userId: 'demo-user',
        cardKey: 'chat_fr',
        fieldKey: model.EditableFieldKeys.zhTranslation,
        overrideText: '鐚挭',
      );

      final content = await loadEditableCardContent(
        cardRepository: CardRepository(appDatabase),
        textOverrideRepository: TextOverrideRepository(appDatabase),
        userId: 'demo-user',
        cardKey: 'chat_fr',
      );

      expect(content, isNotNull);
      expect(
        content!.effectiveText(model.EditableFieldKeys.zhTranslation),
        '鐚挭',
      );
      expect(
        content.defaultText(model.EditableFieldKeys.zhTranslation),
        'cat zh',
      );
    },
  );

  testWidgets('compact iPhone viewport has no editor overflow', (tester) async {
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

    await _pumpEditScreen(tester, appDatabase);

    expect(find.text('Card Edit'), findsOneWidget);
    expect(
      errors.where((error) {
        return error.exceptionAsString().contains('overflowed');
      }),
      isEmpty,
    );
  });

  test('non French card keys fail closed without writing data', () async {
    expect(
      () => loadEditableCardContent(
        cardRepository: CardRepository(appDatabase),
        textOverrideRepository: TextOverrideRepository(appDatabase),
        userId: 'demo-user',
        cardKey: 'chat',
      ),
      throwsArgumentError,
    );

    final db = await appDatabase.open();
    final overrideRows = await db.query('user_text_overrides');
    final queueRows = await db.query('sync_queue');

    expect(overrideRows, isEmpty);
    expect(queueRows, isEmpty);
  });
}

Future<void> _pumpEditScreen(
  WidgetTester tester,
  AppDatabase appDatabase, {
  AppStateController? appStateController,
}) async {
  await _pumpCardSurface(
    tester,
    appDatabase,
    const CardEditScreen(cardKey: 'chat_fr'),
    appStateController: appStateController,
  );
  await _pumpUntilVisible(tester, find.text('Card Edit'));
}

Future<void> _pumpCardSurface(
  WidgetTester tester,
  AppDatabase appDatabase,
  Widget child, {
  AppStateController? appStateController,
}) async {
  final controller = appStateController ?? AppStateController.readyForTesting();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(appDatabase),
        appStateControllerProvider.overrideWith(
          (ref) => controller,
          disposeNotifier: false,
        ),
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.navyTheme(),
        home: Scaffold(
          backgroundColor: AppColors.appBackgroundNavy,
          body: SafeArea(child: child),
        ),
      ),
    ),
  );
}

final class _QueuePendingSyncCountReader implements PendingSyncCountReader {
  _QueuePendingSyncCountReader(this.appDatabase);

  final AppDatabase appDatabase;

  @override
  Future<int> pendingCount({required String userId}) {
    return SyncQueueRepository(appDatabase).pendingCount(userId: userId);
  }
}

Future<void> _scrollUntilTextVisible(WidgetTester tester, String text) {
  return _scrollUntilVisible(tester, find.text(text));
}

Future<void> _scrollUntilVisible(WidgetTester tester, Finder finder) async {
  if (finder.evaluate().isNotEmpty) {
    await tester.ensureVisible(finder.first);
    await tester.pump(const Duration(milliseconds: 50));
    return;
  }
  final listViews = find.byType(ListView);
  if (listViews.evaluate().isEmpty) {
    expect(finder, findsOneWidget);
    return;
  }
  for (var i = 0; i < 30; i += 1) {
    await tester.drag(listViews.last, const Offset(0, -180));
    await tester.pump(const Duration(milliseconds: 50));
    if (finder.evaluate().isNotEmpty) {
      await tester.ensureVisible(finder.first);
      await tester.pump(const Duration(milliseconds: 50));
      return;
    }
  }
  expect(finder, findsOneWidget);
}

Future<void> _scrollToTop(WidgetTester tester) async {
  final listViews = find.byType(ListView);
  if (listViews.evaluate().isEmpty) {
    return;
  }
  for (var i = 0; i < 20; i += 1) {
    await tester.drag(listViews.last, const Offset(0, 320));
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Future<void> _pumpUntilVisible(WidgetTester tester, Finder finder) async {
  for (var i = 0; i < 40; i += 1) {
    await _pumpRealAsync(tester);
    if (finder.evaluate().isNotEmpty) {
      return;
    }
  }
  expect(finder, findsOneWidget);
}

Future<void> _pumpRealAsync(WidgetTester tester) async {
  await tester.runAsync(() async {
    await Future<void>.delayed(const Duration(milliseconds: 50));
  });
  await tester.pump(const Duration(milliseconds: 50));
}
