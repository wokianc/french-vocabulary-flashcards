import 'package:flutter/foundation.dart';
import 'package:french_vocab_mobile/data/models/models.dart';

enum FlashcardPage { first, second }

enum FlashcardAudioTarget { word, example1, example2 }

@immutable
final class FlashcardImageContent {
  const FlashcardImageContent({required this.index, required this.label})
      : assert(index >= 1 && index <= 4);

  final int index;
  final String label;
}

@immutable
final class FlashcardExampleContent {
  const FlashcardExampleContent({
    required this.index,
    required this.fr,
    this.zh,
    this.en,
    this.audioAvailable = false,
  }) : assert(index == 1 || index == 2);

  final int index;
  final String fr;
  final String? zh;
  final String? en;
  final bool audioAvailable;
}

@immutable
final class FlashcardNounForms {
  const FlashcardNounForms({
    required this.gender,
    required this.masculineSingular,
    required this.masculinePlural,
    required this.feminineSingular,
    required this.femininePlural,
  });

  final Gender gender;
  final String masculineSingular;
  final String masculinePlural;
  final String feminineSingular;
  final String femininePlural;

  String displayValue(String value) {
    final trimmed = value.trim();
    return trimmed.isEmpty || trimmed == '0' ? 'Not available' : trimmed;
  }
}

@immutable
final class FlashcardContent {
  const FlashcardContent({
    required this.card,
    required this.nounForms,
    required this.images,
    required this.examples,
    this.wordAudioAvailable = false,
  })  : assert(images.length <= 4),
        assert(examples.length <= 2);

  final Card card;
  final FlashcardNounForms nounForms;
  final List<FlashcardImageContent> images;
  final List<FlashcardExampleContent> examples;
  final bool wordAudioAvailable;

  FlashcardExampleContent? exampleByIndex(int index) {
    for (final example in examples) {
      if (example.index == index) {
        return example;
      }
    }
    return null;
  }
}

@immutable
final class FlashcardFamiliarityCommit {
  const FlashcardFamiliarityCommit({
    required this.cardKey,
    required this.familiarity,
    required this.visibilityStates,
    required this.currentImageIndex,
  });

  final String cardKey;
  final int familiarity;
  final Map<String, bool> visibilityStates;
  final int? currentImageIndex;
}

final class FlashcardInteractionController extends ChangeNotifier {
  FlashcardInteractionController({
    required List<FlashcardContent> cards,
    this.onFamiliaritySubmitted,
    this.onAudioRequested,
  })  : assert(cards.isNotEmpty),
        _cards = List<FlashcardContent>.unmodifiable(cards);

  static const double horizontalSwipeThreshold = 56;
  static const double imageVerticalSwipeThreshold = 32;
  static const double previousCardDragThreshold = 52;

  final List<FlashcardContent> _cards;
  final ValueChanged<FlashcardFamiliarityCommit>? onFamiliaritySubmitted;
  final ValueChanged<FlashcardAudioTarget>? onAudioRequested;

  final Map<String, Map<String, bool>> _visibilityByCard =
      <String, Map<String, bool>>{};
  final Map<String, int> _imageIndexByCard = <String, int>{};
  final Map<String, int> _selectedFamiliarityByCard = <String, int>{};
  final List<FlashcardFamiliarityCommit> _commits =
      <FlashcardFamiliarityCommit>[];

  int _cardIndex = 0;
  FlashcardPage _page = FlashcardPage.first;
  bool _nounBubbleVisible = false;
  FlashcardAudioTarget? _lastAudioTarget;

  List<FlashcardContent> get cards => _cards;

  FlashcardContent get currentCard => _cards[_cardIndex];

  int get cardIndex => _cardIndex;

  int get totalCards => _cards.length;

  FlashcardPage get page => _page;

  bool get nounBubbleVisible => _nounBubbleVisible;

  int? get selectedFamiliarity =>
      _selectedFamiliarityByCard[currentCard.card.cardKey];

  int get currentImageIndex => _imageIndexByCard[currentCard.card.cardKey] ?? 0;

