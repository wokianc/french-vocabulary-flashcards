import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:french_vocab_mobile/app/app.dart';
import 'package:french_vocab_mobile/app/app_state.dart';
import 'package:french_vocab_mobile/data/models/models.dart' as models;
import 'package:french_vocab_mobile/data/repositories/group_repository.dart';
import 'package:french_vocab_mobile/data/repositories/settings_repository.dart';
import 'package:french_vocab_mobile/features/learning/data/mock_flashcard_content_repository.dart';
import 'package:french_vocab_mobile/features/settings/application/user_settings_controller.dart';
import 'package:french_vocab_mobile/src/app/session_app_controller.dart';
import 'package:french_vocab_mobile/src/auth/auth_api_client.dart';
import 'package:french_vocab_mobile/src/auth/session_store.dart';
import 'package:french_vocab_mobile/src/discovery/server_discovery.dart';
import 'package:french_vocab_mobile/src/discovery/server_models.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../../fakes/in_memory_key_value_store.dart';

void main() {
  testWidgets('settings screen edits M20 user settings and manual sync', (
    tester,
  ) async {
    final appStateController = AppStateController.readyForTesting();
    final settingsController = UserSettingsController(
      initialState: UserSettingsState.initial().copyWith(
        currentLibraryVersion: 'fr-nouns-v1',
      ),
    );

    await tester.pumpWidget(
      FrenchVocabularyApp(
        appStateController: appStateController,
        userSettingsController: settingsController,
        groupRepository: _FakeGroupRepository(snapshot: _snapshot()),
        initialLocation: '/settings',
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Settings'), findsOneWidget);
    expect(find.text('Translation'), findsOneWidget);
    expect(find.text('Behavior'), findsOneWidget);
    expect(find.text('Server'), findsOneWidget);
    expect(find.text('fr-nouns-v1'), findsOneWidget);
    expect(find.text('Daily Core'), findsOneWidget);

    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();
    expect(
      settingsController.state.globalTranslationMode,
      TranslationDisplayMode.englishOnly,
    );

    await tester.tap(find.text('Haptic feedback'));
    await tester.pumpAndSettle();
    expect(settingsController.state.hapticsEnabled, isFalse);

    await tester.tap(find.text('Auto-download library updates'));
    await tester.pumpAndSettle();
    expect(settingsController.state.autoDownloadLibraryUpdates, isFalse);

    await tester.enterText(find.byType(TextField), 'http://192.168.1.20:8765');
    await tester.ensureVisible(find.text('Save URL'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save URL'));
    await tester.pumpAndSettle();
    expect(settingsController.state.lastServerUrl, 'http://192.168.1.20:8765');

    await tester.ensureVisible(find.text('Sync'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sync'));
    await tester.pumpAndSettle();

    expect(appStateController.state.syncAttemptCount, 1);
    expect(
      appStateController.state.lastSyncAttemptGroupId,
      'settings-manual-sync',
    );
    expect(find.text('1 changes waiting to sync'), findsWidgets);
  });

  testWidgets('group translation override is available per group', (
    tester,
  ) async {
    final settingsController = UserSettingsController();

    await tester.pumpWidget(
      FrenchVocabularyApp(
        appStateController: AppStateController.readyForTesting(),
        userSettingsController: settingsController,
        groupRepository: _FakeGroupRepository(snapshot: _snapshot()),
        initialLocation: '/settings',
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Use global'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Chinese only').last);
    await tester.pumpAndSettle();

    expect(
      settingsController.state.groupTranslationMode('daily-core'),
      GroupTranslationMode.chineseOnly,
    );
  });

  testWidgets('settings layout fits compact iPhone portrait viewport', (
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
        appStateController: AppStateController.readyForTesting(),
        userSettingsController: UserSettingsController(),
        groupRepository: _FakeGroupRepository(snapshot: _snapshot()),
        initialLocation: '/settings',
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Settings'), findsOneWidget);
    expect(find.text('Translation'), findsOneWidget);
    expect(
      errors.where((error) {
        return error.exceptionAsString().contains('overflowed');
      }),
      isEmpty,
    );
  });

  testWidgets('download library action remains user-visible while session busy',
      (tester) async {
    await tester.pumpWidget(
      FrenchVocabularyApp(
        appStateController: AppStateController.readyForTesting(),
        sessionController: _BusySessionController(),
        userSettingsController: UserSettingsController(),
        groupRepository: _FakeGroupRepository(snapshot: _snapshot()),
        initialLocation: '/settings',
      ),
    );
    await tester.pumpAndSettle();

    final downloadButton =
        find.byKey(const ValueKey<String>('settings-download-library-button'));
    await tester.ensureVisible(downloadButton);
    await tester.pumpAndSettle();
    await tester.tap(downloadButton);
    await tester.pump();

    expect(
      find.text('Connect and log in before downloading library.'),
      findsOneWidget,
    );
  });

  testWidgets('translation setting affects learning and search display', (
    tester,
  ) async {
    final settingsController = UserSettingsController(
      initialState: UserSettingsState.initial().copyWith(
        loaded: true,
        globalTranslationMode: TranslationDisplayMode.englishOnly,
      ),
    );

    await tester.pumpWidget(
      FrenchVocabularyApp(
        appStateController: AppStateController.readyForTesting(),
        flashcardContentRepository: const MockFlashcardContentRepository(),
        userSettingsController: settingsController,
        initialLocation: '/learning/daily-core?name=Daily%20Core',
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('cat'), findsOneWidget);
    expect(find.text('猫'), findsNothing);

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Open navigation'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Global Search'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'cat');
    await tester.pumpAndSettle();

    expect(find.text('chat'), findsOneWidget);
    expect(find.text('English: cat'), findsOneWidget);
    expect(find.textContaining('猫'), findsNothing);
  });
}

GroupRepositorySnapshot _snapshot() {
  final now = DateTime.utc(2026, 5, 13);
  return GroupRepositorySnapshot(
    library: models.Library(
      id: 'library',
      version: 'fr-nouns-v1',
      name: 'French Nouns',
      createdAt: now,
      updatedAt: now,
    ),
    groups: <models.VocabularyGroup>[
      models.VocabularyGroup(
        id: 'daily-core',
        libraryId: 'library',
        name: 'Daily Core',
        sortOrder: 1,
      ),
    ],
    cards: const <models.Card>[],
    memberships: const <models.CardGroupMembership>[],
    userCardStates: const <models.UserCardState>[],
    userGroupRemovals: const <models.UserGroupRemoval>[],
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

final class _BusySessionController extends SessionAppController {
  _BusySessionController()
      : super(
          authApiClient: AuthApiClient(
            httpClient: MockClient((_) async => http.Response('{}', 500)),
          ),
          discoveryService: const _NoopDiscoveryService(),
          deviceIdentityStore: DeviceIdentityStore(InMemoryKeyValueStore()),
          sessionStore: SessionStore(InMemoryKeyValueStore()),
          settingsStore: ServerSettingsStore(InMemoryKeyValueStore()),
          autoDiscoverOnInitialize: false,
        );

  @override
  bool get busy => true;
}

final class _NoopDiscoveryService implements ServerDiscoveryService {
  const _NoopDiscoveryService();

  @override
  Future<ServerConnection?> discover() async => null;
}
