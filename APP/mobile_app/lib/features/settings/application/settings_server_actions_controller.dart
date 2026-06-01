import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart' as sqflite;

import '../../../data/db/app_database.dart';
import '../../../data/repositories/group_repository.dart';
import '../../../data/repositories/learning_state_repository.dart';
import '../../../data/repositories/library_repository.dart';
import '../../../data/repositories/settings_repository.dart';
import '../../../data/repositories/sync_queue_repository.dart';
import '../../../data/repositories/user_state_repository.dart';
import '../../../features/library_import/library_api_client.dart';
import '../../../features/library_import/library_import_service.dart';
import '../../../features/sync/sync.dart';
import '../../../src/app/session_app_controller.dart';

final class SettingsServerActionsController {
  SettingsServerActionsController({
    required AppDatabase appDatabase,
    required GroupRepository groupRepository,
    required MobileSyncCoordinator? syncCoordinator,
    http.Client Function()? httpClientFactory,
    LibraryApiClient Function()? libraryApiClientFactory,
    Future<Directory> Function()? temporaryDirectoryProvider,
    Future<Directory> Function()? supportDirectoryProvider,
    sqflite.DatabaseFactory? databaseFactory,
  }) : _appDatabase = appDatabase,
       _groupRepository = groupRepository,
       _syncCoordinator = syncCoordinator,
       _httpClientFactory = httpClientFactory ?? http.Client.new,
       _libraryApiClientFactory =
           libraryApiClientFactory ?? LibraryApiClient.new,
       _temporaryDirectoryProvider =
           temporaryDirectoryProvider ?? getTemporaryDirectory,
       _supportDirectoryProvider =
           supportDirectoryProvider ?? getApplicationSupportDirectory,
       _databaseFactory = databaseFactory ?? sqflite.databaseFactory;

  final AppDatabase _appDatabase;
  final GroupRepository _groupRepository;
  final MobileSyncCoordinator? _syncCoordinator;
  final http.Client Function() _httpClientFactory;
  final LibraryApiClient Function() _libraryApiClientFactory;
  final Future<Directory> Function() _temporaryDirectoryProvider;
  final Future<Directory> Function() _supportDirectoryProvider;
  final sqflite.DatabaseFactory _databaseFactory;

  Future<LibraryImportResult> downloadLibrary({
    required Uri serverBaseUri,
    required String sessionToken,
    required String userId,
  }) async {
    final apiClient = _libraryApiClientFactory();
    try {
      final service = await _createLibraryImportService(apiClient);
      return service.downloadAndImportLatest(
        serverBaseUri: serverBaseUri,
        sessionToken: sessionToken,
        userId: userId,
        userConfirmedUpdate: true,
        userConfirmedLargeDownload: true,
      );
    } finally {
      apiClient.close();
    }
  }

  Future<SyncOutcome?> runManualSync({
    required SessionAppController sessionController,
  }) async {
    final coordinator = _syncCoordinator;
    if (coordinator != null) {
      return coordinator.sync(SyncTrigger.manualSettings);
    }

    final connection = sessionController.connection;
    final session = sessionController.session;
    final device = sessionController.deviceIdentity;
    if (connection == null || session == null || device == null) {
      return null;
    }

    final httpClient = _httpClientFactory();
    try {
      final engine = UserStateSyncEngine(
        userStateRepository: UserStateRepository(_appDatabase),
        syncQueueRepository: SyncQueueRepository(_appDatabase),
        apiClient: HttpUserStateSyncApiClient(httpClient: httpClient),
      );
      return engine.sync(
        userId: session.userId,
        deviceId: device.deviceId,
        sessionToken: session.sessionToken,
        serverBaseUri: connection.uri,
        trigger: SyncTrigger.manualSettings,
      );
    } finally {
      httpClient.close();
    }
  }

  Future<Iterable<String>> currentGroupIds(String userId) async {
    final snapshot = await _groupRepository.loadSnapshot(userId);
    return snapshot.groups.map((group) => group.id);
  }

  Future<LibraryImportService> _createLibraryImportService(
    LibraryApiClient apiClient,
  ) async {
    final temporaryDirectory = await _temporaryDirectoryProvider();
    final supportDirectory = await _supportDirectoryProvider();
    return LibraryImportService(
      apiClient: apiClient,
      databaseFactory: _databaseFactory,
      scratchDirectory: Directory(
        path.join(temporaryDirectory.path, 'library_import_scratch'),
      ),
      assetRootDirectory: Directory(
        path.join(supportDirectory.path, 'library_assets'),
      ),
      libraryRepository: LibraryRepository(_appDatabase),
      learningStateRepository: LearningStateRepository(_appDatabase),
      settingsRepository: SettingsRepository(_appDatabase),
    );
  }
}
