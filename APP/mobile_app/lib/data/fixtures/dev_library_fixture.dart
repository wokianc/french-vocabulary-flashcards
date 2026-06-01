import '../models/models.dart';
import '../repositories/group_repository.dart';

abstract final class DevLibraryFixture {
  static const defaultUserId = 'local-user';
  static final DateTime timestamp = DateTime.utc(2026, 5, 13, 12);

  static final Library library = Library(
    id: 'library-french-nouns-dev',
    version: 'm22-dev-20260513',
    name: 'French Nouns',
    createdAt: timestamp,
    updatedAt: timestamp,
  );

  static const groups = <VocabularyGroup>[
    VocabularyGroup(
      id: 'animals',
      libraryId: 'library-french-nouns-dev',
      name: 'Animals',
      sortOrder: 1,
    ),
    VocabularyGroup(
      id: 'daily-food',
      libraryId: 'library-french-nouns-dev',
      name: 'Daily Food',
      sortOrder: 2,
    ),
    VocabularyGroup(
      id: 'empty-practice',
      libraryId: 'library-french-nouns-dev',
      name: 'Empty Practice',
      sortOrder: 3,
    ),
  ];

  static const cards = <Card>[
    Card(
      cardKey: 'chat_fr',
      libraryId: 'library-french-nouns-dev',
      wordType: WordTypes.noun,
      frenchWord: 'chat',
      zhTranslation: '猫',
      enTranslation: 'cat',
      conceptExplanation: 'A small domestic animal.',
      initialFamiliarity: 3,
      archived: false,
    ),
    Card(
      cardKey: 'chien_fr',
      libraryId: 'library-french-nouns-dev',
      wordType: WordTypes.noun,
      frenchWord: 'chien',
      zhTranslation: '狗',
      enTranslation: 'dog',
      conceptExplanation: 'A domestic animal with a missing word audio file.',
      initialFamiliarity: 1,
      archived: false,
    ),
    Card(
      cardKey: 'souris_fr',
      libraryId: 'library-french-nouns-dev',
      wordType: WordTypes.noun,
      frenchWord: 'souris',
      zhTranslation: '老鼠',
      enTranslation: 'mouse',
      conceptExplanation: 'A small feminine animal noun.',
      initialFamiliarity: 2,
      archived: false,
    ),
    Card(
      cardKey: 'aigle_fr',
      libraryId: 'library-french-nouns-dev',
      wordType: WordTypes.noun,
      frenchWord: 'aigle',
      zhTranslation: '鹰',
      enTranslation: 'eagle',
      conceptExplanation: 'A noun that can be masculine or feminine.',
      initialFamiliarity: 0,
      archived: false,
    ),
    Card(
      cardKey: 'poulet_fr',
      libraryId: 'library-french-nouns-dev',
      wordType: WordTypes.noun,
      frenchWord: 'poulet',
      zhTranslation: '鸡',
      enTranslation: 'chicken',
      conceptExplanation: 'Shared across Animals and Daily Food.',
      initialFamiliarity: 4,
      archived: false,
    ),
    Card(
      cardKey: 'pain_fr',
      libraryId: 'library-french-nouns-dev',
      wordType: WordTypes.noun,
      frenchWord: 'pain',
      zhTranslation: '面包',
      enTranslation: 'bread',
      conceptExplanation: 'A food card with no image asset.',
      initialFamiliarity: 6,
      archived: false,
    ),
    Card(
      cardKey: 'pomme_fr',
      libraryId: 'library-french-nouns-dev',
      wordType: WordTypes.noun,
      frenchWord: 'pomme',
      zhTranslation: '苹果',
      enTranslation: 'apple',
      conceptExplanation: 'A feminine food noun with an empty second example.',
      initialFamiliarity: 5,
      archived: false,
    ),
    Card(
      cardKey: 'cafe_fr',
      libraryId: 'library-french-nouns-dev',
      wordType: WordTypes.noun,
      frenchWord: 'cafe',
      zhTranslation: '咖啡',
      enTranslation: 'coffee',
      conceptExplanation: 'A compact food vocabulary fixture card.',
      initialFamiliarity: 8,
      archived: false,
    ),
  ];

