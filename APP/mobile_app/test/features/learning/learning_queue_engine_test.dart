import 'package:flutter_test/flutter_test.dart';
import 'package:french_vocab_mobile/data/db/app_database.dart';
import 'package:french_vocab_mobile/data/models/models.dart';
import 'package:french_vocab_mobile/data/repositories/group_repository.dart';
import 'package:french_vocab_mobile/data/repositories/repositories.dart'
    show LearningStateRepository, LibraryRepository, SqliteGroupRepository;
import 'package:french_vocab_mobile/features/learning/application/learning_queue_engine.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  group('LearningQueueEngine', () {
    const engine = LearningQueueEngine();
    final now = DateTime.utc(2026, 5, 13);

    test('builds deterministic queue with M09 inclusion and sorting', () {
      final round = engine.buildRound(
        userId: 'user-1',
        groupId: 'daily',
        snapshot: _snapshot(
          now: now,
          cards: <Card>[
            _card('chat_fr', 'chat', initialFamiliarity: 4),
            _card('ami_fr', 'ami', initialFamiliarity: 9),
            _card('banane_fr', 'banane', initialFamiliarity: 1),
            _card('zebre_fr', 'zebre', initialFamiliarity: 2),
            _card('pain_fr', 'pain', initialFamiliarity: 0),
            _card('chien_fr', 'chien', initialFamiliarity: 0),
            _card('livre_fr', 'livre', archived: true),
            _card('rose_fr', 'rose', initialFamiliarity: 0),
            _card('courir_fr', 'courir', wordType: 'verb'),
          ],
          memberships: const <CardGroupMembership>[
            CardGroupMembership(groupId: 'daily', cardKey: 'chat_fr'),
            CardGroupMembership(groupId: 'daily', cardKey: 'ami_fr'),
            CardGroupMembership(groupId: 'daily', cardKey: 'banane_fr'),
            CardGroupMembership(groupId: 'daily', cardKey: 'zebre_fr'),
            CardGroupMembership(groupId: 'daily', cardKey: 'pain_fr'),
            CardGroupMembership(groupId: 'daily', cardKey: 'chien_fr'),
            CardGroupMembership(groupId: 'daily', cardKey: 'livre_fr'),
            CardGroupMembership(groupId: 'daily', cardKey: 'rose_fr'),
            CardGroupMembership(groupId: 'daily', cardKey: 'courir_fr'),
            CardGroupMembership(groupId: 'review', cardKey: 'rose_fr'),
          ],
          userCardStates: <UserCardState>[
            _state(now: now, cardKey: 'ami_fr', familiarity: 1),
            _state(now: now, cardKey: 'pain_fr', familiarity: 10),
            _state(
              now: now,
              cardKey: 'chien_fr',
              familiarity: 3,
              isDeletedGlobal: true,
            ),
          ],
          userGroupRemovals: <UserGroupRemoval>[
            UserGroupRemoval(
              userId: 'user-1',
              groupId: 'daily',
              cardKey: 'rose_fr',
              isRemoved: true,
              updatedAt: now,
            ),
          ],
        ),
      );

      expect(round.items.map((item) => item.cardKey), <String>[
        'ami_fr',
        'banane_fr',
        'zebre_fr',
        'chat_fr',
      ]);
      expect(round.items.map((item) => item.familiarity), <int>[1, 1, 2, 4]);
    });

    test('uses card key as final tie-breaker for stable sorting', () {
      final round = engine.buildRound(
        userId: 'user-1',
        groupId: 'daily',
        snapshot: _snapshot(
          now: now,
          cards: <Card>[
            _card('delta_fr', 'ami', initialFamiliarity: 3),
            _card('alpha_fr', 'ami', initialFamiliarity: 3),
          ],
          memberships: const <CardGroupMembership>[
            CardGroupMembership(groupId: 'daily', cardKey: 'delta_fr'),
            CardGroupMembership(groupId: 'daily', cardKey: 'alpha_fr'),
          ],
        ),
      );

      expect(round.items.map((item) => item.cardKey), <String>[
        'alpha_fr',
        'delta_fr',
      ]);
    });

    test('keeps the active round order until the next round is rebuilt', () {
      final firstRound = engine.buildRound(
        userId: 'user-1',
        groupId: 'daily',
        snapshot: _snapshot(
          now: now,
          cards: <Card>[_card('chat_fr', 'chat'), _card('ami_fr', 'ami')],
          memberships: const <CardGroupMembership>[
            CardGroupMembership(groupId: 'daily', cardKey: 'chat_fr'),
            CardGroupMembership(groupId: 'daily', cardKey: 'ami_fr'),
          ],
        ),
      );
      final nextRound = engine.buildRound(
        userId: 'user-1',
        groupId: 'daily',
        snapshot: _snapshot(
          now: now,
          cards: <Card>[_card('chat_fr', 'chat'), _card('ami_fr', 'ami')],
          memberships: const <CardGroupMembership>[
            CardGroupMembership(groupId: 'daily', cardKey: 'chat_fr'),
            CardGroupMembership(groupId: 'daily', cardKey: 'ami_fr'),
          ],
          userCardStates: <UserCardState>[
            _state(now: now, cardKey: 'ami_fr', familiarity: 10),
          ],
        ),
      );

      expect(firstRound.items.map((item) => item.cardKey), <String>[
        'ami_fr',
        'chat_fr',
      ]);
      expect(nextRound.items.map((item) => item.cardKey), <String>['chat_fr']);
    });

    test('builds and recalculates from a real SQLite group snapshot', () async {
      final database = AppDatabase(
        databaseFactory: databaseFactoryFfi,
        databasePath: inMemoryDatabasePath,
      );
      addTearDown(database.close);

      final libraries = LibraryRepository(database);
      final learningStates = LearningStateRepository(database);
      final groups = SqliteGroupRepository(database);

      await libraries.importBundle(_sqliteBundle(now));
      await learningStates.setCardState(
        userId: 'user-1',
        cardKey: 'ami_fr',
        familiarity: 1,
        updatedAt: now,
      );
      await learningStates.markDeletedGlobal(
        userId: 'user-1',
        cardKey: 'chien_fr',
        isDeleted: true,
        updatedAt: now,
      );
      await learningStates.setGroupRemoval(
        userId: 'user-1',
        groupId: 'daily',
        cardKey: 'rose_fr',
        isRemoved: true,
        updatedAt: now,
      );

      final firstSnapshot = await groups.loadSnapshot('user-1');
      final firstRound = engine.buildRound(
        userId: 'user-1',
        groupId: 'daily',
        snapshot: firstSnapshot,
      );
      final reviewRound = engine.buildRound(
        userId: 'user-1',
        groupId: 'review',
        snapshot: firstSnapshot,
      );

      expect(firstRound.items.map((item) => item.cardKey), <String>[
        'ami_fr',
        'banane_fr',
        'chat_fr',
      ]);
      expect(firstRound.preloadPlanFor(0).textCardKeys, <String>[
        'ami_fr',
        'banane_fr',
        'chat_fr',
      ]);
      expect(reviewRound.items.map((item) => item.cardKey), <String>[
        'rose_fr',
      ]);

      await learningStates.setCardState(
        userId: 'user-1',
        cardKey: 'ami_fr',
        familiarity: 10,
        updatedAt: now.add(const Duration(minutes: 1)),
      );

      final nextSnapshot = await groups.loadSnapshot('user-1');
      final nextRound = engine.buildRound(
        userId: 'user-1',
        groupId: 'daily',
        snapshot: nextSnapshot,
      );

      expect(firstRound.items.map((item) => item.cardKey), <String>[
        'ami_fr',
        'banane_fr',
        'chat_fr',
      ]);
      expect(nextRound.items.map((item) => item.cardKey), <String>[
        'banane_fr',
        'chat_fr',
      ]);
    });

    test('marks the penultimate card as the next-round preparation point', () {
      final round = LearningQueueRound(
        groupId: 'daily',
        items: <LearningQueueItem>[
          _item('a_fr', 'a'),
          _item('b_fr', 'b'),
          _item('c_fr', 'c'),
          _item('d_fr', 'd'),
        ],
      );

      expect(round.shouldPrepareNextRound(0), isFalse);
      expect(round.shouldPrepareNextRound(1), isFalse);
      expect(round.shouldPrepareNextRound(2), isTrue);
      expect(round.shouldPrepareNextRound(3), isTrue);
    });

    test(
      'preload plan includes current and next two cards but only current audio',
      () {
        final round = LearningQueueRound(
          groupId: 'daily',
          items: <LearningQueueItem>[
            _item('a_fr', 'a'),
            _item('b_fr', 'b'),
            _item('c_fr', 'c'),
            _item('d_fr', 'd'),
          ],
        );

        final plan = round.preloadPlanFor(1);

        expect(plan.textCardKeys, <String>['b_fr', 'c_fr', 'd_fr']);
        expect(plan.imageCardKeys, <String>['b_fr', 'c_fr', 'd_fr']);
        expect(plan.audioCardKey, 'b_fr');
      },
    );

    test('empty round produces no preload plan or next-round trigger', () {
      const round = LearningQueueRound.empty(groupId: 'daily');

      expect(round.isEmpty, isTrue);
      expect(round.shouldPrepareNextRound(0), isFalse);
      expect(round.preloadPlanFor(0), LearningQueuePreloadPlan.empty);
    });
  });
}

