import 'package:french_vocab_mobile/data/repositories/user_state_repository.dart';

abstract interface class CardRecoveryActions {
  Future<void> saveGlobalDeletion({
    required String userId,
    required String cardKey,
    required bool isDeletedGlobal,
    DateTime? updatedAt,
  });

  Future<void> saveGroupRemoval({
    required String userId,
    required String groupId,
    required String cardKey,
    required bool isRemoved,
    DateTime? updatedAt,
  });
}

final class UserStateCardRecoveryActions implements CardRecoveryActions {
  const UserStateCardRecoveryActions({
    required UserStateRepository userStateRepository,
  }) : _userStateRepository = userStateRepository;

  final UserStateRepository _userStateRepository;

  @override
  Future<void> saveGlobalDeletion({
    required String userId,
    required String cardKey,
    required bool isDeletedGlobal,
    DateTime? updatedAt,
  }) {
    return _userStateRepository.saveGlobalDeletion(
      userId: userId,
      cardKey: cardKey,
      isDeletedGlobal: isDeletedGlobal,
      updatedAt: updatedAt,
    );
  }

  @override
  Future<void> saveGroupRemoval({
    required String userId,
    required String groupId,
    required String cardKey,
    required bool isRemoved,
    DateTime? updatedAt,
  }) {
    return _userStateRepository.saveGroupRemoval(
      userId: userId,
      groupId: groupId,
      cardKey: cardKey,
      isRemoved: isRemoved,
      updatedAt: updatedAt,
    );
  }
}

final class NoopCardRecoveryActions implements CardRecoveryActions {
  const NoopCardRecoveryActions();

  @override
  Future<void> saveGlobalDeletion({
    required String userId,
    required String cardKey,
    required bool isDeletedGlobal,
    DateTime? updatedAt,
  }) async {}

  @override
  Future<void> saveGroupRemoval({
    required String userId,
    required String groupId,
    required String cardKey,
    required bool isRemoved,
    DateTime? updatedAt,
  }) async {}
}
