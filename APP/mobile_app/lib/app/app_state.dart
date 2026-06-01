import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:french_vocab_mobile/data/repositories/in_memory_group_repository.dart';
import 'package:french_vocab_mobile/src/app/session_app_controller.dart'
    as session;

enum AppFlowStage { startup, loginRequired, ready, locked }

enum AppStatusLevel { neutral, success, warning, danger }

abstract interface class PendingSyncCountReader {
  Future<int> pendingCount({required String userId});
}

@immutable
class AppState {
  const AppState({
    required this.stage,
    required this.statusText,
    required this.statusLevel,
    required this.userId,
    required this.serverDiscoveryStarted,
    required this.pendingSyncCount,
    required this.syncAttemptCount,
    this.lastSyncAttemptGroupId,
  });

  final AppFlowStage stage;
  final String statusText;
  final AppStatusLevel statusLevel;
  final String userId;
  final bool serverDiscoveryStarted;
  final int pendingSyncCount;
  final int syncAttemptCount;
  final String? lastSyncAttemptGroupId;

  factory AppState.startup() {
    return const AppState(
      stage: AppFlowStage.startup,
      statusText: 'Starting local library',
      statusLevel: AppStatusLevel.neutral,
      userId: InMemoryGroupRepository.defaultUserId,
      serverDiscoveryStarted: false,
      pendingSyncCount: 0,
      syncAttemptCount: 0,
    );
  }

  factory AppState.ready({
    String userId = InMemoryGroupRepository.defaultUserId,
    String statusText = 'Server offline · Local mode',
    AppStatusLevel statusLevel = AppStatusLevel.warning,
    bool serverDiscoveryStarted = true,
    int pendingSyncCount = 0,
    int syncAttemptCount = 0,
    String? lastSyncAttemptGroupId,
  }) {
    return AppState(
      stage: AppFlowStage.ready,
      statusText: statusText,
      statusLevel: statusLevel,
      userId: userId,
      serverDiscoveryStarted: serverDiscoveryStarted,
      pendingSyncCount: pendingSyncCount,
      syncAttemptCount: syncAttemptCount,
      lastSyncAttemptGroupId: lastSyncAttemptGroupId,
    );
  }

  factory AppState.loginRequired({
    String statusText = 'Login required',
    bool serverDiscoveryStarted = true,
  }) {
    return AppState(
      stage: AppFlowStage.loginRequired,
      statusText: statusText,
      statusLevel: AppStatusLevel.neutral,
      userId: InMemoryGroupRepository.defaultUserId,
      serverDiscoveryStarted: serverDiscoveryStarted,
      pendingSyncCount: 0,
      syncAttemptCount: 0,
    );
  }

  factory AppState.locked({
    String userId = InMemoryGroupRepository.defaultUserId,
    String statusText = 'Session expired · Login required',
    AppStatusLevel statusLevel = AppStatusLevel.danger,
    int pendingSyncCount = 0,
    bool serverDiscoveryStarted = true,
  }) {
    return AppState(
      stage: AppFlowStage.locked,
      statusText: statusText,
      statusLevel: statusLevel,
      userId: userId,
      serverDiscoveryStarted: serverDiscoveryStarted,
      pendingSyncCount: pendingSyncCount,
      syncAttemptCount: 0,
    );
  }

  bool get isStarting => stage == AppFlowStage.startup;

  bool get needsLogin => stage == AppFlowStage.loginRequired;

  bool get isLocked => stage == AppFlowStage.locked;

  bool get canEnterLearning => stage == AppFlowStage.ready;

  AppState copyWith({
    AppFlowStage? stage,
    String? statusText,
    AppStatusLevel? statusLevel,
    String? userId,
    bool? serverDiscoveryStarted,
    int? pendingSyncCount,
    int? syncAttemptCount,
    String? lastSyncAttemptGroupId,
  }) {
    return AppState(
      stage: stage ?? this.stage,
      statusText: statusText ?? this.statusText,
      statusLevel: statusLevel ?? this.statusLevel,
      userId: userId ?? this.userId,
      serverDiscoveryStarted:
          serverDiscoveryStarted ?? this.serverDiscoveryStarted,
      pendingSyncCount: pendingSyncCount ?? this.pendingSyncCount,
      syncAttemptCount: syncAttemptCount ?? this.syncAttemptCount,
      lastSyncAttemptGroupId:
          lastSyncAttemptGroupId ?? this.lastSyncAttemptGroupId,
    );
  }
}

class AppStateController extends ChangeNotifier {
  AppStateController({
    session.SessionAppController? sessionController,
    PendingSyncCountReader? pendingSyncCountReader,
    AppState? initialState,
  })  : _sessionController = sessionController,
        _pendingSyncCountReader = pendingSyncCountReader,
        _state = initialState ??
            (sessionController == null
                ? AppState.ready()
                : AppState.startup()) {
    _sessionController?.addListener(_syncFromSessionController);
  }

  factory AppStateController.readyForTesting() {
    return AppStateController(initialState: AppState.ready());
  }

  factory AppStateController.loginRequiredForTesting() {
    return AppStateController(initialState: AppState.loginRequired());
  }

  factory AppStateController.lockedForTesting() {
    return AppStateController(initialState: AppState.locked());
  }