GroupRepositorySnapshot _snapshot({
  required DateTime now,
  required List<Card> cards,
  required List<CardGroupMembership> memberships,
  List<UserCardState> userCardStates = const <UserCardState>[],
  List<UserGroupRemoval> userGroupRemovals = const <UserGroupRemoval>[],
}) {
  return GroupRepositorySnapshot(
    library: Library(
      id: 'library',
      version: 'test',
      name: 'French Nouns',
      createdAt: now,
      updatedAt: now,
    ),
    groups: <VocabularyGroup>[
      VocabularyGroup(
        id: 'daily',
        libraryId: 'library',
        name: 'Daily',
        sortOrder: 1,
      ),
      VocabularyGroup(
        id: 'review',
        libraryId: 'library',
        name: 'Review',
        sortOrder: 2,
      ),
    ],
    cards: cards,
    memberships: memberships,
    userCardStates: userCardStates,
    userGroupRemovals: userGroupRemovals,
    pendingSyncGroupIds: const <String>{},
    syncStatusText: 'Connected',
  );
}

Card _card(
  String cardKey,
  String frenchWord, {
  int initialFamiliarity = 0,
  bool archived = false,
  String wordType = WordTypes.noun,
}) {
  return Card(
    cardKey: cardKey,
    libraryId: 'library',
    wordType: wordType,
    frenchWord: frenchWord,
    initialFamiliarity: initialFamiliarity,
    archived: archived,
  );
}

