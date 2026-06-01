import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:french_vocab_mobile/app/app_state.dart';
import 'package:french_vocab_mobile/data/db/app_database.dart';
import 'package:french_vocab_mobile/data/repositories/card_repository.dart';
import 'package:french_vocab_mobile/data/repositories/group_repository.dart';
import 'package:french_vocab_mobile/data/repositories/in_memory_group_repository.dart';
import 'package:french_vocab_mobile/data/repositories/sync_queue_repository.dart';
import 'package:french_vocab_mobile/data/repositories/text_override_repository.dart';
import 'package:french_vocab_mobile/data/repositories/user_state_repository.dart';
import 'package:french_vocab_mobile/features/learning/application/learning_session_controller.dart';
import 'package:french_vocab_mobile/features/recovery/data/card_recovery_actions.dart';
import 'package:french_vocab_mobile/features/search/data/global_search_repository.dart';
import 'package:french_vocab_mobile/features/settings/application/settings_server_actions_controller.dart';
import 'package:french_vocab_mobile/features/settings/application/user_settings_controller.dart';
import 'package:french_vocab_mobile/features/sync/sync.dart';
import 'package:french_vocab_mobile/src/app/session_app_controller.dart';

final groupRepositoryProvider = Provider<GroupRepository>((ref) {
  return InMemoryGroupRepository();
});

final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final database = AppDatabase();
  ref.onDispose(() {
    unawaited(database.close());
  });
  return database;
});

final cardRepositoryProvider = Provider<CardRepository>((ref) {
  return CardRepository(ref.watch(appDatabaseProvider));
});

final textOverrideRepositoryProvider = Provider<TextOverrideRepository>((ref) {
  return TextOverrideRepository(ref.watch(appDatabaseProvider));
});

final userStateRepositoryProvider = Provider<UserStateRepository>((ref) {
  return UserStateRepository(ref.watch(appDatabaseProvider));
});

final syncQueueRepositoryProvider = Provider<SyncQueueRepository>((ref) {
  return SyncQueueRepository(ref.watch(appDatabaseProvider));
});

final learningCardStateCommitterProvider = Provider<LearningCardStateCommitter>(
  (ref) {
    return UserStateLearningCardStateCommitter(
      userStateRepository: ref.watch(userStateRepositoryProvider),
    );
  },
);

final cardRecoveryActionsProvider = Provider<CardRecoveryActions>((ref) {
  return UserStateCardRecoveryActions(
    userStateRepository: ref.watch(userStateRepositoryProvider),
  );
});

final globalSearchRepositoryProvider = Provider<GlobalSearchRepository>((ref) {
  return SnapshotGlobalSearchRepository(ref.watch(groupRepositoryProvider));
});

final externalSessionControllerProvider = Provider<SessionAppController?>((
  ref,
) {
  return null;
});

final mobileSyncCoordinatorProvider = Provider<MobileSyncCoordinator?>((ref) {
  return null;
});

final settingsServerActionsControllerProvider =
    Provider<SettingsServerActionsController>((ref) {
      return SettingsServerActionsController(
        appDatabase: ref.watch(appDatabaseProvider),
        groupRepository: ref.watch(groupRepositoryProvider),
        syncCoordinator: ref.watch(mobileSyncCoordinatorProvider),
      );
    });

final appStateControllerProvider = ChangeNotifierProvider<AppStateController>((
  ref,
) {
  final controller = AppStateController(
    sessionController: ref.watch(externalSessionControllerProvider),
    pendingSyncCountReader: ref.watch(mobileSyncCoordinatorProvider),
  );
  unawaited(controller.initialize());
  return controller;
});

final userSettingsControllerProvider =
    ChangeNotifierProvider<UserSettingsController>((ref) {
      final controller = UserSettingsController();
      unawaited(controller.load());
      return controller;
    });
