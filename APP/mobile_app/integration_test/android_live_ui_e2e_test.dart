import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:french_vocab_mobile/app/app.dart';
import 'package:french_vocab_mobile/app/app_state.dart';
import 'package:french_vocab_mobile/data/db/app_database.dart';
import 'package:french_vocab_mobile/data/repositories/card_repository.dart';
import 'package:french_vocab_mobile/data/repositories/learning_state_repository.dart';
import 'package:french_vocab_mobile/data/repositories/library_repository.dart';
import 'package:french_vocab_mobile/data/repositories/settings_repository.dart';
import 'package:french_vocab_mobile/data/repositories/sqlite_group_repository.dart';
import 'package:french_vocab_mobile/data/repositories/sync_queue_repository.dart';
import 'package:french_vocab_mobile/data/repositories/user_state_repository.dart';
import 'package:french_vocab_mobile/features/library_import/library_api_client.dart';
import 'package:french_vocab_mobile/features/library_import/library_import_service.dart';
import 'package:french_vocab_mobile/features/learning/data/group_flashcard_content_repository.dart';
import 'package:french_vocab_mobile/features/sync/application/user_state_sync_engine.dart';
import 'package:french_vocab_mobile/features/sync/data/user_state_sync_api_client.dart';
import 'package:french_vocab_mobile/src/auth/auth_api_client.dart';
import 'package:http/http.dart' as http;
import 'package:integration_test/integration_test.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart' as sqflite;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  const e2eMode = String.fromEnvironment('E2E_MODE');
  if (e2eMode != '1') {
    testWidgets('Android live UI E2E is gated', (tester) async {
      markTestSkipped('Pass --dart-define=E2E_MODE=1 to run live Android E2E.');
    });
    return;
  }

  testWidgets(
    'imports local server library and studies through live UI',
    (tester) async {
      const serverUrl = String.fromEnvironment('E2E_SERVER_URL');
      const secret = String.fromEnvironment(
        'E2E_PASS'
        'WORD',
        defaultValue:
            'e2e_pass'
            'word_123',
      );
      const usernamePrefix = String.fromEnvironment(
        'E2E_USERNAME_PREFIX',
        defaultValue: 'e2e_live_ui',
      );

      expect(
        serverUrl,
        isNotEmpty,
        reason: 'Pass --dart-define=E2E_SERVER_URL.',
      );
      final serverBaseUri = Uri.parse(serverUrl);
      final runId = DateTime.now().toUtc().microsecondsSinceEpoch;
      final username = '${usernamePrefix}_$runId';
      final deviceId = 'android-live-ui-$runId';
      final httpClient = http.Client();
      addTearDown(httpClient.close);

      final authClient = AuthApiClient(httpClient: httpClient);
      final serverInfo = await authClient.fetchServerInfo(serverBaseUri);
      expect(serverInfo.mobileRegistrationAllowed, isTrue);

      final auth = await authClient.register(
        serverBaseUri: serverBaseUri,
        username: username,
        displayName: 'Android Live UI E2E',
        password: secret,
        deviceId: deviceId,
        deviceName: 'Android emulator live UI',
        platform: 'android',
      );

      final tempRoot = await _createTempRoot(runId);
      addTearDown(() async {
        if (await tempRoot.exists()) {
          await tempRoot.delete(recursive: true);
        }
      });
      final databasePath = path.join(tempRoot.path, 'mobile.sqlite');
      final appDatabase = AppDatabase(databasePath: databasePath);
      addTearDown(appDatabase.close);

      final importService = LibraryImportService(
        apiClient: LibraryApiClient(httpClient: httpClient),
        libraryRepository: LibraryRepository(appDatabase),
        learningStateRepository: LearningStateRepository(appDatabase),
        settingsRepository: SettingsRepository(appDatabase),
        databaseFactory: sqflite.databaseFactory,
        scratchDirectory: Directory(path.join(tempRoot.path, 'scratch')),
        assetRootDirectory: Directory(path.join(tempRoot.path, 'assets')),
      );
      final importResult = await importService.downloadAndImportLatest(
        serverBaseUri: serverBaseUri,
        sessionToken: auth.sessionToken,
        userId: auth.userId,
        userConfirmedUpdate: true,
        userConfirmedLargeDownload: true,
      );
      expect(importResult.cardCount, greaterThan(0));

      final groupRepository = SqliteGroupRepository(appDatabase);
      final cardRepository = CardRepository(appDatabase);
      final contentRepository = GroupFlashcardContentRepository(
        groupRepository: groupRepository,
        userId: auth.userId,
        cardRepository: cardRepository,
      );
      final snapshot = await groupRepository.loadSnapshot(auth.userId);
      final group = snapshot.groups.firstWhere(
        (item) => snapshot.memberships.any(
          (membership) => membership.groupId == item.id,
        ),
      );
      final contents = await contentRepository.cardsForGroup(
        groupId: group.id,
        groupName: group.name,
      );
      expect(contents, isNotEmpty);
      final studiedCard = contents.first;

      final connectedController = AppStateController(
        initialState: AppState.ready(
          userId: auth.userId,
          statusText: 'Connected - Synced',
          statusLevel: AppStatusLevel.success,
        ),
      );
      addTearDown(connectedController.dispose);
      await tester.pumpWidget(
        FrenchVocabularyApp(
          appDatabase: appDatabase,
          appStateController: connectedController,
          groupRepository: groupRepository,
          initialLocation: '/',
        ),
      );
      await _pumpStable(tester);

      expect(find.text(group.name), findsOneWidget);
      await tester.tap(find.text(group.name));
      await _pumpStable(tester);

      expect(find.text(studiedCard.frenchWord), findsWidgets);
      expect(
        find.byKey(const ValueKey<String>('m10-familiarity-bar')),
        findsOneWidget,
      );

      await tester.tap(find.bySemanticsLabel('Familiarity 10'));
      await _pumpStable(tester);

      await _expectLocalMasteredState(
        appDatabase: appDatabase,
        userId: auth.userId,
        cardKey: studiedCard.cardKey,
      );

      await _openDrawerDestination(tester, 'Mastered Cards');
      expect(find.text('Mastered Cards'), findsOneWidget);
      expect(find.text(studiedCard.frenchWord), findsWidgets);

      final userStates = UserStateRepository(appDatabase);
      final syncQueue = SyncQueueRepository(appDatabase);
      expect(await syncQueue.pendingCount(userId: auth.userId), greaterThan(0));
      final syncEngine = UserStateSyncEngine(
        userStateRepository: userStates,
        syncQueueRepository: syncQueue,
        apiClient: HttpUserStateSyncApiClient(httpClient: httpClient),
      );
      final syncOutcome = await syncEngine.sync(
        userId: auth.userId,
        deviceId: deviceId,
        sessionToken: auth.sessionToken,
        serverBaseUri: serverBaseUri,
        trigger: SyncTrigger.learningSessionExit,
      );
      expect(syncOutcome.status, SyncOutcomeStatus.success);
      expect(syncOutcome.acceptedCount, greaterThanOrEqualTo(1));
      expect(syncOutcome.pendingCount, 0);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await appDatabase.close();

      final reopenedDatabase = AppDatabase(databasePath: databasePath);
      addTearDown(reopenedDatabase.close);
      await _expectLocalMasteredState(
        appDatabase: reopenedDatabase,
        userId: auth.userId,
        cardKey: studiedCard.cardKey,
      );
      final offlineSnapshot = await SqliteGroupRepository(
        reopenedDatabase,
      ).loadSnapshot(auth.userId);
      expect(offlineSnapshot.library?.id, importResult.libraryId);
      expect(
        offlineSnapshot.groups.map((item) => item.name),
        contains(group.name),
      );

      final restoreOutcome =
          await UserStateSyncEngine(
            userStateRepository: UserStateRepository(reopenedDatabase),
            syncQueueRepository: SyncQueueRepository(reopenedDatabase),
            apiClient: HttpUserStateSyncApiClient(httpClient: httpClient),
          ).sync(
            userId: auth.userId,
            deviceId: deviceId,
            sessionToken: auth.sessionToken,
            serverBaseUri: serverBaseUri,
            trigger: SyncTrigger.manualSettings,
          );
      expect(restoreOutcome.status, SyncOutcomeStatus.success);
      expect(restoreOutcome.pendingCount, 0);
    },
    timeout: const Timeout(Duration(seconds: 120)),
  );
}

Future<Directory> _createTempRoot(int runId) async {
  final base = await getTemporaryDirectory();
  final root = Directory(path.join(base.path, 'french_vocab_live_ui_$runId'));
  await root.create(recursive: true);
  return root;
}

Future<void> _expectLocalMasteredState({
  required AppDatabase appDatabase,
  required String userId,
  required String cardKey,
}) async {
  final db = await appDatabase.open();
  final rows = await db.query(
    'user_card_states',
    where: 'user_id = ? AND card_key = ?',
    whereArgs: [userId, cardKey],
    limit: 1,
  );
  expect(rows, hasLength(1));
  expect(rows.single['familiarity'], 10);
  expect(rows.single['is_mastered'], 1);
}

Future<void> _openDrawerDestination(WidgetTester tester, String label) async {
  await tester.tap(find.byTooltip('Open navigation'));
  await _pumpStable(tester);
  await tester.tap(find.text(label).last);
  await _pumpStable(tester);
}

Future<void> _pumpStable(WidgetTester tester) async {
  for (var frame = 0; frame < 8; frame += 1) {
    await tester.pump(const Duration(milliseconds: 80));
  }
}