UserCardState _state({
  required DateTime now,
  required String cardKey,
  required int familiarity,
  bool isDeletedGlobal = false,
}) {
  return UserCardState(
    userId: 'user-1',
    cardKey: cardKey,
    familiarity: familiarity,
    isMastered: familiarity == 10,
    isDeletedGlobal: isDeletedGlobal,
    updatedAt: now,
    syncStatus: SyncStatus.synced,
  );
}

LearningQueueItem _item(String cardKey, String frenchWord) {
  return LearningQueueItem(card: _card(cardKey, frenchWord), familiarity: 0);
}

LocalLibraryBundle _sqliteBundle(DateTime now) {
  return LocalLibraryBundle(
    library: Library(
      id: 'library',
      version: 'test',
      name: 'French Nouns',
      createdAt: now,
      updatedAt: now,
    ),
    groups: <VocabularyGroup>[
      VocabularyGroup(
        id: 'daily',
        libraryId: 'library',
        name: 'Daily',
        sortOrder: 1,
      ),
      VocabularyGroup(
        id: 'review',
        libraryId: 'library',
        name: 'Review',
        sortOrder: 2,
      ),
    ],
    cards: <Card>[
      _card('chat_fr', 'chat', initialFamiliarity: 4),
      _card('ami_fr', 'ami', initialFamiliarity: 9),
      _card('banane_fr', 'banane', initialFamiliarity: 1),
      _card('chien_fr', 'chien', initialFamiliarity: 2),
      _card('pain_fr', 'pain', initialFamiliarity: 10),
      _card('rose_fr', 'rose'),
    ],
    nounDetails: const <NounDetails>[
      NounDetails(
        cardKey: 'chat_fr',
        gender: Gender.masculine,
        mascSingular: 'chat',
        mascPlural: 'chats',
        femSingular: '0',
        femPlural: '0',
      ),
      NounDetails(
        cardKey: 'ami_fr',
        gender: Gender.masculine,
        mascSingular: 'ami',
        mascPlural: 'amis',
        femSingular: 'amie',
        femPlural: 'amies',
      ),
      NounDetails(
        cardKey: 'banane_fr',
        gender: Gender.feminine,
        mascSingular: '0',
        mascPlural: '0',
        femSingular: 'banane',
        femPlural: 'bananes',
      ),
      NounDetails(
        cardKey: 'chien_fr',
        gender: Gender.masculine,
        mascSingular: 'chien',
        mascPlural: 'chiens',
        femSingular: 'chienne',
        femPlural: 'chiennes',
      ),
      NounDetails(
        cardKey: 'pain_fr',
        gender: Gender.masculine,
        mascSingular: 'pain',
        mascPlural: 'pains',
        femSingular: '0',
        femPlural: '0',
      ),
      NounDetails(
        cardKey: 'rose_fr',
        gender: Gender.feminine,
        mascSingular: '0',
        mascPlural: '0',
        femSingular: 'rose',
        femPlural: 'roses',
      ),
    ],
    examples: const <Example>[],
    mediaAssets: const <MediaAsset>[],
    memberships: const <CardGroupMembership>[
      CardGroupMembership(groupId: 'daily', cardKey: 'chat_fr'),
      CardGroupMembership(groupId: 'daily', cardKey: 'ami_fr'),
      CardGroupMembership(groupId: 'daily', cardKey: 'banane_fr'),
      CardGroupMembership(groupId: 'daily', cardKey: 'chien_fr'),
      CardGroupMembership(groupId: 'daily', cardKey: 'pain_fr'),
      CardGroupMembership(groupId: 'daily', cardKey: 'rose_fr'),
      CardGroupMembership(groupId: 'review', cardKey: 'rose_fr'),
    ],
  );
}
