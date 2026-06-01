import 'package:go_router/go_router.dart';
import 'package:french_vocab_mobile/app/app_shell.dart';
import 'package:french_vocab_mobile/app/app_state.dart';
import 'package:french_vocab_mobile/app/mobile_feature_boundaries.dart';
import 'package:french_vocab_mobile/data/repositories/group_repository.dart';
import 'package:french_vocab_mobile/features/card_edit/presentation/card_edit_screen.dart'
    show CardEditScreen;
import 'package:french_vocab_mobile/features/cards/presentation/card_detail_screen.dart';
import 'package:french_vocab_mobile/features/groups/presentation/group_home_screen.dart';
import 'package:french_vocab_mobile/features/auth/presentation/login_screen.dart'
    as session_auth;
import 'package:french_vocab_mobile/features/learning/domain/flashcard_content.dart';
import 'package:french_vocab_mobile/features/learning/presentation/flashcard_learning_screen.dart';
import 'package:french_vocab_mobile/features/mastered/presentation/mastered_cards_screen.dart';
import 'package:french_vocab_mobile/features/recovery/data/card_recovery_actions.dart';
import 'package:french_vocab_mobile/features/recovery/presentation/deleted_removed_cards_screen.dart';
import 'package:french_vocab_mobile/features/search/presentation/global_search_screen.dart';
import 'package:french_vocab_mobile/features/settings/presentation/settings_placeholder_screen.dart';
import 'package:french_vocab_mobile/features/shell/presentation/m06_screens.dart';

class AppRoutes {
  const AppRoutes._();

  static const String splash = '/splash';
  static const String login = '/login';
  static const String register = '/register';
  static const String loginRequired = '/login-required';
  static const String home = '/';
  static const String search = '/search';
  static const String mastered = '/mastered';
  static const String deleted = '/deleted-removed';
  static const String settings = '/settings';
  static const String serverConnection = '/server-connection';

  static const List<String> guardedRoutePaths = <String>[
    splash,
    login,
    register,
    loginRequired,
    home,
    search,
    mastered,
    deleted,
    settings,
    serverConnection,
    '/learning/:groupId',
    '/card/:cardKey',
    '/edit/:cardKey',
  ];

  static String learning(String groupId, {String? groupName}) {
    final encodedGroupId = Uri.encodeComponent(groupId);
    final name =
        groupName == null ? '' : '?name=${Uri.encodeComponent(groupName)}';
    return '/learning/$encodedGroupId$name';
  }

  static String cardDetail(String cardKey) {
    return '/card/${Uri.encodeComponent(cardKey)}';
  }

  static String cardEdit(String cardKey) {
    return '/edit/${Uri.encodeComponent(cardKey)}';
  }
}

class AppRouteNames {
  const AppRouteNames._();

  static const String home = 'home';
  static const String learning = 'learning';
  static const String search = 'search';
  static const String mastered = 'mastered';
  static const String deleted = 'deleted';
  static const String settings = 'settings';
  static const String serverConnection = 'serverConnection';
  static const String cardDetail = 'cardDetail';
  static const String cardEdit = 'cardEdit';
}

