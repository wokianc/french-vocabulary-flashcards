import 'package:flutter_test/flutter_test.dart';
import 'package:french_vocab_mobile/data/db/app_database.dart';
import 'package:french_vocab_mobile/data/repositories/settings_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  late AppDatabase appDatabase;
  late SettingsRepository settings;

  setUp(() {
    appDatabase = AppDatabase(
      databaseFactory: databaseFactoryFfi,
      databasePath: inMemoryDatabasePath,
    );
    settings = SettingsRepository(appDatabase);
  });

  tearDown(() async {
    await appDatabase.close();
  });

  test(
    'defaults to both translations, haptics on, and auto-download on',
    () async {
      expect(
        await settings.getGlobalTranslationMode(),
        TranslationDisplayMode.chineseAndEnglish,
      );
      expect(
        await settings.getGroupTranslationMode('daily-core'),
        GroupTranslationMode.useGlobal,
      );
      expect(await settings.getHapticsEnabled(), isTrue);
      expect(await settings.getAutoDownloadLibraryUpdates(), isTrue);
    },
  );

  test('resolves group translation override before global setting', () async {
    await settings.setGlobalTranslationMode(TranslationDisplayMode.englishOnly);
    await settings.setGroupTranslationMode(
      groupId: 'daily-core',
      mode: GroupTranslationMode.chineseOnly,
    );

    expect(
      await settings.effectiveTranslationMode('daily-core'),
      TranslationDisplayMode.chineseOnly,
    );
    expect(
      await settings.effectiveTranslationMode('review'),
      TranslationDisplayMode.englishOnly,
    );
  });

  test(
    'persists haptics, download policy, server url, and sync facts',
    () async {
      await settings.setHapticsEnabled(false);
      await settings.setAutoDownloadLibraryUpdates(false);
      await settings.setLastServerUrl('http://192.168.1.10:8765');
      await settings.setString('current_library_version', 'fr-nouns-v2');
      await settings.setString(
        'sync.last_successful_at.user-1',
        '2026-05-13T08:00:00Z',
      );

      expect(await settings.getHapticsEnabled(), isFalse);
      expect(await settings.getAutoDownloadLibraryUpdates(), isFalse);
      expect(await settings.getLastServerUrl(), 'http://192.168.1.10:8765');
      expect(await settings.getCurrentLibraryVersion(), 'fr-nouns-v2');
      expect(
        await settings.getLastSuccessfulSyncAt(userId: 'user-1'),
        DateTime.utc(2026, 5, 13, 8),
      );
    },
  );

  test('formats translation blocks according to the selected mode', () {
    expect(
      translationDisplayText(
        TranslationDisplayMode.chineseOnly,
        zh: '猫',
        en: 'cat',
      ),
      '猫',
    );
    expect(
      translationDisplayText(
        TranslationDisplayMode.englishOnly,
        zh: '猫',
        en: 'cat',
      ),
      'cat',
    );
    expect(
      translationDisplayText(
        TranslationDisplayMode.chineseAndEnglish,
        zh: '猫',
        en: 'cat',
      ),
      '猫 · cat',
    );
  });
}
