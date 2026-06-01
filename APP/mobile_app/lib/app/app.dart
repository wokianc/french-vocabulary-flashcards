import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:go_router/go_router.dart';
import 'package:french_vocab_mobile/app/app_providers.dart';
import 'package:french_vocab_mobile/app/app_state.dart';
import 'package:french_vocab_mobile/app/router.dart';
import 'package:french_vocab_mobile/core/design/app_theme.dart';
import 'package:french_vocab_mobile/data/db/app_database.dart';
import 'package:french_vocab_mobile/data/repositories/group_repository.dart';
import 'package:french_vocab_mobile/data/repositories/in_memory_group_repository.dart';
import 'package:french_vocab_mobile/features/learning/domain/flashcard_content.dart';
import 'package:french_vocab_mobile/features/recovery/data/card_recovery_actions.dart';
import 'package:french_vocab_mobile/features/settings/application/user_settings_controller.dart';
import 'package:french_vocab_mobile/features/search/data/global_search_repository.dart';
import 'package:french_vocab_mobile/features/sync/sync.dart';
import 'package:french_vocab_mobile/src/app/session_app_controller.dart';

class FrenchVocabularyApp extends StatelessWidget {
  FrenchVocabularyApp({
    super.key,
    GroupRepository? groupRepository,
    this.appDatabase,
    this.cardRecoveryActions,
    this.flashcardContentRepository,
    this.globalSearchRepository,
    this.sessionController,
    this.syncCoordinator,
    this.appStateController,
    this.userSettingsController,
    this.initialLocation = '/splash',
  }) : groupRepository = groupRepository ?? InMemoryGroupRepository();

  final GroupRepository groupRepository;
  final AppDatabase? appDatabase;
  final CardRecoveryActions? cardRecoveryActions;
  final FlashcardContentRepository? flashcardContentRepository;
  final GlobalSearchRepository? globalSearchRepository;
  final SessionAppController? sessionController;
  final MobileSyncCoordinator? syncCoordinator;
  final AppStateController? appStateController;
  final UserSettingsController? userSettingsController;
  final String initialLocation;

  @override
  Widget build(BuildContext context) {
    final overrides = <Override>[
      groupRepositoryProvider.overrideWithValue(groupRepository),
      if (appDatabase != null)
        appDatabaseProvider.overrideWithValue(appDatabase!),
      if (cardRecoveryActions != null)
        cardRecoveryActionsProvider.overrideWithValue(cardRecoveryActions!),
      if (globalSearchRepository != null)
        globalSearchRepositoryProvider.overrideWithValue(
          globalSearchRepository!,
        ),
      if (sessionController != null)
        externalSessionControllerProvider.overrideWithValue(sessionController),
      if (syncCoordinator != null)
        mobileSyncCoordinatorProvider.overrideWithValue(syncCoordinator),
      if (appStateController != null)
        appStateControllerProvider.overrideWith(
          (ref) => appStateController!,
          disposeNotifier: false,
        ),
      if (userSettingsController != null)
        userSettingsControllerProvider.overrideWith(
          (ref) => userSettingsController!,
          disposeNotifier: false,
        ),
    ];

    return ProviderScope(
      observers: const <ProviderObserver>[AppProviderObserver()],
      overrides: overrides,
      child: _FrenchVocabularyAppView(
        flashcardContentRepository: flashcardContentRepository,
        initialLocation: initialLocation,
      ),
    );
  }
}

final class AppProviderObserver extends ProviderObserver {
  const AppProviderObserver();

  @override
  void providerDidFail(
    ProviderObserverContext context,
    Object error,
    StackTrace stackTrace,
  ) {
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stackTrace,
        library: 'french_vocab_mobile.riverpod',
        context: ErrorDescription('provider ${context.provider} failed'),
      ),
    );
  }
}

class _FrenchVocabularyAppView extends ConsumerStatefulWidget {
  const _FrenchVocabularyAppView({
    required this.flashcardContentRepository,
    required this.initialLocation,
  });

  final FlashcardContentRepository? flashcardContentRepository;
  final String initialLocation;

  @override
  ConsumerState<_FrenchVocabularyAppView> createState() {
    return _FrenchVocabularyAppViewState();
  }
}

class _FrenchVocabularyAppViewState
    extends ConsumerState<_FrenchVocabularyAppView> {
  late final GoRouter _router;

  @override
  void initState() {
    super.initState();
    _router = createAppRouter(
      appStateController: ref.read(appStateControllerProvider),
      groupRepository: ref.read(groupRepositoryProvider),
      cardRecoveryActions: ref.read(cardRecoveryActionsProvider),
      flashcardContentRepository: widget.flashcardContentRepository,
      initialLocation: widget.initialLocation,
    );
  }

  @override
  void dispose() {
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'French Vocabulary',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.navyTheme(),
      routerConfig: _router,
    );
  }
}
