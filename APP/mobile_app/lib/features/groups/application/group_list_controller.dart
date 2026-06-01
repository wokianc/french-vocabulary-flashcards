import 'package:flutter/foundation.dart';
import 'package:french_vocab_mobile/data/repositories/group_repository.dart';
import 'package:french_vocab_mobile/features/groups/application/group_progress_calculator.dart';
import 'package:french_vocab_mobile/features/groups/domain/group_dashboard_item.dart';

sealed class GroupListState {
  const GroupListState();
}

final class GroupListLoading extends GroupListState {
  const GroupListLoading();
}

final class GroupListEmpty extends GroupListState {
  const GroupListEmpty({
    required this.syncStatusText,
  });

  final String syncStatusText;
}

final class GroupListLoaded extends GroupListState {
  const GroupListLoaded(this.data);

  final HomeDashboardData data;
}

final class GroupListFailure extends GroupListState {
  const GroupListFailure(this.message);

  final String message;
}

class GroupListController extends ChangeNotifier {
  GroupListController({
    required GroupRepository groupRepository,
    required String userId,
    GroupProgressCalculator progressCalculator =
        const GroupProgressCalculator(),
  })  : _groupRepository = groupRepository,
        _userId = userId,
        _progressCalculator = progressCalculator;

  final GroupRepository _groupRepository;
  final String _userId;
  final GroupProgressCalculator _progressCalculator;

  GroupListState _state = const GroupListLoading();
  var _loadGeneration = 0;
  var _isDisposed = false;

  GroupListState get state => _state;

  Future<void> load() async {
    if (_isDisposed) {
      return;
    }

    final generation = ++_loadGeneration;
    _setState(const GroupListLoading());

    try {
      final snapshot = await _groupRepository.loadSnapshot(_userId);
      if (_isDisposed || generation != _loadGeneration) {
        return;
      }
      final data = _progressCalculator.calculate(
        snapshot: snapshot,
        userId: _userId,
      );
      _setState(
        data.hasLibrary
            ? GroupListLoaded(data)
            : GroupListEmpty(syncStatusText: data.syncStatusText),
      );
    } on Exception {
      if (_isDisposed || generation != _loadGeneration) {
        return;
      }
      _setState(const GroupListFailure('Unable to load vocabulary groups.'));
    }
  }

  void _setState(GroupListState state) {
    if (_isDisposed) {
      return;
    }
    _state = state;
    notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    _loadGeneration += 1;
    super.dispose();
  }
}
