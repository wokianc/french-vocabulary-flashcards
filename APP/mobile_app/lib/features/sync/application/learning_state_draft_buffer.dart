import 'package:french_vocab_mobile/data/models/models.dart';
import 'package:french_vocab_mobile/data/repositories/repositories.dart';

final class LearningCardStateDraft {
  LearningCardStateDraft({
    required UserStateRepository userStateRepository,
  }) : _userStateRepository = userStateRepository;

  final UserStateRepository _userStateRepository;
  final Map<String, bool> _visibilityStates = <String, bool>{};
  int? _currentImageIndex;

  Map<String, bool> get visibilityStates =>
      Map<String, bool>.unmodifiable(_visibilityStates);

  int? get currentImageIndex => _currentImageIndex;

  void setVisibility(String elementKey, bool isVisible) {
    _visibilityStates[ElementKeys.requireAccepted(elementKey)] = isVisible;
  }

  void setCurrentImageIndex(int currentImageIndex) {
    if (currentImageIndex < 1 || currentImageIndex > 4) {
      throw RangeError.range(currentImageIndex, 1, 4, 'currentImageIndex');
    }
    _currentImageIndex = currentImageIndex;
  }

  Future<void> commitWithFamiliarity({
    required String userId,
    required String cardKey,
    required int familiarity,
    DateTime? lastStudiedAt,
    DateTime? updatedAt,
  }) async {
    await _userStateRepository.saveFamiliarityRating(
      userId: userId,
      cardKey: cardKey,
      familiarity: familiarity,
      visibilityStates: _visibilityStates,
      currentImageIndex: _currentImageIndex,
      lastStudiedAt: lastStudiedAt,
      updatedAt: updatedAt,
    );
    discard();
  }

  void discard() {
    _visibilityStates.clear();
    _currentImageIndex = null;
  }
}
