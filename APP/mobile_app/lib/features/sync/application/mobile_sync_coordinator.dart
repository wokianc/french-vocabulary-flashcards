import 'dart:async';

import 'package:french_vocab_mobile/app/app_state.dart';
import 'package:french_vocab_mobile/data/repositories/sync_queue_repository.dart';
import 'package:french_vocab_mobile/src/app/session_app_controller.dart';

import 'user_state_sync_engine.dart';

abstract interface class MobileSyncCoordinator
    implements PendingSyncCountReader {
  Future<SyncOutcome?> sync(SyncTrigger trigger);

  Future<int> refreshPendingCount({String? userId});

  void start();

  void stop();

  void dispose();
}

final class UserStateSyncCoordinator implements MobileSyncCoordinator {
  UserStateSyncCoordinator({
    required SessionAppController sessionController,
    required UserStateSyncEngine syncEngine,
    required SyncQueueRepository syncQueueRepository,
    Duration periodicInterval = const Duration(minutes: 5),
  })  : _sessionController = sessionController,
        _syncEngine = syncEngine,
        _syncQueueRepository = syncQueueRepository {
    _scheduler = PeriodicUserStateSyncScheduler(
      runSync: (trigger) async =>
          await sync(trigger) ?? _skippedOutcome(trigger),
      canRun: () => _canRunSync(sessionController),
      interval: periodicInterval,
    );
  }

  final SessionAppController _sessionController;
  final UserStateSyncEngine _syncEngine;
  final SyncQueueRepository _syncQueueRepository;
  late final PeriodicUserStateSyncScheduler _scheduler;
  bool _started = false;
  bool _disposed = false;
  bool _isRunning = false;
  bool _handledInitialSessionState = false;
  String? _lastSessionToken;

  @override
  Future<int> pendingCount({required String userId}) {
    return _syncQueueRepository.pendingCount(userId: userId);
  }

  @override
  Future<int> refreshPendingCount({String? userId}) async {
    final effectiveUserId = userId ?? _sessionController.userId;
    if (effectiveUserId == null) {
      if (_sessionController.pendingChangesCount != 0) {
        _sessionController.setPendingChangesCount(0);
      }
      return 0;
    }
    final count = await pendingCount(userId: effectiveUserId);
    if (!_disposed && _sessionController.pendingChangesCount != count) {
      _sessionController.setPendingChangesCount(count);
    }
    return count;
  }

  @override
  Future<SyncOutcome?> sync(SyncTrigger trigger) async {
    if (_disposed || _isRunning || !_canRunSync(_sessionController)) {
      return null;
    }
    _isRunning = true;
    try {
      final session = _sessionController.session!;
      final device = _sessionController.deviceIdentity!;
      final connection = _sessionController.connection!;
      final outcome = await _syncEngine.sync(
        userId: session.userId,
        deviceId: device.deviceId,
        sessionToken: session.sessionToken,
        serverBaseUri: connection.uri,
        trigger: trigger,
      );
      if (_disposed) {
        return outcome;
      }
      if (_sessionController.pendingChangesCount != outcome.pendingCount) {
        _sessionController.setPendingChangesCount(outcome.pendingCount);
      }
      if (outcome.status == SyncOutcomeStatus.sessionExpired) {
        await _sessionController.lockExpiredSession(
          message: outcome.errorMessage,
        );
      }
      return outcome;
    } finally {
      _isRunning = false;
    }
  }

  @override
  void start() {
    if (_started || _disposed) {
      return;
    }
    _started = true;
    _sessionController.addListener(_handleSessionChanged);
    _scheduler.start();
    _handleSessionChanged();
  }

  @override
  void stop() {
    if (!_started) {
      return;
    }
    _started = false;
    _sessionController.removeListener(_handleSessionChanged);
    _scheduler.stop();
  }

  @override
  void dispose() {
    _disposed = true;
    stop();
  }

  void _handleSessionChanged() {
    if (_disposed || !_sessionController.initialized) {
      return;
    }
    final sessionToken = _sessionController.session?.sessionToken;
    if (!_handledInitialSessionState) {
      _handledInitialSessionState = true;
      _lastSessionToken = sessionToken;
      if (_canRunSync(_sessionController)) {
        unawaited(sync(SyncTrigger.appLaunch));
      } else {
        unawaited(refreshPendingCount());
      }
      return;
    }

    final tokenChanged =
        sessionToken != null && sessionToken != _lastSessionToken;
    _lastSessionToken = sessionToken;
    if (tokenChanged) {
      unawaited(sync(SyncTrigger.afterLogin));
      return;
    }
    if (sessionToken == null) {
      unawaited(refreshPendingCount());
    }
  }
}

bool _canRunSync(SessionAppController controller) {
  return controller.isAuthenticated &&
      !controller.localContentLocked &&
      controller.connection != null &&
      controller.session != null &&
      controller.deviceIdentity != null;
}

SyncOutcome _skippedOutcome(SyncTrigger trigger) {
  return SyncOutcome(
    status: SyncOutcomeStatus.offline,
    trigger: trigger,
    acceptedCount: 0,
    rejectedCount: 0,
    ignoredCount: 0,
    pulledCount: 0,
    pendingCount: 0,
  );
}
