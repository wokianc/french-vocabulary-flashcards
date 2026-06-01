import 'dart:async';

import 'package:french_vocab_mobile/data/api/mobile_contracts.dart';
import 'package:french_vocab_mobile/data/repositories/repositories.dart';

import '../data/user_state_sync_api_client.dart';

final class UserStateSyncEngine {
  const UserStateSyncEngine({
    required UserStateRepository userStateRepository,
    required SyncQueueRepository syncQueueRepository,
    required UserStateSyncApiClient apiClient,
  })  : _userStateRepository = userStateRepository,
        _syncQueueRepository = syncQueueRepository,
        _apiClient = apiClient;

  final UserStateRepository _userStateRepository;
  final SyncQueueRepository _syncQueueRepository;
  final UserStateSyncApiClient _apiClient;

  Future<SyncOutcome> sync({
    required String userId,
    required String deviceId,
    required String sessionToken,
    required Uri serverBaseUri,
    SyncTrigger trigger = SyncTrigger.manualSettings,
    int pushLimit = 100,
  }) async {
    final pending = await _syncQueueRepository.pending(
      userId: userId,
      limit: pushLimit,
    );
    SyncPushResponse? pushResponse;

    try {
      if (pending.isNotEmpty) {
        final changes = _changesFromQueue(pending);
        pushResponse = await _apiClient.push(
          serverBaseUri: serverBaseUri,
          sessionToken: sessionToken,
          request: SyncPushRequest(
            deviceId: deviceId,
            lastSyncAt:
                await _userStateRepository.lastSuccessfulSyncAt(userId: userId),
            changes: changes,
          ),
        );
        await _applyPushResult(
          userId: userId,
          pending: pending,
          response: pushResponse,
        );
      }

      final pullResponse = await _apiClient.pull(
        serverBaseUri: serverBaseUri,
        sessionToken: sessionToken,
        since: await _userStateRepository.lastSuccessfulSyncAt(userId: userId),
      );
      await _userStateRepository.applyRemoteChanges(
        userId: userId,
        changes: pullResponse.changes,
        appliedAt: pullResponse.serverTime,
      );
      await _userStateRepository.setLastSuccessfulSyncAt(
        userId: userId,
        timestamp: pullResponse.serverTime,
      );

      return SyncOutcome(
        status: SyncOutcomeStatus.success,
        trigger: trigger,
        acceptedCount: pushResponse?.acceptedCount ?? 0,
        rejectedCount: pushResponse?.rejectedCount ?? 0,
        ignoredCount: pushResponse?.ignoredCount ?? 0,
        pulledCount: _countPulled(pullResponse.changes),
        pendingCount: await _syncQueueRepository.pendingCount(userId: userId),
        serverTime: pullResponse.serverTime,
        sessionExpiresAt: pullResponse.sessionExpiresAt,
      );
    } on SyncApiException catch (error) {
      if (pending.isNotEmpty && error.kind == SyncApiFailureKind.network) {
        await _syncQueueRepository.recordAttemptFailure(
          ids: [for (final item in pending) item.id],
          error: error.message,
        );
      }
      return SyncOutcome(
        status: _statusFromApiFailure(error.kind),
        trigger: trigger,
        acceptedCount: pushResponse?.acceptedCount ?? 0,
        rejectedCount: pushResponse?.rejectedCount ?? 0,
        ignoredCount: pushResponse?.ignoredCount ?? 0,
        pulledCount: 0,
        pendingCount: await _syncQueueRepository.pendingCount(userId: userId),
        errorMessage: error.message,
      );
    }
  }

  Future<void> _applyPushResult({
    required String userId,
    required List<SyncQueueItem> pending,
    required SyncPushResponse response,
  }) async {
    final rejected = {
      for (final rejection in response.rejections)
        _rejectionKey(rejection.entityType, rejection.entityKey): rejection,
    };
    final syncedIds = <int>[];
    for (final item in pending) {
      final rejection =
          rejected[_rejectionKey(item.entityType, item.entityKey)];
      if (rejection == null) {
        syncedIds.add(item.id);
        await _userStateRepository.markEntitySynced(
          userId: userId,
          entityType: item.entityType,
          entityKey: item.entityKey,
        );
        continue;
      }

      if (rejection.reason == 'stale_update') {
        await _syncQueueRepository.markConflict(
          id: item.id,
          error: rejection.reason,
        );
        await _userStateRepository.markEntityConflict(
          userId: userId,
          entityType: item.entityType,
          entityKey: item.entityKey,
        );
      } else {
        await _syncQueueRepository.markFailed(
          id: item.id,
          error: rejection.reason,
        );
      }
    }
    await _syncQueueRepository.markSynced(syncedIds);
  }
}