  static const nounDetails = <NounDetails>[
    NounDetails(
      cardKey: 'chat_fr',
      gender: Gender.masculine,
      mascSingular: 'un chat',
      mascPlural: 'des chats',
      femSingular: '0',
      femPlural: '0',
    ),
    NounDetails(
      cardKey: 'chien_fr',
      gender: Gender.masculine,
      mascSingular: 'un chien',
      mascPlural: 'des chiens',
      femSingular: 'une chienne',
      femPlural: 'des chiennes',
    ),
    NounDetails(
      cardKey: 'souris_fr',
      gender: Gender.feminine,
      mascSingular: '0',
      mascPlural: '0',
      femSingular: 'une souris',
      femPlural: 'des souris',
    ),
    NounDetails(
      cardKey: 'aigle_fr',
      gender: Gender.masculineAndFeminine,
      mascSingular: 'un aigle',
      mascPlural: 'des aigles',
      femSingular: 'une aigle',
      femPlural: 'des aigles',
    ),
    NounDetails(
      cardKey: 'poulet_fr',
      gender: Gender.masculine,
      mascSingular: 'un poulet',
      mascPlural: 'des poulets',
      femSingular: '0',
      femPlural: '0',
    ),
    NounDetails(
      cardKey: 'pain_fr',
      gender: Gender.masculine,
      mascSingular: 'un pain',
      mascPlural: 'des pains',
      femSingular: '0',
      femPlural: '0',
    ),
    NounDetails(
      cardKey: 'pomme_fr',
      gender: Gender.feminine,
      mascSingular: '0',
      mascPlural: '0',
      femSingular: 'une pomme',
      femPlural: 'des pommes',
    ),
    NounDetails(
      cardKey: 'cafe_fr',
      gender: Gender.masculine,
      mascSingular: 'un cafe',
      mascPlural: 'des cafes',
      femSingular: '0',
      femPlural: '0',
    ),
  ];

  static const examples = <Example>[
    Example(
      id: 'chat_fr:1',
      cardKey: 'chat_fr',
      exampleIndex: 1,
      fr: 'Le chat dort.',
      zh: '猫在睡觉。',
      en: 'The cat sleeps.',
    ),
    Example(
      id: 'chien_fr:1',
      cardKey: 'chien_fr',
      exampleIndex: 1,
      fr: 'Le chien court.',
      zh: '狗在跑。',
      en: 'The dog runs.',
    ),
    Example(
      id: 'souris_fr:1',
      cardKey: 'souris_fr',
      exampleIndex: 1,
      fr: 'La souris est petite.',
      zh: '老鼠很小。',
      en: 'The mouse is small.',
    ),
    Example(
      id: 'aigle_fr:1',
      cardKey: 'aigle_fr',
      exampleIndex: 1,
      fr: "L'aigle vole.",
      zh: '鹰在飞。',
      en: 'The eagle flies.',
    ),
    Example(
      id: 'poulet_fr:1',
      cardKey: 'poulet_fr',
      exampleIndex: 1,
      fr: 'Le poulet est chaud.',
      zh: '鸡肉是热的。',
      en: 'The chicken is hot.',
    ),
    Example(
      id: 'pain_fr:1',
      cardKey: 'pain_fr',
      exampleIndex: 1,
      fr: 'Le pain est frais.',
      zh: '面包很新鲜。',
      en: 'The bread is fresh.',
    ),
    Example(
      id: 'pomme_fr:1',
      cardKey: 'pomme_fr',
      exampleIndex: 1,
      fr: 'La pomme est rouge.',
      zh: '苹果是红色的。',
      en: 'The apple is red.',
    ),
    Example(
      id: 'pomme_fr:2',
      cardKey: 'pomme_fr',
      exampleIndex: 2,
      fr: '',
      zh: '',
      en: '',
    ),
    Example(
      id: 'cafe_fr:1',
      cardKey: 'cafe_fr',
      exampleIndex: 1,
      fr: 'Le cafe est chaud.',
      zh: '咖啡是热的。',
      en: 'The coffee is hot.',
    ),
  ];