GoRouter createAppRouter({
  required AppStateController appStateController,
  required GroupRepository groupRepository,
  required CardRecoveryActions cardRecoveryActions,
  FlashcardContentRepository? flashcardContentRepository,
  String initialLocation = AppRoutes.splash,
}) {
  MobileFeatureBoundaries.debugAssertAllowedRoutePaths(
    AppRoutes.guardedRoutePaths,
  );

  return GoRouter(
    initialLocation: initialLocation,
    refreshListenable: appStateController,
    redirect: (context, routerState) {
      return _redirectFor(appStateController.state, routerState.uri.path);
    },
    routes: <RouteBase>[
      GoRoute(
        path: AppRoutes.splash,
        builder: (context, state) => const StartupCheckScreen(),
      ),
      GoRoute(
        path: AppRoutes.login,
        builder: (context, state) {
          final sessionController = appStateController.sessionController;
          if (sessionController != null) {
            return session_auth.LoginScreen(controller: sessionController);
          }
          return const LoginScreen();
        },
      ),
      GoRoute(
        path: AppRoutes.register,
        builder: (context, state) => const RegisterScreen(),
      ),
      GoRoute(
        path: AppRoutes.loginRequired,
        builder: (context, state) => const LoginRequiredScreen(),
      ),
      ShellRoute(
        builder: (context, state, child) => AppShell(child: child),
        routes: <RouteBase>[
          GoRoute(
            path: AppRoutes.home,
            name: AppRouteNames.home,
            builder: (context, state) {
              return GroupHomeScreen(
                groupRepository: groupRepository,
                userId: appStateController.state.userId,
              );
            },
          ),
          GoRoute(
            path: '/learning/:groupId',
            name: AppRouteNames.learning,
            builder: (context, state) {
              final groupId = state.pathParameters['groupId'] ?? 'unknown';
              final groupName = state.uri.queryParameters['name'] ?? 'Learning';
              return FlashcardLearningScreen(
                group: LearningGroupRouteArgument(
                  groupId: groupId,
                  groupName: groupName,
                ),
                groupRepository: groupRepository,
                cardRecoveryActions: cardRecoveryActions,
                repository: flashcardContentRepository,
                userId: appStateController.state.userId,
              );
            },
          ),
          GoRoute(
            path: AppRoutes.search,
            name: AppRouteNames.search,
            builder: (context, state) => const GlobalSearchScreen(),
          ),
          GoRoute(
            path: AppRoutes.mastered,
            name: AppRouteNames.mastered,
            builder: (context, state) => const MasteredCardsScreen(),
          ),
          GoRoute(
            path: AppRoutes.deleted,
            name: AppRouteNames.deleted,
            builder: (context, state) {
              return DeletedRemovedCardsScreen(
                groupRepository: groupRepository,
                cardRecoveryActions: cardRecoveryActions,
                userId: appStateController.state.userId,
              );
            },
          ),
          GoRoute(
            path: '/card/:cardKey',
            name: AppRouteNames.cardDetail,
            builder: (context, state) {
              return CardDetailScreen(
                cardKey: state.pathParameters['cardKey'] ?? 'unknown',
              );
            },
          ),
          GoRoute(
            path: '/edit/:cardKey',
            name: AppRouteNames.cardEdit,
            builder: (context, state) {
              return CardEditScreen(
                cardKey: state.pathParameters['cardKey'] ?? 'unknown',
              );
            },
          ),
          GoRoute(
            path: AppRoutes.settings,
            name: AppRouteNames.settings,
            builder: (context, state) => const SettingsScreen(),
          ),
          GoRoute(
            path: AppRoutes.serverConnection,
            name: AppRouteNames.serverConnection,
            builder: (context, state) => const ServerConnectionDetailScreen(),
          ),
        ],
      ),
    ],
  );
}

String? _redirectFor(AppState appState, String path) {
  if (appState.isStarting) {
    return path == AppRoutes.splash ? null : AppRoutes.splash;
  }

  if (appState.isLocked) {
    if (_isLockedAllowedPath(path)) {
      return null;
    }
    return AppRoutes.loginRequired;
  }

  if (appState.needsLogin) {
    if (_isLoginAllowedPath(path)) {
      return null;
    }
    return AppRoutes.login;
  }

  if (_isStartupOnlyPath(path)) {
    return AppRoutes.home;
  }

  return null;
}

bool _isStartupOnlyPath(String path) {
  return path == AppRoutes.splash ||
      path == AppRoutes.loginRequired ||
      path == AppRoutes.login ||
      path == AppRoutes.register;
}

bool _isLoginAllowedPath(String path) {
  return path == AppRoutes.login ||
      path == AppRoutes.register ||
      path == AppRoutes.serverConnection;
}

bool _isLockedAllowedPath(String path) {
  return path == AppRoutes.loginRequired ||
      path == AppRoutes.login ||
      path == AppRoutes.serverConnection;
}
