import 'dart:async';

import 'package:flutter/foundation.dart';

import '../auth/auth_api_client.dart';
import '../auth/auth_models.dart';
import '../auth/session_store.dart';
import '../discovery/server_discovery.dart';
import '../discovery/server_models.dart';

typedef NowProvider = DateTime Function();

enum ServerReachability { unknown, discovering, connected, offline }

enum SessionLockReason { none, expired, loggedOut }

class SessionAppController extends ChangeNotifier {
  SessionAppController({
    required AuthApiClient authApiClient,
    required ServerDiscoveryService discoveryService,
    required DeviceIdentityStore deviceIdentityStore,
    required SessionStore sessionStore,
    required ServerSettingsStore settingsStore,
    NowProvider? now,
    bool autoDiscoverOnInitialize = true,
  })  : _authApiClient = authApiClient,
        _discoveryService = discoveryService,
        _deviceIdentityStore = deviceIdentityStore,
        _sessionStore = sessionStore,
        _settingsStore = settingsStore,
        _now = now ?? (() => DateTime.now().toUtc()),
        _autoDiscoverOnInitialize = autoDiscoverOnInitialize;

  final AuthApiClient _authApiClient;
  final ServerDiscoveryService _discoveryService;
  final DeviceIdentityStore _deviceIdentityStore;
  final SessionStore _sessionStore;
  final ServerSettingsStore _settingsStore;
  final NowProvider _now;
  final bool _autoDiscoverOnInitialize;

  bool _initialized = false;
  bool _busy = false;
  SessionLockReason _lockReason = SessionLockReason.none;
  int _pendingChangesCount = 0;
  ServerReachability _reachability = ServerReachability.unknown;
  ServerConnection? _connection;
  StoredSession? _session;
  DeviceIdentity? _deviceIdentity;
  Uri? _lastServerUri;
  String? _lockedUserId;
  String? _message;

  bool get initialized => _initialized;
  bool get busy => _busy;
  bool get sessionExpired => _lockReason == SessionLockReason.expired;
  bool get localContentLocked => _lockReason != SessionLockReason.none;
  SessionLockReason get lockReason => _lockReason;
  int get pendingChangesCount => _pendingChangesCount;
  ServerReachability get reachability => _reachability;
  ServerConnection? get connection => _connection;
  StoredSession? get session => _session;
  DeviceIdentity? get deviceIdentity => _deviceIdentity;
  Uri? get lastServerUri => _connection?.uri ?? _lastServerUri;
  String? get userId => _session?.userId ?? _lockedUserId;
  String? get message => _message;

  bool get isAuthenticated =>
      _session != null && _lockReason == SessionLockReason.none;

  bool get canUseLocalContent => isAuthenticated;

  bool get canRegisterOnCurrentServer {
    return _connection?.info.mobileRegistrationAllowed ?? false;
  }

  String get statusText {
    if (sessionExpired) {
      return 'Session expired · Login required';
    }
    if (_lockReason == SessionLockReason.loggedOut) {
      return 'Login required';
    }
    if (_pendingChangesCount > 0) {
      return '$_pendingChangesCount changes waiting to sync';
    }
    if (_reachability == ServerReachability.connected) {
      return 'Connected · Synced';
    }
    if (_reachability == ServerReachability.offline && _session != null) {
      return 'Server offline · Local mode';
    }
    if (_reachability == ServerReachability.discovering) {
      return 'Searching local server';
    }
    return 'Login required';
  }

  AppStatusSeverity get statusSeverity {
    if (sessionExpired) {
      return AppStatusSeverity.danger;
    }
    if (_lockReason == SessionLockReason.loggedOut) {
      return AppStatusSeverity.neutral;
    }
    if (_pendingChangesCount > 0 ||
        _reachability == ServerReachability.offline) {
      return AppStatusSeverity.warning;
    }
    if (_reachability == ServerReachability.connected) {
      return AppStatusSeverity.success;
    }
    return AppStatusSeverity.neutral;
  }

  Future<void> initialize() async {
    if (_initialized) {
      return;
    }
    _busy = true;
    notifyListeners();

    _deviceIdentity = await _deviceIdentityStore.readOrCreate();
    _lastServerUri = await _settingsStore.readLastServerUri();
    final storedSession = await _sessionStore.readSession();
    if (storedSession != null && storedSession.isExpired(_now())) {
      _session = storedSession;
      await _lockExpiredSession();
    } else {
      _session = storedSession;
      _lockReason = SessionLockReason.none;
    }
    _initialized = true;
    _busy = false;
    notifyListeners();

    if (_autoDiscoverOnInitialize) {
      unawaited(discoverServer());
    }
  }

  Future<void> discoverServer() async {
    _reachability = ServerReachability.discovering;
    _message = null;
    notifyListeners();

    final connection = await _discoveryService.discover();
    if (connection == null) {
      _reachability = ServerReachability.offline;
      notifyListeners();
      return;
    }

    _connection = connection;
    _lastServerUri = connection.uri;
    _reachability = ServerReachability.connected;
    notifyListeners();
    await _refreshSessionIfPossible();
  }

