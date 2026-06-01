import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:french_vocab_mobile/app/app_state.dart';
import 'package:french_vocab_mobile/core/design/design.dart';
import 'package:french_vocab_mobile/data/db/app_database.dart';
import 'package:french_vocab_mobile/data/fixtures/dev_library_fixture.dart';
import 'package:french_vocab_mobile/data/models/models.dart' as models;
import 'package:french_vocab_mobile/data/repositories/repositories.dart';
import 'package:french_vocab_mobile/features/learning/application/learning_queue_builder.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  const userId = DevLibraryFixture.defaultUserId;
  const queueBuilder = LearningQueueBuilder();

  test('M22 dev fixture covers no-server French noun edge cases', () {
    final bundle = DevLibraryFixture.bundle();

    expect(bundle.groups.map((group) => group.name), [
      'Animals',
      'Daily Food',
      'Empty Practice',
    ]);
    expect(bundle.cards, hasLength(greaterThanOrEqualTo(8)));
    expect(
      bundle.cards.every(
        (card) =>
            card.wordType == models.WordTypes.noun &&
            card.cardKey.endsWith('_fr'),
      ),
      isTrue,
    );
    expect(
      bundle.nounDetails.map((details) => details.gender).toSet(),
      containsAll(<models.Gender>{
        models.Gender.masculine,
        models.Gender.feminine,
        models.Gender.masculineAndFeminine,
      }),
    );

    final imageCardKeys = bundle.mediaAssets
        .where((asset) => asset.type == models.MediaAssetType.image)
        .map((asset) => asset.cardKey)
        .toSet();
    expect(imageCardKeys, contains('chat_fr'));
    expect(imageCardKeys, isNot(contains('pain_fr')));

    final missingAudio = bundle.mediaAssets.singleWhere(
      (asset) =>
          asset.cardKey == 'chien_fr' &&
          asset.type == models.MediaAssetType.wordAudio,
    );
    expect(missingAudio.isMissing, isTrue);
    expect(missingAudio.localPath, isEmpty);

    final sharedMemberships = bundle.memberships
        .where((membership) => membership.cardKey == 'poulet_fr')
        .map((membership) => membership.groupId)
        .toSet();
    expect(sharedMemberships, {'animals', 'daily-food'});

    final emptyExample2 = bundle.examples.singleWhere(
      (example) => example.cardKey == 'pomme_fr' && example.exampleIndex == 2,
    );
    expect(emptyExample2.fr, isEmpty);
    expect(emptyExample2.zh, isEmpty);
    expect(emptyExample2.en, isEmpty);
  });

  test(
    'queue sorting excludes mastered, deleted, removed, and archived cards',
    () {
      final snapshot = _queueSnapshot(userId);

      final queue = queueBuilder.build(
        snapshot: snapshot,
        groupId: 'animals',
        userId: userId,
      );

      expect(queue.map((item) => item.cardKey), ['aigle_fr', 'chien_fr']);
      expect(queue.map((item) => item.familiarity), [2, 2]);
    },
  );

  test('familiarity save queues user state without mutating content', () async {
    final harness = await _Harness.create(userId: userId);
    addTearDown(harness.dispose);

    await harness.userStates.saveFamiliarityRating(
      userId: userId,
      cardKey: 'poulet_fr',
      familiarity: 8,
      visibilityStates: const {models.ElementKeys.translationBlock: false},
      currentImageIndex: 1,
      updatedAt: DateTime.utc(2026, 5, 13, 13),
    );

    final contentCard = await harness.libraries.getCard('poulet_fr');
    final snapshot = await harness.groups.loadSnapshot(userId);
    final animalsQueue = queueBuilder.build(
      snapshot: snapshot,
      groupId: 'animals',
      userId: userId,
    );
    final foodQueue = queueBuilder.build(
      snapshot: snapshot,
      groupId: 'daily-food',
      userId: userId,
    );

    expect(contentCard?.initialFamiliarity, 4);
    expect(
      animalsQueue
          .singleWhere((item) => item.cardKey == 'poulet_fr')
          .familiarity,
      8,
    );
    expect(
      foodQueue.singleWhere((item) => item.cardKey == 'poulet_fr').familiarity,
      8,
    );
    expect(await harness.syncQueue.pendingCount(userId: userId), 3);
  });

  test(
    'global delete removes a shared card everywhere but group removal does not',
    () async {
      final harness = await _Harness.create(userId: userId);
      addTearDown(harness.dispose);

      await harness.userStates.saveGlobalDeletion(
        userId: userId,
        cardKey: 'poulet_fr',
        isDeletedGlobal: true,
        updatedAt: DateTime.utc(2026, 5, 13, 14),
      );

      var snapshot = await harness.groups.loadSnapshot(userId);
      expect(
        queueBuilder
            .build(snapshot: snapshot, groupId: 'animals', userId: userId)
            .map((item) => item.cardKey),
        isNot(contains('poulet_fr')),
      );
      expect(
        queueBuilder
            .build(snapshot: snapshot, groupId: 'daily-food', userId: userId)
            .map((item) => item.cardKey),
        isNot(contains('poulet_fr')),
      );

      await harness.userStates.saveGlobalDeletion(
        userId: userId,
        cardKey: 'poulet_fr',
        isDeletedGlobal: false,
        updatedAt: DateTime.utc(2026, 5, 13, 15),
      );
      await harness.userStates.saveGroupRemoval(
        userId: userId,
        groupId: 'animals',
        cardKey: 'poulet_fr',
        isRemoved: true,
        updatedAt: DateTime.utc(2026, 5, 13, 16),
      );

      snapshot = await harness.groups.loadSnapshot(userId);
      expect(
        queueBuilder
            .build(snapshot: snapshot, groupId: 'animals', userId: userId)
            .map((item) => item.cardKey),
        isNot(contains('poulet_fr')),
      );
      expect(
        queueBuilder
            .build(snapshot: snapshot, groupId: 'daily-food', userId: userId)
            .map((item) => item.cardKey),
        contains('poulet_fr'),
      );
    },
  );

  test('text override display map clears after restore default', () async {
    final harness = await _Harness.create(userId: userId);
    addTearDown(harness.dispose);

    await harness.userStates.saveTextOverride(
      userId: userId,
      cardKey: 'chat_fr',
      fieldKey: models.EditableFieldKeys.zhTranslation,
      overrideText: '猫咪',
      updatedAt: DateTime.utc(2026, 5, 13, 17),
    );
    var overrides = await harness.overrides.overridesForCard(
      userId: userId,
      cardKey: 'chat_fr',
    );
    expect(overrides[models.EditableFieldKeys.zhTranslation], '猫咪');

    await harness.userStates.saveTextOverride(
      userId: userId,
      cardKey: 'chat_fr',
      fieldKey: models.EditableFieldKeys.zhTranslation,
      overrideText: null,
      updatedAt: DateTime.utc(2026, 5, 13, 18),
    );
    overrides = await harness.overrides.overridesForCard(
      userId: userId,
      cardKey: 'chat_fr',
    );
    final pending = await harness.syncQueue.pending(userId: userId);

    expect(overrides, isNot(contains(models.EditableFieldKeys.zhTranslation)));
    expect(
      pending.where(
        (item) => item.entityType == SyncEntityTypes.userTextOverride,
      ),
      hasLength(1),
    );
  });

  test('expired-session state locks learning entry', () {
    final controller = AppStateController.lockedForTesting();
    addTearDown(controller.dispose);

    expect(controller.state.isLocked, isTrue);
    expect(controller.state.canEnterLearning, isFalse);
    expect(controller.state.statusText, 'Session expired · Login required');
  });

  testWidgets('audio tap does not toggle a parent hideable block', (
    tester,
  ) async {
    var audioTaps = 0;
    var parentTaps = 0;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.navyTheme(),
        home: Scaffold(
          body: GestureDetector(
            key: const ValueKey<String>('hideable-parent'),
            onTap: () => parentTaps += 1,
            child: Center(
              child: AudioControlButton(
                key: const ValueKey<String>('word-audio'),
                semanticLabel: 'Word audio',
                state: AudioControlState.ready,
                onPressed: () => audioTaps += 1,
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.byKey(const ValueKey<String>('word-audio')));

    expect(audioTaps, 1);
    expect(parentTaps, 0);
  });
}

models.UserCardState _state({
  required String userId,
  required String cardKey,
  required int familiarity,
  bool isDeletedGlobal = false,
}) {
  return models.UserCardState(
    userId: userId,
    cardKey: cardKey,
    familiarity: familiarity,
    isMastered: familiarity == 10,
    isDeletedGlobal: isDeletedGlobal,
    updatedAt: DateTime.utc(2026, 5, 13, 12),
    syncStatus: models.SyncStatus.synced,
  );
}

GroupRepositorySnapshot _queueSnapshot(String userId) {
  final archivedCard = models.Card(
    cardKey: 'zebre_fr',
    libraryId: DevLibraryFixture.library.id,
    wordType: models.WordTypes.noun,
    frenchWord: 'zebre',
    initialFamiliarity: 0,
    archived: true,
  );

  return GroupRepositorySnapshot(
    library: DevLibraryFixture.library,
    groups: DevLibraryFixture.groups,
    cards: <models.Card>[...DevLibraryFixture.cards, archivedCard],
    memberships: <models.CardGroupMembership>[
      ...DevLibraryFixture.memberships,
      const models.CardGroupMembership(
        groupId: 'animals',
        cardKey: 'zebre_fr',
        sortOrder: 99,
      ),
    ],
    userCardStates: <models.UserCardState>[
      _state(
        userId: userId,
        cardKey: 'chat_fr',
        familiarity: 1,
        isDeletedGlobal: true,
      ),
      _state(userId: userId, cardKey: 'chien_fr', familiarity: 2),
      _state(userId: userId, cardKey: 'souris_fr', familiarity: 10),
      _state(userId: userId, cardKey: 'aigle_fr', familiarity: 2),
      _state(userId: userId, cardKey: 'poulet_fr', familiarity: 0),
    ],
    userGroupRemovals: <models.UserGroupRemoval>[
      models.UserGroupRemoval(
        userId: userId,
        groupId: 'animals',
        cardKey: 'poulet_fr',
        isRemoved: true,
        updatedAt: DateTime.utc(2026, 5, 13, 12),
      ),
    ],
    pendingSyncGroupIds: const <String>{},
    syncStatusText: 'Connected · Synced',
  );
}

final class _Harness {
  _Harness._({
    required this.temp,
    required this.database,
    required this.libraries,
    required this.groups,
    required this.userStates,
    required this.overrides,
    required this.syncQueue,
  });

  final Directory temp;
  final AppDatabase database;
  final LibraryRepository libraries;
  final SqliteGroupRepository groups;
  final UserStateRepository userStates;
  final TextOverrideRepository overrides;
  final SyncQueueRepository syncQueue;

  static Future<_Harness> create({required String userId}) async {
    final temp = await Directory.systemTemp.createTemp('m22_fixtures_');
    final database = AppDatabase(
      databaseFactory: databaseFactoryFfi,
      databasePath: '${temp.path}/mobile.sqlite',
    );
    final libraries = LibraryRepository(database);
    final learning = LearningStateRepository(database);
    final groups = SqliteGroupRepository(database);
    final userStates = UserStateRepository(database);
    final overrides = TextOverrideRepository(database);
    final syncQueue = SyncQueueRepository(database);

    await libraries.importBundle(DevLibraryFixture.bundle());
    await learning.ensureInitialStatesForLibrary(
      userId: userId,
      libraryId: DevLibraryFixture.library.id,
      now: DevLibraryFixture.timestamp,
    );

    return _Harness._(
      temp: temp,
      database: database,
      libraries: libraries,
      groups: groups,
      userStates: userStates,
      overrides: overrides,
      syncQueue: syncQueue,
    );
  }

  Future<void> dispose() async {
    await database.close();
    if (await temp.exists()) {
      await temp.delete(recursive: true);
    }
  }
}