  FlashcardAudioTarget? get lastAudioTarget => _lastAudioTarget;

  List<FlashcardFamiliarityCommit> get commits =>
      List<FlashcardFamiliarityCommit>.unmodifiable(_commits);

  bool isVisible(String elementKey) {
    ElementKeys.requireAccepted(elementKey);
    return _visibilityByCard[currentCard.card.cardKey]?[elementKey] ?? true;
  }

  void toggleVisibility(String elementKey) {
    ElementKeys.requireAccepted(elementKey);
    final cardKey = currentCard.card.cardKey;
    final states = _visibilityByCard.putIfAbsent(
      cardKey,
      () => <String, bool>{},
    );
    states[elementKey] = !(states[elementKey] ?? true);
    notifyListeners();
  }

  void openNounBubble() {
    if (_nounBubbleVisible) {
      return;
    }
    _nounBubbleVisible = true;
    notifyListeners();
  }

  void closeNounBubble() {
    if (!_nounBubbleVisible) {
      return;
    }
    _nounBubbleVisible = false;
    notifyListeners();
  }

  void requestAudio(FlashcardAudioTarget target) {
    if (!_audioAvailable(target)) {
      return;
    }
    _lastAudioTarget = target;
    onAudioRequested?.call(target);
    notifyListeners();
  }

  void handleHorizontalSwipe(double horizontalDelta) {
    if (horizontalDelta.abs() < horizontalSwipeThreshold) {
      return;
    }
    final nextPage =
        horizontalDelta < 0 ? FlashcardPage.second : FlashcardPage.first;
    if (_page == nextPage) {
      return;
    }
    _page = nextPage;
    closeNounBubble();
    notifyListeners();
  }

  void handleImageVerticalSwipe(double verticalDelta) {
    if (verticalDelta.abs() < imageVerticalSwipeThreshold) {
      return;
    }
    final images = currentCard.images;
    if (images.length < 2) {
      return;
    }

    final current = currentImageIndex;
    var next = verticalDelta < 0 ? current + 1 : current - 1;
    if (next < 0) {
      next = 0;
    }
    if (next >= images.length) {
      next = images.length - 1;
    }
    if (next == current) {
      return;
    }

    _imageIndexByCard[currentCard.card.cardKey] = next;
    notifyListeners();
  }

  void recoverPreviousCardFromGesture({
    required double verticalDelta,
    bool fromImageArea = false,
  }) {
    if (fromImageArea || verticalDelta < previousCardDragThreshold) {
      return;
    }
    if (_cardIndex == 0) {
      return;
    }
    _cardIndex -= 1;
    _page = FlashcardPage.first;
    _nounBubbleVisible = false;
    notifyListeners();
  }

  void submitFamiliarity(int familiarity) {
    if (familiarity < 1 || familiarity > 10) {
      throw RangeError.range(familiarity, 1, 10, 'familiarity');
    }

    final cardKey = currentCard.card.cardKey;
    _selectedFamiliarityByCard[cardKey] = familiarity;
    final imageIndex = _imageIndexByCard[cardKey];
    final commit = FlashcardFamiliarityCommit(
      cardKey: cardKey,
      familiarity: familiarity,
      visibilityStates: Map<String, bool>.unmodifiable(
        _visibilityByCard[cardKey] ?? const <String, bool>{},
      ),
      currentImageIndex: imageIndex == null ? null : imageIndex + 1,
    );
    _commits.add(commit);
    onFamiliaritySubmitted?.call(commit);

    if (_cardIndex < _cards.length - 1) {
      _cardIndex += 1;
    }
    _page = FlashcardPage.first;
    _nounBubbleVisible = false;
    notifyListeners();
  }

  bool _audioAvailable(FlashcardAudioTarget target) {
    return switch (target) {
      FlashcardAudioTarget.word => currentCard.wordAudioAvailable,
      FlashcardAudioTarget.example1 =>
        currentCard.exampleByIndex(1)?.audioAvailable ?? false,
      FlashcardAudioTarget.example2 =>
        currentCard.exampleByIndex(2)?.audioAvailable ?? false,
    };
  }
}
