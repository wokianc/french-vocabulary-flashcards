import 'package:flutter/foundation.dart';
import 'package:french_vocab_mobile/features/search/data/global_search_repository.dart';
import 'package:french_vocab_mobile/features/search/domain/global_search_models.dart';

sealed class GlobalSearchState {
  const GlobalSearchState();
}

final class GlobalSearchIdle extends GlobalSearchState {
  const GlobalSearchIdle();
}

final class GlobalSearchLoading extends GlobalSearchState {
  const GlobalSearchLoading();
}

final class GlobalSearchLoaded extends GlobalSearchState {
  const GlobalSearchLoaded(this.results);

  final List<GlobalSearchResult> results;
}

final class GlobalSearchEmpty extends GlobalSearchState {
  const GlobalSearchEmpty(this.query);

  final String query;
}

final class GlobalSearchFailure extends GlobalSearchState {
  const GlobalSearchFailure(this.message);

  final String message;
}

class GlobalSearchController extends ChangeNotifier {
  GlobalSearchController({
    required GlobalSearchRepository repository,
    required String userId,
    SearchTranslationLanguage translationLanguage =
        SearchTranslationLanguage.chinese,
  })  : _repository = repository,
        _userId = userId,
        _translationLanguage = translationLanguage;

  final GlobalSearchRepository _repository;
  final String _userId;
  final SearchTranslationLanguage _translationLanguage;

  GlobalSearchState _state = const GlobalSearchIdle();
  String _query = '';
  var _generation = 0;
  var _isDisposed = false;

  GlobalSearchState get state => _state;

  String get query => _query;

  Future<void> search(String value) async {
    _query = value;
    final trimmed = value.trim();
    final generation = ++_generation;
    if (trimmed.isEmpty) {
      _setState(const GlobalSearchIdle());
      return;
    }

    _setState(const GlobalSearchLoading());
    try {
      final results = await _repository.search(
        GlobalSearchQuery(
          userId: _userId,
          text: trimmed,
          translationLanguage: _translationLanguage,
        ),
      );
      if (_isDisposed || generation != _generation) {
        return;
      }
      _setState(
        results.isEmpty
            ? GlobalSearchEmpty(trimmed)
            : GlobalSearchLoaded(
                List<GlobalSearchResult>.unmodifiable(results),
              ),
      );
    } on Exception {
      if (_isDisposed || generation != _generation) {
        return;
      }
      _setState(const GlobalSearchFailure('Search failed locally.'));
    }
  }

  Future<void> restore(GlobalSearchResult result) async {
    if (!result.canRestore) {
      return;
    }
    try {
      await _repository.restoreCard(
        GlobalSearchRestoreRequest(userId: _userId, cardKey: result.cardKey),
      );
      if (_isDisposed) {
        return;
      }
      await search(_query);
    } on Exception {
      _setState(const GlobalSearchFailure('Restore failed locally.'));
    }
  }

  void _setState(GlobalSearchState state) {
    if (_isDisposed) {
      return;
    }
    _state = state;
    notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    _generation += 1;
    super.dispose();
  }
}
