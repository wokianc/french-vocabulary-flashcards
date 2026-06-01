import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:french_vocab_mobile/data/api/mobile_contracts.dart';
import 'package:french_vocab_mobile/data/db/app_database.dart';
import 'package:french_vocab_mobile/data/models/models.dart' as model;
import 'package:french_vocab_mobile/data/repositories/repositories.dart';
import 'package:french_vocab_mobile/features/sync/sync.dart';
import 'package:path/path.dart' as path;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  late Directory tempDir;
  late AppDatabase appDatabase;
  late LibraryRepository libraries;
  late LearningStateRepository learningStates;
  late VisibilityRepository visibility;
  late ImageStateRepository imageStates;
  late SyncQueueRepository syncQueue;
  late UserStateRepository userStates;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('m05_sync_test_');
    appDatabase = AppDatabase(
      databaseFactory: databaseFactoryFfi,
      databasePath: path.join(tempDir.path, 'mobile.sqlite'),
    );
    libraries = LibraryRepository(appDatabase);
    learningStates = LearningStateRepository(appDatabase);
    visibility = VisibilityRepository(appDatabase);
    imageStates = ImageStateRepository(appDatabase);
    syncQueue = SyncQueueRepository(appDatabase);
    userStates = UserStateRepository(appDatabase);
    await libraries.importBundle(_bundle());
  });

  tearDown(() async {
    await appDatabase.close();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('pending changes survive app restart', () async {
    await userStates.saveTextOverride(
      userId: 'user-1',
      cardKey: 'chat_fr',
      fieldKey: model.EditableFieldKeys.zhTranslation,
      overrideText: '猫；猫咪',
      updatedAt: DateTime.utc(2026, 5, 13, 1),
    );

    expect(await syncQueue.pendingCount(userId: 'user-1'), 1);
    await appDatabase.close();

    final reopened = AppDatabase(
      databaseFactory: databaseFactoryFfi,
      databasePath: path.join(tempDir.path, 'mobile.sqlite'),
    );
    addTearDown(reopened.close);
    final reopenedQueue = SyncQueueRepository(reopened);
    final reopenedOverrides = TextOverrideRepository(reopened);

    final pending = await reopenedQueue.pending(userId: 'user-1');
    final overrides = await reopenedOverrides.overridesForCard(
      userId: 'user-1',
      cardKey: 'chat_fr',
    );

    expect(pending.single.entityType, SyncEntityTypes.userTextOverride);
    expect(overrides[model.EditableFieldKeys.zhTranslation], '猫；猫咪');
  });

  test('repeated pending changes for the same entity are coalesced', () async {
    await userStates.saveFamiliarityRating(
      userId: 'user-1',
      cardKey: 'chat_fr',
      familiarity: 3,
      visibilityStates: const {},
      updatedAt: DateTime.utc(2026, 5, 13, 1),
    );
    await userStates.saveFamiliarityRating(
      userId: 'user-1',
      cardKey: 'chat_fr',
      familiarity: 7,
      visibilityStates: const {},
      updatedAt: DateTime.utc(2026, 5, 13, 2),
    );

    final pending = await syncQueue.pending(userId: 'user-1');

    expect(pending, hasLength(1));
    expect(pending.single.entityType, SyncEntityTypes.userCardState);
    expect(pending.single.payload['familiarity'], 7);
    expect(pending.single.createdAt, DateTime.utc(2026, 5, 13, 1));
    expect(pending.single.updatedAt, DateTime.utc(2026, 5, 13, 2));
  });

  test('visibility and image draft are persisted only with familiarity',
      () async {
    final discarded = LearningCardStateDraft(
      userStateRepository: userStates,
    );
    discarded
      ..setVisibility(model.ElementKeys.translationBlock, false)
      ..setCurrentImageIndex(2)
      ..discard();

    expect(
      await visibility.visibilityForCard(
        userId: 'user-1',
        cardKey: 'chat_fr',
      ),
      isEmpty,
    );
    expect(
      await imageStates.currentImageIndex(
        userId: 'user-1',
        cardKey: 'chat_fr',
      ),
      isNull,
    );

    final committed = LearningCardStateDraft(
      userStateRepository: userStates,
    );
    await (committed
          ..setVisibility(model.ElementKeys.translationBlock, false)
          ..setCurrentImageIndex(3))
        .commitWithFamiliarity(
      userId: 'user-1',
      cardKey: 'chat_fr',
      familiarity: 10,
      updatedAt: DateTime.utc(2026, 5, 13, 2),
    );

    final cardState = await learningStates.getCardState(
      userId: 'user-1',
      cardKey: 'chat_fr',
    );
    final visible = await visibility.visibilityForCard(
      userId: 'user-1',
      cardKey: 'chat_fr',
    );
    final imageIndex = await imageStates.currentImageIndex(
      userId: 'user-1',
      cardKey: 'chat_fr',
    );

    expect(cardState?.familiarity, 10);
    expect(cardState?.isMastered, isTrue);
    expect(visible[model.ElementKeys.translationBlock], isFalse);
    expect(imageIndex, 3);
    expect(await syncQueue.pendingCount(userId: 'user-1'), 3);
  });

  test('sync pushes pending changes and applies pulled latest server state',
      () async {
    await userStates.saveFamiliarityRating(
      userId: 'user-1',
      cardKey: 'chat_fr',
      familiarity: 5,
      visibilityStates: const {},
      updatedAt: DateTime.utc(2026, 5, 13, 2),
    );
    final apiClient = FakeSyncApiClient(
      pushResponse: defaultPushResponse(acceptedCount: 1),
      pullResponse: defaultPullResponse(
        changes: SyncChanges(
          userCardState: [
            UserCardStateChange(
              cardKey: 'chat_fr',
              familiarity: 9,
              isMastered: false,
              updatedAt: DateTime.utc(2026, 5, 13, 3),
            ),
          ],
        ),
      ),
    );
    final engine = UserStateSyncEngine(
      userStateRepository: userStates,
      syncQueueRepository: syncQueue,
      apiClient: apiClient,
    );

    final outcome = await engine.sync(
      userId: 'user-1',
      deviceId: 'iphone-1',
      sessionToken: 'token',
      serverBaseUri: Uri.parse('http://127.0.0.1:8000'),
      trigger: SyncTrigger.learningSessionExit,
    );

    final cardState = await learningStates.getCardState(
      userId: 'user-1',
      cardKey: 'chat_fr',
    );

    expect(outcome.status, SyncOutcomeStatus.success);
    expect(outcome.trigger, SyncTrigger.learningSessionExit);
    expect(apiClient.lastPush?.changes.userCardState.single.familiarity, 5);
    expect(cardState?.familiarity, 9);
    expect(cardState?.syncStatus, model.SyncStatus.synced);
    expect(await syncQueue.pendingCount(userId: 'user-1'), 0);
    expect(await userStates.lastSuccessfulSyncAt(userId: 'user-1'), isNotNull);
  });

  test('stale conflict is cleared after pull applies newer server value',
      () async {
    await userStates.saveFamiliarityRating(
      userId: 'user-1',
      cardKey: 'chat_fr',
      familiarity: 4,
      visibilityStates: const {},
      updatedAt: DateTime.utc(2026, 5, 13, 2),
    );
    final apiClient = FakeSyncApiClient(
      pushResponse: defaultPushResponse(
        acceptedCount: 0,
        rejectedCount: 1,
        ignoredCount: 1,
        rejections: const [
          {
            'entity_type': SyncEntityTypes.userCardState,
            'entity_key': 'chat_fr',
            'reason': 'stale_update',
          },
        ],
      ),
      pullResponse: defaultPullResponse(
        changes: SyncChanges(
          userCardState: [
            UserCardStateChange(
              cardKey: 'chat_fr',
              familiarity: 8,
              updatedAt: DateTime.utc(2026, 5, 13, 3),
            ),
          ],
        ),
      ),
    );
    final engine = UserStateSyncEngine(
      userStateRepository: userStates,
      syncQueueRepository: syncQueue,
      apiClient: apiClient,
    );

    final outcome = await engine.sync(
      userId: 'user-1',
      deviceId: 'iphone-1',
      sessionToken: 'token',
      serverBaseUri: Uri.parse('http://127.0.0.1:8000'),
    );

    final db = await appDatabase.open();
    final queueRows = await db.query('sync_queue');
    final cardState = await learningStates.getCardState(
      userId: 'user-1',
      cardKey: 'chat_fr',
    );

    expect(outcome.ignoredCount, 1);
    expect(cardState?.familiarity, 8);
    expect(cardState?.syncStatus, model.SyncStatus.synced);
    expect(queueRows.single['status'], 'synced');
    expect(await syncQueue.pendingCount(userId: 'user-1'), 0);
  });

  test('local text override restore beats older pulled override', () async {
    await userStates.applyRemoteChanges(
      userId: 'user-1',
      changes: SyncChanges(
        userTextOverrides: [
          UserTextOverrideChange(
            cardKey: 'chat_fr',
            fieldKey: model.EditableFieldKeys.enTranslation,
            overrideText: 'local base',
            updatedAt: DateTime.utc(2026, 5, 13, 1),
          ),
        ],
      ),
    );
    await userStates.saveTextOverride(
      userId: 'user-1',
      cardKey: 'chat_fr',
      fieldKey: model.EditableFieldKeys.enTranslation,
      overrideText: null,
      updatedAt: DateTime.utc(2026, 5, 13, 3),
    );

    await userStates.applyRemoteChanges(
      userId: 'user-1',
      changes: SyncChanges(
        userTextOverrides: [
          UserTextOverrideChange(
            cardKey: 'chat_fr',
            fieldKey: model.EditableFieldKeys.enTranslation,
            overrideText: 'stale server',
            updatedAt: DateTime.utc(2026, 5, 13, 2),
          ),
        ],
      ),
    );

    final overrides =
        await TextOverrideRepository(appDatabase).overridesForCard(
      userId: 'user-1',
      cardKey: 'chat_fr',
    );

    expect(overrides, isNot(contains(model.EditableFieldKeys.enTranslation)));
    expect(await syncQueue.pendingCount(userId: 'user-1'), 1);
  });

  test('newer pulled text override clears pending local restore', () async {
    await userStates.applyRemoteChanges(
      userId: 'user-1',
      changes: SyncChanges(
        userTextOverrides: [
          UserTextOverrideChange(
            cardKey: 'chat_fr',
            fieldKey: model.EditableFieldKeys.enTranslation,
            overrideText: 'local base',
            updatedAt: DateTime.utc(2026, 5, 13, 1),
          ),
        ],
      ),
    );
    await userStates.saveTextOverride(
      userId: 'user-1',
      cardKey: 'chat_fr',
      fieldKey: model.EditableFieldKeys.enTranslation,
      overrideText: null,
      updatedAt: DateTime.utc(2026, 5, 13, 2),
    );

    await userStates.applyRemoteChanges(
      userId: 'user-1',
      changes: SyncChanges(
        userTextOverrides: [
          UserTextOverrideChange(
            cardKey: 'chat_fr',
            fieldKey: model.EditableFieldKeys.enTranslation,
            overrideText: 'server wins',
            updatedAt: DateTime.utc(2026, 5, 13, 3),
          ),
        ],
      ),
      appliedAt: DateTime.utc(2026, 5, 13, 4),
    );

    final overrides =
        await TextOverrideRepository(appDatabase).overridesForCard(
      userId: 'user-1',
      cardKey: 'chat_fr',
    );

    expect(overrides[model.EditableFieldKeys.enTranslation], 'server wins');
    expect(await syncQueue.pendingCount(userId: 'user-1'), 0);
  });

  test('local group restore beats older pulled group removal', () async {
    await userStates.applyRemoteChanges(
      userId: 'user-1',
      changes: SyncChanges(
        userGroupRemovedCards: [
          UserGroupRemovedCardChange(
            groupId: 'animals',
            cardKey: 'chat_fr',
            isRemoved: true,
            updatedAt: DateTime.utc(2026, 5, 13, 1),
          ),
        ],
      ),
    );
    await userStates.saveGroupRemoval(
      userId: 'user-1',
      groupId: 'animals',
      cardKey: 'chat_fr',
      isRemoved: false,
      updatedAt: DateTime.utc(2026, 5, 13, 3),
    );

    await userStates.applyRemoteChanges(
      userId: 'user-1',
      changes: SyncChanges(
        userGroupRemovedCards: [
          UserGroupRemovedCardChange(
            groupId: 'animals',
            cardKey: 'chat_fr',
            isRemoved: true,
            updatedAt: DateTime.utc(2026, 5, 13, 2),
          ),
        ],
      ),
    );

    final db = await appDatabase.open();
    final removalRows = await db.query(
      'user_group_removals',
      where: 'user_id = ? AND group_id = ? AND card_key = ?',
      whereArgs: ['user-1', 'animals', 'chat_fr'],
    );

    expect(removalRows, isEmpty);
    expect(await syncQueue.pendingCount(userId: 'user-1'), 1);
  });

  test('network failure keeps pending queue for later retry', () async {
    await userStates.saveTextOverride(
      userId: 'user-1',
      cardKey: 'chat_fr',
      fieldKey: model.EditableFieldKeys.enTranslation,
      overrideText: 'house cat',
      updatedAt: DateTime.utc(2026, 5, 13, 2),
    );
    final engine = UserStateSyncEngine(
      userStateRepository: userStates,
      syncQueueRepository: syncQueue,
      apiClient: FakeSyncApiClient(
        pushError: const SyncApiException(
          SyncApiFailureKind.network,
          'offline',
        ),
      ),
    );

    final outcome = await engine.sync(
      userId: 'user-1',
      deviceId: 'iphone-1',
      sessionToken: 'token',
      serverBaseUri: Uri.parse('http://127.0.0.1:8000'),
    );

    final pending = await syncQueue.pending(userId: 'user-1');
    expect(outcome.status, SyncOutcomeStatus.offline);
    expect(outcome.pendingCount, 1);
    expect(pending.single.attemptCount, 1);
    expect(pending.single.lastError, 'offline');
    expect(pending.single.updatedAt, DateTime.utc(2026, 5, 13, 2));

    await userStates.applyRemoteChanges(
      userId: 'user-1',
      changes: SyncChanges(
        userTextOverrides: [
          UserTextOverrideChange(
            cardKey: 'chat_fr',
            fieldKey: model.EditableFieldKeys.enTranslation,
            overrideText: 'server retry value',
            updatedAt: DateTime.utc(2026, 5, 13, 3),
          ),
        ],
      ),
      appliedAt: DateTime.utc(2026, 5, 13, 4),
    );
    final overrides =
        await TextOverrideRepository(appDatabase).overridesForCard(
      userId: 'user-1',
      cardKey: 'chat_fr',
    );

    expect(
        overrides[model.EditableFieldKeys.enTranslation], 'server retry value');
    expect(await syncQueue.pendingCount(userId: 'user-1'), 0);
  });
}

final class FakeSyncApiClient implements UserStateSyncApiClient {
  FakeSyncApiClient({
    SyncPushResponse? pushResponse,
    SyncPullResponse? pullResponse,
    SyncApiException? pushError,
    SyncApiException? pullError,
  })  : _pushResponse = pushResponse ?? defaultPushResponse(),
        _pullResponse = pullResponse ?? defaultPullResponse(),
        _pushError = pushError,
        _pullError = pullError;

  final SyncPushResponse _pushResponse;
  final SyncPullResponse _pullResponse;
  final SyncApiException? _pushError;
  final SyncApiException? _pullError;

  SyncPushRequest? lastPush;

  @override
  Future<SyncPushResponse> push({
    required Uri serverBaseUri,
    required String sessionToken,
    required SyncPushRequest request,
  }) async {
    lastPush = request;
    final error = _pushError;
    if (error != null) {
      throw error;
    }
    return _pushResponse;
  }

  @override
  Future<SyncPullResponse> pull({
    required Uri serverBaseUri,
    required String sessionToken,
    required DateTime? since,
  }) async {
    final error = _pullError;
    if (error != null) {
      throw error;
    }
    return _pullResponse;
  }
}

SyncPushResponse defaultPushResponse({
  int acceptedCount = 0,
  int rejectedCount = 0,
  int ignoredCount = 0,
  List<Map<String, Object?>> rejections = const [],
}) {
  return SyncPushResponse.fromJson({
    'accepted_count': acceptedCount,
    'rejected_count': rejectedCount,
    'ignored_count': ignoredCount,
    'server_time': '2026-05-13T03:00:00Z',
    'session_expires_at': '2026-06-12T03:00:00Z',
    'rejections': rejections,
  });
}

SyncPullResponse defaultPullResponse({
  SyncChanges changes = const SyncChanges(),
}) {
  return SyncPullResponse.fromJson({
    'server_time': '2026-05-13T03:00:00Z',
    'session_expires_at': '2026-06-12T03:00:00Z',
    'changes': changes.toJson(),
  });
}

LocalLibraryBundle _bundle() {
  final now = DateTime.utc(2026, 5, 13);
  return LocalLibraryBundle(
    library: model.Library(
      id: 'default',
      version: 'v1',
      name: 'Default French Library',
      createdAt: now,
      updatedAt: now,
    ),
    groups: [
      model.VocabularyGroup(
        id: 'animals',
        libraryId: 'default',
        name: 'Animals',
        sortOrder: 1,
      ),
    ],
    cards: [
      model.Card(
        cardKey: 'chat_fr',
        libraryId: 'default',
        wordType: 'noun',
        frenchWord: 'chat',
        zhTranslation: '猫',
        enTranslation: 'cat',
        conceptExplanation: 'A small domestic animal.',
        initialFamiliarity: 0,
        archived: false,
      ),
    ],
    nounDetails: [
      model.NounDetails(
        cardKey: 'chat_fr',
        gender: model.Gender.masculine,
        mascSingular: 'un chat',
        mascPlural: 'des chats',
        femSingular: '0',
        femPlural: '0',
      ),
    ],
    examples: const [],
    mediaAssets: const [],
    memberships: [
      model.CardGroupMembership(
        groupId: 'animals',
        cardKey: 'chat_fr',
        sortOrder: 1,
      ),
    ],
  );
}
