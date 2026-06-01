import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:french_vocab_mobile/app/app_providers.dart';
import 'package:french_vocab_mobile/app/app_state.dart';
import 'package:french_vocab_mobile/app/router.dart';
import 'package:french_vocab_mobile/core/design/design.dart';

class AppShell extends ConsumerWidget {
  const AppShell({
    required this.child,
    super.key,
  });

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(appStateControllerProvider).state;

    return Scaffold(
      backgroundColor: AppColors.appBackgroundNavy,
      drawer: const _AppNavigationDrawer(),
      body: SafeArea(
        child: Column(
          children: <Widget>[
            _ShellStatusBar(state: state),
            Expanded(child: child),
          ],
        ),
      ),
    );
  }
}

class _ShellStatusBar extends StatelessWidget {
  const _ShellStatusBar({
    required this.state,
  });

  final AppState state;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screenHorizontal,
        AppSpacing.gapSmall,
        AppSpacing.screenHorizontal,
        AppSpacing.gapSmall,
      ),
      child: Row(
        children: <Widget>[
          Builder(
            builder: (context) {
              return AppIconButton(
                icon: Icons.menu_rounded,
                semanticLabel: 'Open navigation',
                onPressed: () => Scaffold.of(context).openDrawer(),
              );
            },
          ),
          const SizedBox(width: AppSpacing.gapSmall),
          Expanded(
            child: AppStatusPill(
              label: state.statusText,
              tone: _toneFor(state.statusLevel),
            ),
          ),
        ],
      ),
    );
  }
}

class _AppNavigationDrawer extends StatelessWidget {
  const _AppNavigationDrawer();

  @override
  Widget build(BuildContext context) {
    return Drawer(
      backgroundColor: AppColors.deepNavySurface,
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.gapSmall),
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.all(AppSpacing.screenHorizontal),
              child: Text(
                'French Vocabulary',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
            ),
            _DrawerDestination(
              icon: Icons.home_outlined,
              label: 'Home',
              location: AppRoutes.home,
            ),
            _DrawerDestination(
              icon: Icons.search_rounded,
              label: 'Global Search',
              location: AppRoutes.search,
            ),
            _DrawerDestination(
              icon: Icons.workspace_premium_outlined,
              label: 'Mastered Cards',
              location: AppRoutes.mastered,
            ),
            _DrawerDestination(
              icon: Icons.restore_from_trash_outlined,
              label: 'Deleted / Removed',
              location: AppRoutes.deleted,
            ),
            _DrawerDestination(
              icon: Icons.edit_note_rounded,
              label: 'Card Edit',
              location: AppRoutes.cardEdit('chat_fr'),
            ),
            const Divider(color: AppColors.navySurfaceLight),
            _DrawerDestination(
              icon: Icons.settings_outlined,
              label: 'Settings',
              location: AppRoutes.settings,
            ),
            _DrawerDestination(
              icon: Icons.router_outlined,
              label: 'Server Connection',
              location: AppRoutes.serverConnection,
            ),
          ],
        ),
      ),
    );
  }
}

class _DrawerDestination extends StatelessWidget {
  const _DrawerDestination({
    required this.icon,
    required this.label,
    required this.location,
  });

  final IconData icon;
  final String label;
  final String location;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon, color: AppColors.warmGoldSoft),
      title: Text(label),
      textColor: AppColors.textPrimaryLight,
      iconColor: AppColors.warmGoldSoft,
      minLeadingWidth: AppSpacing.touchTarget,
      onTap: () {
        Navigator.of(context).pop();
        context.go(location);
      },
    );
  }
}

AppStatusTone _toneFor(AppStatusLevel level) {
  return switch (level) {
    AppStatusLevel.neutral => AppStatusTone.neutral,
    AppStatusLevel.success => AppStatusTone.success,
    AppStatusLevel.warning => AppStatusTone.warning,
    AppStatusLevel.danger => AppStatusTone.danger,
  };
}
