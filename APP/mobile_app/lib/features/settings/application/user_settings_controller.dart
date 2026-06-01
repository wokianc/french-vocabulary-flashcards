import 'package:flutter/foundation.dart';
import 'package:french_vocab_mobile/data/repositories/in_memory_group_repository.dart';
import 'package:french_vocab_mobile/data/repositories/settings_repository.dart';

const Object _unset = Object();

@immutable
class UserSettingsState {
  const UserSettingsState({
    required this.globalTranslationMode,
    required this.groupTranslationModes,
    required this.hapticsEnabled,
    required this.autoDownloadLibraryUpdates,
    required this.loaded,
    this.currentLibraryVersion,
    this.lastServerUrl,
    this.lastSyncAt,
    this.errorMessage,
  });

  factory UserSettingsState.initial() {
    return const UserSettingsState(
      globalTranslationMode: TranslationDisplayMode.chineseAndEnglish,
      groupTranslationModes: <String, GroupTranslationMode>{},
      hapticsEnabled: true,
      autoDownloadLibraryUpdates: true,
      loaded: false,
    );
  }

  final TranslationDisplayMode globalTranslationMode;
  final Map<String, GroupTranslationMode> groupTranslationModes;
  final bool hapticsEnabled;
  final bool autoDownloadLibraryUpdates;
  final bool loaded;
  final String? currentLibraryVersion;
  final String? lastServerUrl;
  final DateTime? lastSyncAt;
  final String? errorMessage;

  GroupTranslationMode groupTranslationMode(String groupId) {
    return groupTranslationModes[groupId] ?? GroupTranslationMode.useGlobal;
  }

  TranslationDisplayMode effectiveTranslationMode(String groupId) {
    return resolveTranslationDisplayMode(
      globalMode: globalTranslationMode,
      groupMode: groupTranslationMode(groupId),
    );
  }

  String translationText({
    required String groupId,
    required String? zh,
    required String? en,
  }) {
    return translationDisplayText(
      effectiveTranslationMode(groupId),
      zh: zh,
      en: en,
    );
  }

  UserSettingsState copyWith({
    TranslationDisplayMode? globalTranslationMode,
    Map<String, GroupTranslationMode>? groupTranslationModes,
    bool? hapticsEnabled,
    bool? autoDownloadLibraryUpdates,
    bool? loaded,
    Object? currentLibraryVersion = _unset,
    Object? lastServerUrl = _unset,
    Object? lastSyncAt = _unset,
    Object? errorMessage = _unset,
  }) {
    return UserSettingsState(
      globalTranslationMode:
          globalTranslationMode ?? this.globalTranslationMode,
      groupTranslationModes:
          groupTranslationModes ?? this.groupTranslationModes,
      hapticsEnabled: hapticsEnabled ?? this.hapticsEnabled,
      autoDownloadLibraryUpdates:
          autoDownloadLibraryUpdates ?? this.autoDownloadLibraryUpdates,
      loaded: loaded ?? this.loaded,
      currentLibraryVersion: currentLibraryVersion == _unset
          ? this.currentLibraryVersion
          : currentLibraryVersion as String?,
      lastServerUrl: lastServerUrl == _unset
          ? this.lastServerUrl
          : lastServerUrl as String?,
      lastSyncAt: lastSyncAt == _unset
          ? this.lastSyncAt
          : lastSyncAt as DateTime?,
      errorMessage: errorMessage == _unset
          ? this.errorMessage
          : errorMessage as String?,
    );
  }
}

class UserSettingsController extends ChangeNotifier {
  UserSettingsController({
    SettingsRepository? settingsRepository,
    String userId = InMemoryGroupRepository.defaultUserId,
    UserSettingsState? initialState,
  }) : _settingsRepository = settingsRepository,
       _userId = userId,
       _state = initialState ?? UserSettingsState.initial();

  final SettingsRepository? _settingsRepository;
  String _userId;
  bool _loading = false;
  UserSettingsState _state;

  UserSettingsState get state => _state;

  bool get isLoading => _loading;

  Future<void> load({
    String? userId,
    Iterable<String> groupIds = const <String>[],
  }) async {
    if (_loading) {
      return;
    }
    _loading = true;
    if (userId != null) {
      _userId = userId;
    }

    final repository = _settingsRepository;
    if (repository == null) {
      _state = _state.copyWith(loaded: true, errorMessage: null);
      _loading = false;
      notifyListeners();
      return;
    }

    try {
      final normalizedGroupIds = groupIds.toSet();
      final groupModes = await repository.getGroupTranslationModes(
        normalizedGroupIds,
      );
      _state = _state.copyWith(
        globalTranslationMode: await repository.getGlobalTranslationMode(),
        groupTranslationModes: <String, GroupTranslationMode>{
          ..._state.groupTranslationModes,
          ...groupModes,
        },
        hapticsEnabled: await repository.getHapticsEnabled(),
        autoDownloadLibraryUpdates: await repository
            .getAutoDownloadLibraryUpdates(),
        currentLibraryVersion: await repository.getCurrentLibraryVersion(),
        lastServerUrl: await repository.getLastServerUrl(),
        lastSyncAt: await repository.getLastSuccessfulSyncAt(userId: _userId),
        loaded: true,
        errorMessage: null,
      );
    } catch (_) {
      _state = _state.copyWith(
        loaded: true,
        errorMessage: 'Settings unavailable',
      );
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<void> setGlobalTranslationMode(TranslationDisplayMode mode) async {
    _state = _state.copyWith(globalTranslationMode: mode, errorMessage: null);
    notifyListeners();
    await _settingsRepository?.setGlobalTranslationMode(mode);
  }

  Future<void> setGroupTranslationMode({
    required String groupId,
    required GroupTranslationMode mode,
  }) async {
    _state = _state.copyWith(
      groupTranslationModes: <String, GroupTranslationMode>{
        ..._state.groupTranslationModes,
        groupId: mode,
      },
      errorMessage: null,
    );
    notifyListeners();
    await _settingsRepository?.setGroupTranslationMode(
      groupId: groupId,
      mode: mode,
    );
  }

  Future<void> setHapticsEnabled(bool enabled) async {
    _state = _state.copyWith(hapticsEnabled: enabled, errorMessage: null);
    notifyListeners();
    await _settingsRepository?.setHapticsEnabled(enabled);
  }

  Future<void> setAutoDownloadLibraryUpdates(bool enabled) async {
    _state = _state.copyWith(
      autoDownloadLibraryUpdates: enabled,
      errorMessage: null,
    );
    notifyListeners();
    await _settingsRepository?.setAutoDownloadLibraryUpdates(enabled);
  }

  Future<void> setLastServerUrl(String? url) async {
    final trimmed = url?.trim() ?? '';
    final value = trimmed.isEmpty ? null : trimmed;
    _state = _state.copyWith(lastServerUrl: value, errorMessage: null);
    notifyListeners();
    await _settingsRepository?.setLastServerUrl(value);
  }
}
