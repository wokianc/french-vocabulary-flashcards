import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:french_vocab_mobile/app/app_providers.dart';
import 'package:french_vocab_mobile/app/router.dart';
import 'package:french_vocab_mobile/core/design/design.dart';

class StartupCheckScreen extends ConsumerWidget {
  const StartupCheckScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(appStateControllerProvider).state;

    return Scaffold(
      backgroundColor: AppColors.appBackgroundNavy,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.screenHorizontal),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                const SizedBox.square(
                  dimension: 32,
                  child: CircularProgressIndicator(
                    strokeWidth: 3,
                    color: AppColors.champagneGold,
                  ),
                ),
                const SizedBox(height: AppSpacing.gapLarge),
                Text(
                  'Startup Check',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: AppSpacing.gapSmall),
                AppStatusPill(label: state.statusText),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class LoginScreen extends ConsumerWidget {
  const LoginScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appState = ref.watch(appStateControllerProvider).state;
    return _AuthSurface(
      title: 'Login',
      subtitle: appState.isLocked
          ? 'Sign in again from Server Connection'
          : 'Local server learning account',
      primaryLabel: 'Login',
      onPrimaryPressed: appState.isLocked
          ? null
          : () {
              ref
                  .read(appStateControllerProvider)
                  .completeStartupForLocalMode();
            },
      secondaryLabel: 'Register',
      onSecondaryPressed: () => context.go(AppRoutes.register),
    );
  }
}

class RegisterScreen extends StatelessWidget {
  const RegisterScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return _AuthSurface(
      title: 'Register',
      subtitle: 'Server-controlled mobile registration',
      primaryLabel: 'Create account',
      onPrimaryPressed: null,
      secondaryLabel: 'Back to login',
      onSecondaryPressed: () => context.go(AppRoutes.login),
    );
  }
}

class LoginRequiredScreen extends ConsumerWidget {
  const LoginRequiredScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appState = ref.watch(appStateControllerProvider).state;

    return Scaffold(
      backgroundColor: AppColors.appBackgroundNavy,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.screenHorizontal),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              AppStatusPill(
                label: appState.statusText,
                tone: AppStatusTone.danger,
              ),
              const Spacer(),
              AppSectionSurface(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    const Text(
                      'Login Required',
                      style: AppTextStyles.frenchWordDark,
                    ),
                    const SizedBox(height: AppSpacing.gapSmall),
                    const Text(
                      'Local learning content is locked until this device signs in again.',
                      style: AppTextStyles.conceptDark,
                    ),
                    const SizedBox(height: AppSpacing.gapSmall),
                    const Text(
                      'Local library, user progress, and pending sync changes stay on this device.',
                      style: AppTextStyles.conceptDark,
                    ),
                    if (appState.pendingSyncCount > 0) ...<Widget>[
                      const SizedBox(height: AppSpacing.gapSmall),
                      Text(
                        '${appState.pendingSyncCount} changes will sync after login.',
                        style: AppTextStyles.smallLabel,
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.gapLarge),
              AppActionButton(
                label: 'Login',
                icon: Icons.login_rounded,
                onPressed: () => context.go(AppRoutes.login),
              ),
              const SizedBox(height: AppSpacing.gapSmall),
              AppActionButton(
                label: 'Server Connection',
                icon: Icons.router_outlined,
                tone: AppActionButtonTone.secondary,
                onPressed: () => context.go(AppRoutes.serverConnection),
              ),
              const Spacer(),
            ],
          ),
        ),
      ),
    );
  }
}

class ServerConnectionDetailScreen extends StatelessWidget {
  const ServerConnectionDetailScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.screenHorizontal),
      children: <Widget>[
        Text(
          'Server Connection Detail',
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: AppSpacing.gapLarge),
        const AppSectionSurface(
          backgroundColor: AppColors.deepNavySurface,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              AppStatusPill(
                label: 'Server offline 路 Local mode',
                tone: AppStatusTone.warning,
              ),
              SizedBox(height: AppSpacing.gapMedium),
              Text('Manual URL fallback: http://192.168.x.x:port'),
            ],
          ),
        ),
      ],
    );
  }
}

class _AuthSurface extends StatelessWidget {
  const _AuthSurface({
    required this.title,
    required this.subtitle,
    required this.primaryLabel,
    required this.onPrimaryPressed,
    required this.secondaryLabel,
    required this.onSecondaryPressed,
  });

  final String title;
  final String subtitle;
  final String primaryLabel;
  final VoidCallback? onPrimaryPressed;
  final String secondaryLabel;
  final VoidCallback onSecondaryPressed;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.appBackgroundNavy,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.screenHorizontal),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: AppSectionSurface(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(title, style: AppTextStyles.frenchWordDark),
                    const SizedBox(height: AppSpacing.gapSmall),
                    Text(subtitle, style: AppTextStyles.conceptDark),
                    const SizedBox(height: AppSpacing.gapLarge),
                    const TextField(
                      decoration: InputDecoration(labelText: 'Username'),
                    ),
                    const SizedBox(height: AppSpacing.gapSmall),
                    const TextField(
                      obscureText: true,
                      decoration: InputDecoration(labelText: 'Password'),
                    ),
                    const SizedBox(height: AppSpacing.gapLarge),
                    AppActionButton(
                      label: primaryLabel,
                      icon: Icons.login_rounded,
                      onPressed: onPrimaryPressed,
                    ),
                    const SizedBox(height: AppSpacing.gapSmall),
                    AppActionButton(
                      label: secondaryLabel,
                      icon: Icons.person_add_alt_1_rounded,
                      tone: AppActionButtonTone.secondary,
                      onPressed: onSecondaryPressed,
                    ),
                    const SizedBox(height: AppSpacing.gapSmall),
                    const Text(
                      'Local Web Server required',
                      style: AppTextStyles.smallLabel,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