  Future<void> connectManual(String input) async {
    await _runBusy(() async {
      final uri = normalizeServerUri(input);
      final info = await _authApiClient.fetchServerInfo(uri);
      _connection = ServerConnection(
        uri: uri,
        source: ServerCandidateSource.manual,
        info: info,
      );
      _lastServerUri = uri;
      _reachability = ServerReachability.connected;
      await _settingsStore.saveLastServerUri(uri);
      await _refreshSessionIfPossible();
    });
  }

  Future<void> login({
    required String username,
    required String password,
  }) async {
    await _runBusy(() async {
      final connection = _requireConnection();
      final identity = await _requireDeviceIdentity();
      final response = await _authApiClient.login(
        serverBaseUri: connection.uri,
        username: username,
        password: password,
        deviceId: identity.deviceId,
        deviceName: identity.deviceName,
        platform: identity.platform,
      );
      await _saveTokenResponse(response, identity, connection.uri);
      _lockReason = SessionLockReason.none;
      _message = null;
    });
  }

  Future<void> register({
    required String username,
    required String displayName,
    required String password,
  }) async {
    await _runBusy(() async {
      if (!canRegisterOnCurrentServer) {
        throw const AuthFailure(
          AuthFailureKind.registrationDisabled,
          'Mobile registration is disabled on this server.',
        );
      }
      final connection = _requireConnection();
      final identity = await _requireDeviceIdentity();
      final response = await _authApiClient.register(
        serverBaseUri: connection.uri,
        username: username,
        displayName: displayName,
        password: password,
        deviceId: identity.deviceId,
        deviceName: identity.deviceName,
        platform: identity.platform,
      );
      await _saveTokenResponse(response, identity, connection.uri);
      _lockReason = SessionLockReason.none;
      _message = null;
    });
  }

  Future<void> logout() async {
    await _runBusy(() async {
      final currentSession = _session;
      final connection = _connection;
      if (currentSession != null && connection != null) {
        try {
          await _authApiClient.logout(
            serverBaseUri: connection.uri,
            sessionToken: currentSession.sessionToken,
          );
        } on AuthFailure {
          // Local logout must still remove the stored bearer token.
        }
      }
      await _sessionStore.clearSession();
      _lockedUserId = currentSession?.userId;
      _session = null;
      _lockReason = SessionLockReason.loggedOut;
      _message = null;
    });
  }

  Future<void> lockExpiredSession({String? message}) async {
    await _lockExpiredSession(message: message);
    notifyListeners();
  }

  void setPendingChangesCount(int value) {
    final normalized = value < 0 ? 0 : value;
    if (_pendingChangesCount == normalized) {
      return;
    }
    _pendingChangesCount = normalized;
    notifyListeners();
  }

  Future<void> _refreshSessionIfPossible() async {
    final currentSession = _session;
    final connection = _connection;
    if (currentSession == null || connection == null || localContentLocked) {
      return;
    }
    try {
      final refreshed = await _authApiClient.refreshSession(
        serverBaseUri: connection.uri,
        sessionToken: currentSession.sessionToken,
      );
      final updated = currentSession.copyWith(
        expiresAt: refreshed.expiresAt,
        activeDeviceCount: refreshed.activeDeviceCount,
        activeDeviceLimit: refreshed.activeDeviceLimit,
      );
      _session = updated;
      _lockReason = SessionLockReason.none;
      await _sessionStore.saveSession(updated);
    } on AuthFailure catch (error) {
      if (error.kind == AuthFailureKind.unauthorized ||
          error.kind == AuthFailureKind.invalidCredentials) {
        await _lockExpiredSession(message: error.message);
      }
    } finally {
      notifyListeners();
    }
  }

  Future<void> _saveTokenResponse(
    AuthTokenResponse response,
    DeviceIdentity identity,
    Uri serverUri,
  ) async {
    final session = StoredSession.fromTokenResponse(
      response: response,
      deviceId: identity.deviceId,
      deviceName: identity.deviceName,
      platform: identity.platform,
    );
    _session = session;
    _lockedUserId = null;
    _lockReason = SessionLockReason.none;
    await _sessionStore.saveSession(session);
    await _settingsStore.saveLastServerUri(serverUri);
    _lastServerUri = serverUri;
  }

  Future<void> _lockExpiredSession({String? message}) async {
    _lockedUserId = _session?.userId ?? _lockedUserId;
    await _sessionStore.clearSession();
    _session = null;
    _lockReason = SessionLockReason.expired;
    _message = message;
  }

  Future<void> _runBusy(Future<void> Function() action) async {
    _busy = true;
    _message = null;
    notifyListeners();
    try {
      await action();
    } on AuthFailure catch (error) {
      _message = error.message;
    } on ServerConnectionFailure catch (error) {
      _message = error.message;
      _reachability = ServerReachability.offline;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  ServerConnection _requireConnection() {
    final connection = _connection;
    if (connection == null) {
      throw const ServerConnectionFailure('Connect to local server first.');
    }
    return connection;
  }

  Future<DeviceIdentity> _requireDeviceIdentity() async {
    final existing = _deviceIdentity;
    if (existing != null) {
      return existing;
    }
    final identity = await _deviceIdentityStore.readOrCreate();
    _deviceIdentity = identity;
    return identity;
  }
}

enum AppStatusSeverity { neutral, success, warning, danger }
