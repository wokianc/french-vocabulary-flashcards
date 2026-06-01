import 'package:sqflite/sqflite.dart';

import 'repository_base.dart';

enum TranslationDisplayMode {
  chineseOnly('chinese_only', 'Chinese only'),
  englishOnly('english_only', 'English only'),
  chineseAndEnglish('chinese_english', 'Chinese + English');

  const TranslationDisplayMode(this.value, this.label);

  final String value;
  final String label;

  static TranslationDisplayMode parse(String? value) {
    return switch (value) {
      'chinese_only' => TranslationDisplayMode.chineseOnly,
      'english_only' => TranslationDisplayMode.englishOnly,
      'chinese_english' => TranslationDisplayMode.chineseAndEnglish,
      _ => TranslationDisplayMode.chineseAndEnglish,
    };
  }
}

enum GroupTranslationMode {
  useGlobal('use_global', 'Use global'),
  chineseOnly('chinese_only', 'Chinese only'),
  englishOnly('english_only', 'English only'),
  chineseAndEnglish('chinese_english', 'Chinese + English');

  const GroupTranslationMode(this.value, this.label);

  final String value;
  final String label;

  TranslationDisplayMode? get explicitMode {
    return switch (this) {
      GroupTranslationMode.useGlobal => null,
      GroupTranslationMode.chineseOnly => TranslationDisplayMode.chineseOnly,
      GroupTranslationMode.englishOnly => TranslationDisplayMode.englishOnly,
      GroupTranslationMode.chineseAndEnglish =>
        TranslationDisplayMode.chineseAndEnglish,
    };
  }

  static GroupTranslationMode parse(String? value) {
    return switch (value) {
      'chinese_only' => GroupTranslationMode.chineseOnly,
      'english_only' => GroupTranslationMode.englishOnly,
      'chinese_english' => GroupTranslationMode.chineseAndEnglish,
      'use_global' => GroupTranslationMode.useGlobal,
      _ => GroupTranslationMode.useGlobal,
    };
  }
}

const String globalTranslationModeSettingKey = 'translation.global_mode';
const String hapticsEnabledSettingKey = 'haptics.enabled';
const String lastServerUrlSettingKey = 'server.last_url';
const String _autoDownloadLibraryUpdatesSettingKey =
    'auto_download_library_updates';
const String _currentLibraryVersionSettingKey = 'current_library_version';

String groupTranslationModeSettingKey(String groupId) {
  return 'translation.group.$groupId';
}

TranslationDisplayMode resolveTranslationDisplayMode({
  required TranslationDisplayMode globalMode,
  required GroupTranslationMode groupMode,
}) {
  return groupMode.explicitMode ?? globalMode;
}

String translationDisplayText(
  TranslationDisplayMode mode, {
  required String? zh,
  required String? en,
}) {
  final zhText = zh?.trim() ?? '';
  final enText = en?.trim() ?? '';

  return switch (mode) {
    TranslationDisplayMode.chineseOnly => zhText,
    TranslationDisplayMode.englishOnly => enText,
    TranslationDisplayMode.chineseAndEnglish => [
      if (zhText.isNotEmpty) zhText,
      if (enText.isNotEmpty) enText,
    ].join(' · '),
  };
}

final class SettingsRepository extends RepositoryBase {
  SettingsRepository(super.appDatabase);

  Future<String?> getString(String key) async {
    final db = await database;
    final rows = await db.query(
      'app_settings',
      columns: ['value'],
      where: 'key = ?',
      whereArgs: [key],
      limit: 1,
    );
    if (rows.isEmpty) {
      return null;
    }
    return rows.single['value']! as String;
  }

  Future<void> setString(String key, String value) async {
    final db = await database;
    await db.insert('app_settings', {
      'key': key,
      'value': value,
      'value_type': 'string',
      'updated_at': iso(DateTime.now()),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> delete(String key) async {
    final db = await database;
    await db.delete('app_settings', where: 'key = ?', whereArgs: [key]);
  }

  Future<bool> getBool(String key, {required bool fallback}) async {
    final value = await getString(key);
    if (value == null) {
      return fallback;
    }
    return value == 'true';
  }

  Future<void> setBool(String key, bool value) async {
    await setString(key, value ? 'true' : 'false');
  }

  Future<TranslationDisplayMode> getGlobalTranslationMode() async {
    return TranslationDisplayMode.parse(
      await getString(globalTranslationModeSettingKey),
    );
  }

  Future<void> setGlobalTranslationMode(TranslationDisplayMode mode) {
    return setString(globalTranslationModeSettingKey, mode.value);
  }

  Future<GroupTranslationMode> getGroupTranslationMode(String groupId) async {
    return GroupTranslationMode.parse(
      await getString(groupTranslationModeSettingKey(groupId)),
    );
  }

  Future<Map<String, GroupTranslationMode>> getGroupTranslationModes(
    Iterable<String> groupIds,
  ) async {
    final result = <String, GroupTranslationMode>{};
    for (final groupId in groupIds.toSet()) {
      result[groupId] = await getGroupTranslationMode(groupId);
    }
    return result;
  }

  Future<void> setGroupTranslationMode({
    required String groupId,
    required GroupTranslationMode mode,
  }) {
    return setString(groupTranslationModeSettingKey(groupId), mode.value);
  }

  Future<TranslationDisplayMode> effectiveTranslationMode(
    String groupId,
  ) async {
    return resolveTranslationDisplayMode(
      globalMode: await getGlobalTranslationMode(),
      groupMode: await getGroupTranslationMode(groupId),
    );
  }

  Future<bool> getHapticsEnabled() {
    return getBool(hapticsEnabledSettingKey, fallback: true);
  }

  Future<void> setHapticsEnabled(bool enabled) {
    return setBool(hapticsEnabledSettingKey, enabled);
  }

  Future<bool> getAutoDownloadLibraryUpdates() {
    return getBool(_autoDownloadLibraryUpdatesSettingKey, fallback: true);
  }

  Future<void> setAutoDownloadLibraryUpdates(bool enabled) {
    return setBool(_autoDownloadLibraryUpdatesSettingKey, enabled);
  }

  Future<String?> getCurrentLibraryVersion() {
    return getString(_currentLibraryVersionSettingKey);
  }

  Future<String?> getLastServerUrl() {
    return getString(lastServerUrlSettingKey);
  }

  Future<void> setLastServerUrl(String? url) async {
    final trimmed = url?.trim() ?? '';
    if (trimmed.isEmpty) {
      await delete(lastServerUrlSettingKey);
      return;
    }
    await setString(lastServerUrlSettingKey, trimmed);
  }

  Future<DateTime?> getLastSuccessfulSyncAt({required String userId}) async {
    final value = await getString(_lastSyncKey(userId));
    if (value == null || value.isEmpty) {
      return null;
    }
    return DateTime.tryParse(value)?.toUtc();
  }
}

String _lastSyncKey(String userId) => 'sync.last_successful_at.$userId';