  final session.SessionAppController? _sessionController;
  final PendingSyncCountReader? _pendingSyncCountReader;
  AppState _state;
  bool _initialized = false;
  bool _disposed = false;

  AppState get state => _state;
  session.SessionAppController? get sessionController => _sessionController;

  Future<void> initialize() async {
    if (_initialized) {
      return;
    }
    _initialized = true;

    final controller = _sessionController;
    if (controller == null) {
      _setState(AppState.ready());
      await refreshPendingSyncCount();
      return;
    }

    unawaited(controller.initialize());
    _syncFromSessionController();
  }

  void completeStartupForLocalMode() {
    _setState(AppState.ready());
  }

  void requireLogin() {
    _setState(AppState.loginRequired());
  }

  void lockSession() {
    _setState(AppState.locked());
  }

  Future<void> logout() async {
    final controller = _sessionController;
    if (controller != null) {
      await controller.logout();
      _syncFromSessionController();
      return;
    }
    requireLogin();
  }

  void attemptSyncOnLearningExit(String groupId) {
    final nextAttempt = _state.syncAttemptCount + 1;
    if (_pendingSyncCountReader == null) {
      _setSyntheticPendingAttempt(
        attemptCount: nextAttempt,
        lastSyncAttemptGroupId: groupId,
      );
      return;
    }
    _setState(
      _state.copyWith(
        syncAttemptCount: nextAttempt,
        lastSyncAttemptGroupId: groupId,
      ),
    );
    unawaited(refreshPendingSyncCount());
  }

  void attemptManualSyncFromSettings() {
    final nextAttempt = _state.syncAttemptCount + 1;
    if (_pendingSyncCountReader == null) {
      _setSyntheticPendingAttempt(
        attemptCount: nextAttempt,
        lastSyncAttemptGroupId: 'settings-manual-sync',
      );
      return;
    }
    _setState(
      _state.copyWith(
        syncAttemptCount: nextAttempt,
        lastSyncAttemptGroupId: 'settings-manual-sync',
      ),
    );
    unawaited(refreshPendingSyncCount());
  }

  Future<void> refreshPendingSyncCount({String? userId}) async {
    final reader = _pendingSyncCountReader;
    if (reader == null) {
      return;
    }
    final effectiveUserId = userId ?? _state.userId;
    final count = await reader.pendingCount(userId: effectiveUserId);
    if (_disposed) {
      return;
    }
    final controller = _sessionController;
    if (controller != null && controller.pendingChangesCount != count) {
      controller.setPendingChangesCount(count);
      return;
    }
    _setState(
      _state.copyWith(
        pendingSyncCount: count,
        statusText: _statusTextWithPending(
          currentStatusText: _state.statusText,
          pendingSyncCount: count,
        ),
        statusLevel: count > 0 ? AppStatusLevel.warning : _state.statusLevel,
      ),
    );
  }

  void _syncFromSessionController() {
    final controller = _sessionController;
    if (controller == null) {
      return;
    }

    if (!controller.initialized) {
      _setState(AppState.startup());
      return;
    }

    if (controller.localContentLocked) {
      _setState(
        AppState.locked(
          statusText: controller.statusText,
          statusLevel: _statusLevelFor(controller.statusSeverity),
          userId: controller.userId ?? _state.userId,
          pendingSyncCount: controller.pendingChangesCount,
        ),
      );
      return;
    }

    if (!controller.isAuthenticated) {
      _setState(AppState.loginRequired(statusText: controller.statusText));
      return;
    }

    _setState(
      AppState.ready(
        userId: controller.session?.userId ?? _state.userId,
        statusText: controller.statusText,
        statusLevel: _statusLevelFor(controller.statusSeverity),
        pendingSyncCount: controller.pendingChangesCount,
        syncAttemptCount: _state.syncAttemptCount,
        lastSyncAttemptGroupId: _state.lastSyncAttemptGroupId,
      ),
    );
  }

  void _setState(AppState state) {
    if (_disposed) {
      return;
    }
    _state = state;
    notifyListeners();
  }

  void _setSyntheticPendingAttempt({
    required int attemptCount,
    required String lastSyncAttemptGroupId,
  }) {
    _setState(
      _state.copyWith(
        pendingSyncCount: attemptCount,
        syncAttemptCount: attemptCount,
        lastSyncAttemptGroupId: lastSyncAttemptGroupId,
        statusText: '$attemptCount changes waiting to sync',
        statusLevel: AppStatusLevel.warning,
      ),
    );
  }

  @override
  void dispose() {
    _disposed = true;
    _sessionController?.removeListener(_syncFromSessionController);
    super.dispose();
  }
}

AppStatusLevel _statusLevelFor(session.AppStatusSeverity severity) {
  return switch (severity) {
    session.AppStatusSeverity.neutral => AppStatusLevel.neutral,
    session.AppStatusSeverity.success => AppStatusLevel.success,
    session.AppStatusSeverity.warning => AppStatusLevel.warning,
    session.AppStatusSeverity.danger => AppStatusLevel.danger,
  };
}

String _statusTextWithPending({
  required String currentStatusText,
  required int pendingSyncCount,
}) {
  if (pendingSyncCount > 0) {
    return '$pendingSyncCount changes waiting to sync';
  }
  if (currentStatusText.contains('changes waiting to sync')) {
    return 'Server offline 路 Local mode';
  }
  return currentStatusText;
}
