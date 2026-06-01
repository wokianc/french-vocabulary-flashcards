import 'package:french_vocab_mobile/core/design/noun_gender.dart';
import 'package:french_vocab_mobile/data/models/models.dart' as models;
import 'package:french_vocab_mobile/data/repositories/card_repository.dart';
import 'package:french_vocab_mobile/data/repositories/group_repository.dart';
import 'package:french_vocab_mobile/features/learning/domain/flashcard_content.dart';

final class GroupFlashcardContentRepository
    implements ProgressiveFlashcardContentRepository {
  const GroupFlashcardContentRepository({
    required GroupRepository groupRepository,
    required String userId,
    CardRepository? cardRepository,
  })  : _groupRepository = groupRepository,
        _userId = userId,
        _cardRepository = cardRepository;

  final GroupRepository _groupRepository;
  final String _userId;
  final CardRepository? _cardRepository;

  @override
  Future<List<FlashcardContent>> cardsForGroup({
    required String groupId,
    required String groupName,
  }) async {
    final snapshot = await _groupRepository.loadSnapshot(_userId);
    final cardsByKey = <String, models.Card>{
      for (final card in snapshot.cards) card.cardKey: card,
    };
    final statesByKey = <String, models.UserCardState>{
      for (final state in snapshot.userCardStates)
        if (state.userId == _userId) state.cardKey: state,
    };
    final removedCardKeys = <String>{
      for (final removal in snapshot.userGroupRemovals)
        if (removal.userId == _userId &&
            removal.groupId == groupId &&
            removal.isRemoved)
          removal.cardKey,
    };

    final items = <_QueueCard>[];
    final seenCardKeys = <String>{};
    for (final membership in snapshot.memberships) {
      if (membership.groupId != groupId ||
          !seenCardKeys.add(membership.cardKey)) {
        continue;
      }

      final card = cardsByKey[membership.cardKey];
      if (card == null || card.archived || !card.isSupportedWordType) {
        continue;
      }

      final state = statesByKey[card.cardKey];
      if ((state?.isDeletedGlobal ?? false) ||
          removedCardKeys.contains(card.cardKey)) {
        continue;
      }

      final familiarity = state?.familiarity ?? card.initialFamiliarity;
      if (familiarity >= 10 || (state?.isMastered ?? false)) {
        continue;
      }

      items.add(
        _QueueCard(
          card: card,
          familiarity: familiarity,
          sortOrder: membership.sortOrder,
        ),
      );
    }

    items.sort(_compareQueueCards);
    final contentByCardKey = await _loadSurfaceDetails(
      items.map((item) => item.card.cardKey),
    );

    return List<FlashcardContent>.unmodifiable(
      <FlashcardContent>[
        for (final item in items)
          _contentFor(
            item.card,
            groupId: groupId,
            groupName: groupName,
            familiarity: item.familiarity,
            details: contentByCardKey[item.card.cardKey],
          ),
      ],
    );
  }

  @override
  Future<FlashcardContent> loadFirstPageSurface({
    required FlashcardContent content,
  }) async {
    final media = await _mediaForCard(content.cardKey);
    return content.copyWith(images: _firstVisibleImage(media));
  }

  @override
  Future<FlashcardContent> loadCurrentFirstPageDeferred({
    required FlashcardContent content,
  }) async {
    final media = await _mediaForCard(content.cardKey);
    return content.copyWith(
      hasWordAudio: _hasWordAudio(media),
      images: _imageContents(media),
    );
  }

  @override
  Future<FlashcardContent> loadPageContent({
    required FlashcardContent content,
    required int pageIndex,
  }) async {
    if (pageIndex < 2) {
      return content;
    }
    final details = await _loadContentDetails(<String>[content.cardKey]);
    final cardDetails = details[content.cardKey];
    if (cardDetails == null) {
      return content;
    }
    return content.copyWith(
      examples: _exampleContents(
        cardDetails.examples,
        cardDetails.media,
      ),
    );
  }

  Future<List<models.MediaAsset>> _mediaForCard(String cardKey) async {
    final cardRepository = _cardRepository;
    if (cardRepository == null) {
      return const <models.MediaAsset>[];
    }
    return cardRepository.mediaForCard(cardKey);
  }

  Future<Map<String, _CardContentDetails>> _loadSurfaceDetails(
    Iterable<String> cardKeys,
  ) async {
    final cardRepository = _cardRepository;
    if (cardRepository == null) {
      return const <String, _CardContentDetails>{};
    }
    final keys = cardKeys.toSet();
    final cardsWithDetails = await cardRepository.cardsWithDetails(keys);

    return <String, _CardContentDetails>{
      for (final key in keys)
        key: _CardContentDetails(
          cardWithDetails: cardsWithDetails[key],
          examples: const <models.Example>[],
          media: const <models.MediaAsset>[],
        ),
    };
  }

  Future<Map<String, _CardContentDetails>> _loadContentDetails(
    Iterable<String> cardKeys,
  ) async {
    final cardRepository = _cardRepository;
    if (cardRepository == null) {
      return const <String, _CardContentDetails>{};
    }
    final keys = cardKeys.toSet();
    final cardsWithDetails = await cardRepository.cardsWithDetails(keys);
    final examplesByCardKey = await cardRepository.examplesForCards(keys);
    final mediaByCardKey = await cardRepository.mediaForCards(keys);

    return <String, _CardContentDetails>{
      for (final key in keys)
        key: _CardContentDetails(
          cardWithDetails: cardsWithDetails[key],
          examples: examplesByCardKey[key] ?? const <models.Example>[],
          media: mediaByCardKey[key] ?? const <models.MediaAsset>[],
        ),
    };
  }

  FlashcardContent _contentFor(
    models.Card card, {
    required String groupId,
    required String groupName,
    required int familiarity,
    _CardContentDetails? details,
  }) {
    final nounDetails = details?.cardWithDetails?.nounDetails;

    return FlashcardContent(
      cardKey: card.cardKey,
      groupId: groupId,
      groupName: groupName,
      frenchWord: card.frenchWord,
      gender: _nounGender(nounDetails?.gender),
      zhTranslation: card.zhTranslation,
      enTranslation: card.enTranslation,
      conceptExplanation: card.conceptExplanation,
      hasWordAudio: false,
      initialFamiliarity: familiarity,
      images: const <FlashcardImageContent>[],
      examples: const <FlashcardExampleContent>[],
    );
  }
}