  static const mediaAssets = <MediaAsset>[
    MediaAsset(
      id: 'chat_fr:image:1',
      cardKey: 'chat_fr',
      type: MediaAssetType.image,
      index: 1,
      localPath: 'fixtures/images/chat_fr.jpg',
      remotePath: 'assets/images/chat_fr.jpg',
      sha256: null,
      mimeType: 'image/jpeg',
      sizeBytes: 0,
      isMissing: false,
    ),
    MediaAsset(
      id: 'chien_fr:word_audio:0',
      cardKey: 'chien_fr',
      type: MediaAssetType.wordAudio,
      index: 0,
      localPath: '',
      remotePath: null,
      sha256: null,
      mimeType: 'audio/mpeg',
      sizeBytes: 0,
      isMissing: true,
    ),
  ];

  static const memberships = <CardGroupMembership>[
    CardGroupMembership(groupId: 'animals', cardKey: 'chat_fr', sortOrder: 1),
    CardGroupMembership(groupId: 'animals', cardKey: 'chien_fr', sortOrder: 2),
    CardGroupMembership(groupId: 'animals', cardKey: 'souris_fr', sortOrder: 3),
    CardGroupMembership(groupId: 'animals', cardKey: 'aigle_fr', sortOrder: 4),
    CardGroupMembership(groupId: 'animals', cardKey: 'poulet_fr', sortOrder: 5),
    CardGroupMembership(
      groupId: 'daily-food',
      cardKey: 'poulet_fr',
      sortOrder: 1,
    ),
    CardGroupMembership(
      groupId: 'daily-food',
      cardKey: 'pain_fr',
      sortOrder: 2,
    ),
    CardGroupMembership(
      groupId: 'empty-practice',
      cardKey: 'pain_fr',
      sortOrder: 1,
    ),
    CardGroupMembership(
      groupId: 'daily-food',
      cardKey: 'pomme_fr',
      sortOrder: 3,
    ),
    CardGroupMembership(
      groupId: 'daily-food',
      cardKey: 'cafe_fr',
      sortOrder: 4,
    ),
  ];

  static LocalLibraryBundle bundle() {
    return LocalLibraryBundle(
      library: library,
      groups: groups,
      cards: cards,
      nounDetails: nounDetails,
      examples: examples,
      mediaAssets: mediaAssets,
      memberships: memberships,
    );
  }

  static GroupRepositorySnapshot snapshot({String userId = defaultUserId}) {
    return GroupRepositorySnapshot(
      library: library,
      groups: groups,
      cards: cards,
      memberships: memberships,
      userCardStates: _userCardStates(userId),
      userGroupRemovals: <UserGroupRemoval>[
        UserGroupRemoval(
          userId: userId,
          groupId: 'empty-practice',
          cardKey: 'pain_fr',
          isRemoved: true,
          updatedAt: timestamp,
        ),
      ],
      pendingSyncGroupIds: const <String>{'daily-food'},
      syncStatusText: 'Server offline · Local mode',
    );
  }

  static List<UserCardState> _userCardStates(String userId) {
    return <UserCardState>[
      _state(userId: userId, cardKey: 'chat_fr', familiarity: 7),
      _state(userId: userId, cardKey: 'chien_fr', familiarity: 1),
      _state(userId: userId, cardKey: 'souris_fr', familiarity: 10),
      _state(userId: userId, cardKey: 'aigle_fr', familiarity: 0),
      _state(
        userId: userId,
        cardKey: 'poulet_fr',
        familiarity: 4,
        syncStatus: SyncStatus.pending,
      ),
      _state(
        userId: userId,
        cardKey: 'pain_fr',
        familiarity: 6,
        isDeletedGlobal: true,
        syncStatus: SyncStatus.pending,
      ),
      _state(userId: userId, cardKey: 'pomme_fr', familiarity: 5),
      _state(userId: userId, cardKey: 'cafe_fr', familiarity: 8),
    ];
  }

  static UserCardState _state({
    required String userId,
    required String cardKey,
    required int familiarity,
    bool isDeletedGlobal = false,
    SyncStatus syncStatus = SyncStatus.synced,
  }) {
    return UserCardState(
      userId: userId,
      cardKey: cardKey,
      familiarity: familiarity,
      isMastered: familiarity == 10,
      isDeletedGlobal: isDeletedGlobal,
      updatedAt: timestamp,
      syncStatus: syncStatus,
    );
  }
}