final class PeriodicUserStateSyncScheduler {
  PeriodicUserStateSyncScheduler({
    required Future<SyncOutcome> Function(SyncTrigger trigger) runSync,
    required bool Function() canRun,
    Duration interval = const Duration(minutes: 5),
  })  : _runSync = runSync,
        _canRun = canRun,
        _interval = interval;

  final Future<SyncOutcome> Function(SyncTrigger trigger) _runSync;
  final bool Function() _canRun;
  final Duration _interval;

  Timer? _timer;
  bool _isRunning = false;

  void start() {
    stop();
    _timer = Timer.periodic(_interval, (_) {
      if (_isRunning || !_canRun()) {
        return;
      }
      _isRunning = true;
      unawaited(
        _runSync(SyncTrigger.periodicConnected).whenComplete(() {
          _isRunning = false;
        }),
      );
    });
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
    _isRunning = false;
  }
}

enum SyncTrigger {
  appLaunch,
  afterLogin,
  learningSessionExit,
  manualSettings,
  periodicConnected,
}

enum SyncOutcomeStatus {
  success,
  offline,
  sessionExpired,
  forbidden,
  validationError,
  serverError,
}

final class SyncOutcome {
  const SyncOutcome({
    required this.status,
    required this.trigger,
    required this.acceptedCount,
    required this.rejectedCount,
    required this.ignoredCount,
    required this.pulledCount,
    required this.pendingCount,
    this.serverTime,
    this.sessionExpiresAt,
    this.errorMessage,
  });

  final SyncOutcomeStatus status;
  final SyncTrigger trigger;
  final int acceptedCount;
  final int rejectedCount;
  final int ignoredCount;
  final int pulledCount;
  final int pendingCount;
  final DateTime? serverTime;
  final DateTime? sessionExpiresAt;
  final String? errorMessage;

  bool get isSuccess => status == SyncOutcomeStatus.success;
}

SyncChanges _changesFromQueue(List<SyncQueueItem> items) {
  final cardStates = <UserCardStateChange>[];
  final deletedCards = <UserDeletedCardChange>[];
  final visibility = <UserElementVisibilityChange>[];
  final imageStates = <UserImageStateChange>[];
  final textOverrides = <UserTextOverrideChange>[];
  final groupRemovals = <UserGroupRemovedCardChange>[];

  for (final item in items) {
    switch (item.entityType) {
      case SyncEntityTypes.userCardState:
        cardStates.add(UserCardStateChange.fromJson(item.payload));
      case SyncEntityTypes.userDeletedCard:
        deletedCards.add(UserDeletedCardChange.fromJson(item.payload));
      case SyncEntityTypes.userElementVisibility:
        visibility.add(UserElementVisibilityChange.fromJson(item.payload));
      case SyncEntityTypes.userImageState:
        imageStates.add(UserImageStateChange.fromJson(item.payload));
      case SyncEntityTypes.userTextOverride:
        textOverrides.add(UserTextOverrideChange.fromJson(item.payload));
      case SyncEntityTypes.userGroupRemoval:
        groupRemovals.add(UserGroupRemovedCardChange.fromJson(item.payload));
      default:
        throw FormatException(
            'Unsupported sync entity type ${item.entityType}.');
    }
  }

  return SyncChanges(
    userCardState: cardStates,
    userDeletedCards: deletedCards,
    userElementVisibility: visibility,
    userImageState: imageStates,
    userTextOverrides: textOverrides,
    userGroupRemovedCards: groupRemovals,
  );
}

int _countPulled(SyncChanges changes) {
  return changes.userCardState.length +
      changes.userDeletedCards.length +
      changes.userElementVisibility.length +
      changes.userImageState.length +
      changes.userTextOverrides.length +
      changes.userGroupRemovedCards.length;
}

SyncOutcomeStatus _statusFromApiFailure(SyncApiFailureKind kind) {
  return switch (kind) {
    SyncApiFailureKind.network => SyncOutcomeStatus.offline,
    SyncApiFailureKind.sessionExpired => SyncOutcomeStatus.sessionExpired,
    SyncApiFailureKind.forbidden => SyncOutcomeStatus.forbidden,
    SyncApiFailureKind.validation => SyncOutcomeStatus.validationError,
    SyncApiFailureKind.server => SyncOutcomeStatus.serverError,
  };
}

String _rejectionKey(String entityType, String entityKey) {
  return '$entityType::$entityKey';
}