final class _CardContentDetails {
  const _CardContentDetails({
    required this.cardWithDetails,
    required this.examples,
    required this.media,
  });

  final CardWithDetails? cardWithDetails;
  final List<models.Example> examples;
  final List<models.MediaAsset> media;
}

final class _QueueCard {
  const _QueueCard({
    required this.card,
    required this.familiarity,
    required this.sortOrder,
  });

  final models.Card card;
  final int familiarity;
  final int sortOrder;
}

int _compareQueueCards(_QueueCard left, _QueueCard right) {
  final familiarity = left.familiarity.compareTo(right.familiarity);
  if (familiarity != 0) {
    return familiarity;
  }
  final word = left.card.frenchWord
      .trim()
      .toLowerCase()
      .compareTo(right.card.frenchWord.trim().toLowerCase());
  if (word != 0) {
    return word;
  }
  final sourceOrder = left.sortOrder.compareTo(right.sortOrder);
  if (sourceOrder != 0) {
    return sourceOrder;
  }
  return left.card.cardKey.compareTo(right.card.cardKey);
}

NounGender _nounGender(models.Gender? gender) {
  return switch (gender) {
    models.Gender.feminine => NounGender.feminine,
    models.Gender.masculineAndFeminine => NounGender.mixed,
    models.Gender.masculine || null => NounGender.masculine,
  };
}

bool _hasWordAudio(List<models.MediaAsset> media) {
  return media.any(
    (asset) =>
        asset.type == models.MediaAssetType.wordAudio &&
        !asset.isMissing &&
        asset.localPath.trim().isNotEmpty,
  );
}

List<FlashcardImageContent> _firstVisibleImage(List<models.MediaAsset> media) {
  return _imageContents(media).take(1).toList(growable: false);
}

List<FlashcardImageContent> _imageContents(List<models.MediaAsset> media) {
  final images = media
      .where(
        (asset) =>
            asset.type == models.MediaAssetType.image &&
            !asset.isMissing &&
            asset.localPath.trim().isNotEmpty,
      )
      .toList(growable: false);
  final sorted = [...images]..sort(_compareMediaAssetOrder);
  return <FlashcardImageContent>[
    for (final asset in sorted.take(4))
      FlashcardImageContent(
        id: asset.id,
        label: 'Image ${asset.index ?? 1}',
        localPath: asset.localPath,
      ),
  ];
}

List<FlashcardExampleContent> _exampleContents(
  List<models.Example> examples,
  List<models.MediaAsset> media,
) {
  return <FlashcardExampleContent>[
    for (final example in examples)
      FlashcardExampleContent(
        index: example.exampleIndex,
        frenchText: example.fr,
        zhTranslation: example.zh,
        enTranslation: example.en,
        hasAudio: _hasExampleAudio(example, media),
      ),
  ];
}

bool _hasExampleAudio(
  models.Example example,
  List<models.MediaAsset> media,
) {
  final explicitAssetId = example.audioAssetId;
  if (explicitAssetId != null && explicitAssetId.isNotEmpty) {
    return media.any(
      (asset) =>
          asset.id == explicitAssetId &&
          !asset.isMissing &&
          asset.localPath.trim().isNotEmpty,
    );
  }
  return media.any(
    (asset) =>
        asset.type == models.MediaAssetType.exampleAudio &&
        asset.index == example.exampleIndex &&
        !asset.isMissing &&
        asset.localPath.trim().isNotEmpty,
  );
}

int _compareMediaAssetOrder(
  models.MediaAsset left,
  models.MediaAsset right,
) {
  final byIndex = (left.index ?? 999).compareTo(right.index ?? 999);
  if (byIndex != 0) {
    return byIndex;
  }
  return left.id.compareTo(right.id);
}
