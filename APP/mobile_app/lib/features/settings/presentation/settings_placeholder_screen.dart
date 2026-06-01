import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:french_vocab_mobile/app/app_providers.dart';
import 'package:french_vocab_mobile/app/app_state.dart';
import 'package:french_vocab_mobile/app/router.dart';
import 'package:french_vocab_mobile/core/design/design.dart';
import 'package:french_vocab_mobile/data/models/models.dart' as model;
import 'package:french_vocab_mobile/data/repositories/group_repository.dart';
import 'package:french_vocab_mobile/data/repositories/settings_repository.dart';
import 'package:french_vocab_mobile/features/library_import/library_import_failures.dart';
import 'package:french_vocab_mobile/features/settings/application/user_settings_controller.dart';
import 'package:french_vocab_mobile/features/sync/sync.dart';
import 'package:french_vocab_mobile/src/app/session_app_controller.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({
    this.settingsController,
    this.sessionController,
    super.key,
  });

  final UserSettingsController? settingsController;
  final SessionAppController? sessionController;

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  final _serverUrlController = TextEditingController();
  Future<GroupRepositorySnapshot>? _groupsFuture;
  String? _loadedSettingsKey;
  bool _seededServerUrl = false;
  bool _libraryImportRunning = false;
  bool _manualSyncRunning = false;
  String? _serverActionMessage;
  AppStatusTone _serverActionTone = AppStatusTone.neutral;

  @override
  void dispose() {
    _serverUrlController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final appStateController = ref.watch(appStateControllerProvider);
    final appState = appStateController.state;
    final UserSettingsController settingsController =
        widget.settingsController ?? ref.watch(userSettingsControllerProvider)!;
    final sessionController = widget.sessionController ??
        ref.watch(externalSessionControllerProvider);

    _groupsFuture ??=
        ref.read(groupRepositoryProvider).loadSnapshot(appState.userId);

    return AnimatedBuilder(
      animation: settingsController,
      builder: (context, _) {
        return FutureBuilder<GroupRepositorySnapshot>(
          future: _groupsFuture,
          builder: (context, snapshot) {
            final groups = snapshot.data?.groups ?? <model.VocabularyGroup>[];
            _ensureSettingsLoaded(
              settingsController,
              userId: appState.userId,
              groups: groups,
            );
            _seedServerUrl(
              settingsController.state.lastServerUrl ??
                  sessionController?.lastServerUri?.toString(),
            );

            return ListView(
              padding: const EdgeInsets.all(AppSpacing.screenHorizontal),
              children: <Widget>[
                _SettingsHeader(onBack: () => context.go(AppRoutes.home)),
                if (settingsController.state.errorMessage != null) ...[
                  const SizedBox(height: AppSpacing.sectionGap),
                  AppStatusPill(
                    label: settingsController.state.errorMessage!,
                    tone: AppStatusTone.warning,
                  ),
                ],
                const SizedBox(height: AppSpacing.largeGap),
                _TranslationSettingsSection(
                  state: settingsController.state,
                  groups: groups,
                  groupsLoading:
                      snapshot.connectionState != ConnectionState.done,
                  onGlobalChanged: (mode) {
                    unawaited(
                      settingsController.setGlobalTranslationMode(mode),
                    );
                  },
                  onGroupChanged: (groupId, mode) {
                    unawaited(
                      settingsController.setGroupTranslationMode(
                        groupId: groupId,
                        mode: mode,
                      ),
                    );
                  },
                ),
                const SizedBox(height: AppSpacing.largeGap),
                _BehaviorSettingsSection(
                  state: settingsController.state,
                  onHapticsChanged: (enabled) {
                    unawaited(settingsController.setHapticsEnabled(enabled));
                  },
                  onAutoDownloadChanged: (enabled) {
                    unawaited(
                      settingsController.setAutoDownloadLibraryUpdates(enabled),
                    );
                  },
                ),
                const SizedBox(height: AppSpacing.largeGap),
                _ServerSettingsSection(
                  appState: appState,
                  settingsState: settingsController.state,
                  serverUrlController: _serverUrlController,
                  sessionController: sessionController,
                  onConnectOrSave: () {
                    final input = _serverUrlController.text;
                    unawaited(settingsController.setLastServerUrl(input));
                    if (sessionController != null) {
                      unawaited(sessionController.connectManual(input));
                    }
                  },
                  libraryImportRunning: _libraryImportRunning,
                  manualSyncRunning: _manualSyncRunning,
                  actionMessage: _serverActionMessage,
                  actionMessageTone: _serverActionTone,
                  onDownloadLibrary: () {
                    unawaited(
                      _downloadLibrary(
                        settingsController: settingsController,
                        sessionController: sessionController,
                      ),
                    );
                  },
                  onManualSync: () {
                    if (sessionController == null) {
                      appStateController.attemptManualSyncFromSettings();
                      return;
                    }
                    unawaited(
                      _runManualSync(
                        settingsController: settingsController,
                        sessionController: sessionController,
                      ),
                    );
                  },
                  onLogout: () {
                    unawaited(appStateController.logout());
                  },
                ),
                const SizedBox(height: AppSpacing.largeGap),
                _SettingsLink(
                  label: 'Global Search',
                  icon: Icons.search_rounded,
                  onPressed: () => context.go(AppRoutes.search),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _ensureSettingsLoaded(
    UserSettingsController controller, {
    required String userId,
    required List<model.VocabularyGroup> groups,
  }) {
    final key = '$userId:${groups.map((group) => group.id).join('|')}';
    if (_loadedSettingsKey == key) {
      return;
    }
    _loadedSettingsKey = key;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      unawaited(
        controller.load(
          userId: userId,
          groupIds: groups.map((group) => group.id),
        ),
      );
    });
  }

  void _seedServerUrl(String? url) {
    if (_seededServerUrl || url == null || url.isEmpty) {
      return;
    }
    _seededServerUrl = true;
    _serverUrlController.text = url;
  }

  Future<void> _downloadLibrary({
    required UserSettingsController settingsController,
    required SessionAppController? sessionController,
  }) async {
    if (_libraryImportRunning) {
      return;
    }
    final controller = sessionController;
    final connection = controller?.connection;
    final session = controller?.session;
    if (controller == null || connection == null || session == null) {
      _setServerAction(
        'Connect and log in before downloading library.',
        AppStatusTone.warning,
      );
      return;
    }

    setState(() {
      _libraryImportRunning = true;
      _serverActionMessage = 'Downloading library...';
      _serverActionTone = AppStatusTone.neutral;
    });

    try {
      final serverActions = ref.read(settingsServerActionsControllerProvider);
      final result = await serverActions.downloadLibrary(
        serverBaseUri: connection.uri,
        sessionToken: session.sessionToken,
        userId: session.userId,
      );
      if (!mounted) {
        return;
      }
      await settingsController.load(
        userId: session.userId,
        groupIds: await serverActions.currentGroupIds(session.userId),
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _groupsFuture =
            ref.read(groupRepositoryProvider).loadSnapshot(session.userId);
        _serverActionMessage = result.cardCount == 0
            ? 'Library already up to date.'
            : 'Library imported - ${result.cardCount} cards';
        _serverActionTone = AppStatusTone.success;
      });
    } on LibraryImportFailure catch (error) {
      if (!mounted) {
        return;
      }
      _setServerAction(error.message, AppStatusTone.warning);
    } on Object catch (error, stackTrace) {
      _reportSettingsActionFailure(error, stackTrace);
      if (!mounted) {
        return;
      }
      _setServerAction(
        'Library import failed. Please try again.',
        AppStatusTone.warning,
      );
    } finally {
      if (mounted) {
        setState(() {
          _libraryImportRunning = false;
        });
      }
    }
  }

  Future<void> _runManualSync({
    required UserSettingsController settingsController,
    required SessionAppController sessionController,
  }) async {
    if (_manualSyncRunning) {
      return;
    }
    final connection = sessionController.connection;
    final session = sessionController.session;
    final device = sessionController.deviceIdentity;
    if (connection == null || session == null || device == null) {
      _setServerAction(
        'Connect and log in before syncing.',
        AppStatusTone.warning,
      );
      return;
    }

    setState(() {
      _manualSyncRunning = true;
      _serverActionMessage = 'Syncing changes...';
      _serverActionTone = AppStatusTone.neutral;
    });

    try {
      final serverActions = ref.read(settingsServerActionsControllerProvider);
      final outcome = await serverActions.runManualSync(
        sessionController: sessionController,
      );
      if (!mounted) {
        return;
      }
      if (outcome == null) {
        _setServerAction(
          'Sync is already running or unavailable.',
          AppStatusTone.warning,
        );
        return;
      }
      sessionController.setPendingChangesCount(outcome.pendingCount);
      await settingsController.load(
        userId: session.userId,
        groupIds: await serverActions.currentGroupIds(session.userId),
      );
      if (!mounted) {
        return;
      }
      if (outcome.status == SyncOutcomeStatus.sessionExpired) {
        await sessionController.lockExpiredSession(
          message: outcome.errorMessage,
        );
      }
      _setServerAction(
        outcome.isSuccess
            ? 'Sync complete - ${outcome.pendingCount} waiting'
            : outcome.errorMessage ?? 'Sync failed.',
        outcome.isSuccess ? AppStatusTone.success : AppStatusTone.warning,
      );
    } on Object catch (error, stackTrace) {
      _reportSettingsActionFailure(error, stackTrace);
      if (!mounted) {
        return;
      }
      _setServerAction('Sync failed. Please try again.', AppStatusTone.warning);
    } finally {
      if (mounted) {
        setState(() {
          _manualSyncRunning = false;
        });
      }
    }
  }

  void _setServerAction(String message, AppStatusTone tone) {
    setState(() {
      _serverActionMessage = message;
      _serverActionTone = tone;
    });
  }
}

void _reportSettingsActionFailure(Object error, StackTrace stackTrace) {
  FlutterError.reportError(
    FlutterErrorDetails(
      exception: error,
      stack: stackTrace,
      library: 'french_vocab_mobile.settings',
    ),
  );
}

class _SettingsHeader extends StatelessWidget {
  const _SettingsHeader({required this.onBack});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        AppIconButton(
          semanticLabel: 'Back',
          icon: Icons.arrow_back_rounded,
          onPressed: onBack,
        ),
        const SizedBox(width: AppSpacing.sectionGap),
        Expanded(
          child: Text(
            'Settings',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
        ),
      ],
    );
  }
}

class _TranslationSettingsSection extends StatelessWidget {
  const _TranslationSettingsSection({
    required this.state,
    required this.groups,
    required this.groupsLoading,
    required this.onGlobalChanged,
    required this.onGroupChanged,
  });

  final UserSettingsState state;
  final List<model.VocabularyGroup> groups;
  final bool groupsLoading;
  final ValueChanged<TranslationDisplayMode> onGlobalChanged;
  final void Function(String groupId, GroupTranslationMode mode) onGroupChanged;

  @override
  Widget build(BuildContext context) {
    return AppSectionSurface(
      backgroundColor: AppColors.deepNavySurface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          _SectionTitle(icon: Icons.translate_rounded, label: 'Translation'),
          const SizedBox(height: AppSpacing.sectionGap),
          SegmentedButton<TranslationDisplayMode>(
            showSelectedIcon: false,
            segments: const <ButtonSegment<TranslationDisplayMode>>[
              ButtonSegment(
                value: TranslationDisplayMode.chineseOnly,
                label: Text('Chinese'),
              ),
              ButtonSegment(
                value: TranslationDisplayMode.englishOnly,
                label: Text('English'),
              ),
              ButtonSegment(
                value: TranslationDisplayMode.chineseAndEnglish,
                label: Text('Both'),
              ),
            ],
            selected: <TranslationDisplayMode>{state.globalTranslationMode},
            onSelectionChanged: (values) => onGlobalChanged(values.single),
          ),
          const SizedBox(height: AppSpacing.gapLarge),
          Text(
            'Group override',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: AppSpacing.gapSmall),
          if (groupsLoading)
            const LinearProgressIndicator(
              minHeight: 3,
              color: AppColors.champagneGold,
            )
          else if (groups.isEmpty)
            Text(
              'No groups available.',
              style: Theme.of(context).textTheme.bodySmall,
            )
          else
            for (final group in groups) ...<Widget>[
              _GroupTranslationRow(
                group: group,
                value: state.groupTranslationMode(group.id),
                onChanged: (mode) => onGroupChanged(group.id, mode),
              ),
              if (group != groups.last)
                const SizedBox(height: AppSpacing.sectionGap),
            ],
        ],
      ),
    );
  }
}

class _GroupTranslationRow extends StatelessWidget {
  const _GroupTranslationRow({
    required this.group,
    required this.value,
    required this.onChanged,
  });

  final model.VocabularyGroup group;
  final GroupTranslationMode value;
  final ValueChanged<GroupTranslationMode> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Expanded(
          child: Text(
            group.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ),
        const SizedBox(width: AppSpacing.sectionGap),
        SizedBox(
          width: 168,
          child: DropdownButtonFormField<GroupTranslationMode>(
            initialValue: value,
            isExpanded: true,
            decoration: const InputDecoration(
              isDense: true,
              contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            ),
            items: GroupTranslationMode.values.map((mode) {
              return DropdownMenuItem<GroupTranslationMode>(
                value: mode,
                child: Text(mode.label, overflow: TextOverflow.ellipsis),
              );
            }).toList(),
            onChanged: (mode) {
              if (mode != null) {
                onChanged(mode);
              }
            },
          ),
        ),
      ],
    );
  }
}

class _BehaviorSettingsSection extends StatelessWidget {
  const _BehaviorSettingsSection({
    required this.state,
    required this.onHapticsChanged,
    required this.onAutoDownloadChanged,
  });

  final UserSettingsState state;
  final ValueChanged<bool> onHapticsChanged;
  final ValueChanged<bool> onAutoDownloadChanged;

  @override
  Widget build(BuildContext context) {
    return AppSectionSurface(
      backgroundColor: AppColors.deepNavySurface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          _SectionTitle(icon: Icons.tune_rounded, label: 'Behavior'),
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            title: const Text('Haptic feedback'),
            value: state.hapticsEnabled,
            onChanged: onHapticsChanged,
          ),
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            title: const Text('Auto-download library updates'),
            value: state.autoDownloadLibraryUpdates,
            onChanged: onAutoDownloadChanged,
          ),
        ],
      ),
    );
  }
}

class _ServerSettingsSection extends StatelessWidget {
  const _ServerSettingsSection({
    required this.appState,
    required this.settingsState,
    required this.serverUrlController,
    required this.sessionController,
    required this.libraryImportRunning,
    required this.manualSyncRunning,
    required this.actionMessage,
    required this.actionMessageTone,
    required this.onConnectOrSave,
    required this.onDownloadLibrary,
    required this.onManualSync,
    required this.onLogout,
  });

  final AppState appState;
  final UserSettingsState settingsState;
  final TextEditingController serverUrlController;
  final SessionAppController? sessionController;
  final bool libraryImportRunning;
  final bool manualSyncRunning;
  final String? actionMessage;
  final AppStatusTone actionMessageTone;
  final VoidCallback onConnectOrSave;
  final VoidCallback onDownloadLibrary;
  final VoidCallback onManualSync;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    final effectiveLastUrl =
        settingsState.lastServerUrl ?? sessionController?.lastServerUri;
    final busy = sessionController?.busy ?? false;

    return AppSectionSurface(
      backgroundColor: AppColors.deepNavySurface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          _SectionTitle(icon: Icons.router_outlined, label: 'Server'),
          const SizedBox(height: AppSpacing.sectionGap),
          AppStatusPill(
            label: appState.statusText,
            tone: _toneForAppState(appState.statusLevel),
          ),
          if (actionMessage != null) ...<Widget>[
            const SizedBox(height: AppSpacing.gapSmall),
            AppStatusPill(label: actionMessage!, tone: actionMessageTone),
          ],
          const SizedBox(height: AppSpacing.sectionGap),
          _FactRow(
            label: 'Last server URL',
            value: effectiveLastUrl?.toString() ?? 'Not set',
          ),
          _FactRow(
            label: 'Last sync time',
            value: _formatDateTime(settingsState.lastSyncAt),
          ),
          _FactRow(
            label: 'Pending sync',
            value: appState.pendingSyncCount.toString(),
          ),
          _FactRow(
            label: 'Library version',
            value: settingsState.currentLibraryVersion ?? 'No library',
          ),
          const SizedBox(height: AppSpacing.sectionGap),
          TextField(
            key: const ValueKey<String>('settings-server-url-field'),
            controller: serverUrlController,
            keyboardType: TextInputType.url,
            decoration: const InputDecoration(
              labelText: 'Manual server URL',
              hintText: 'http://192.168.x.x:8765',
            ),
          ),
          const SizedBox(height: AppSpacing.sectionGap),
          Wrap(
            spacing: AppSpacing.gapSmall,
            runSpacing: AppSpacing.gapSmall,
            children: <Widget>[
              AppActionButton(
                key: const ValueKey<String>('settings-server-connect-button'),
                label: sessionController == null ? 'Save URL' : 'Connect',
                icon: Icons.link_rounded,
                tone: AppActionButtonTone.secondary,
                onPressed: busy ? null : onConnectOrSave,
              ),
              AppActionButton(
                key: const ValueKey<String>('settings-download-library-button'),
                label: libraryImportRunning
                    ? 'Downloading...'
                    : 'Download Library',
                icon: Icons.download_rounded,
                tone: AppActionButtonTone.secondary,
                onPressed: libraryImportRunning ? null : onDownloadLibrary,
              ),
              AppActionButton(
                key: const ValueKey<String>('settings-sync-button'),
                label: manualSyncRunning ? 'Syncing...' : 'Sync',
                icon: Icons.sync_rounded,
                tone: AppActionButtonTone.secondary,
                onPressed: manualSyncRunning ? null : onManualSync,
              ),
              AppActionButton(
                label: 'Logout',
                icon: Icons.logout_rounded,
                tone: AppActionButtonTone.danger,
                onPressed: onLogout,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Icon(icon, size: 20),
        const SizedBox(width: AppSpacing.gapSmall),
        Expanded(
          child: Text(label, style: Theme.of(context).textTheme.titleMedium),
        ),
      ],
    );
  }
}

class _FactRow extends StatelessWidget {
  const _FactRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            width: 118,
            child: Text(label, style: Theme.of(context).textTheme.bodySmall),
          ),
          Expanded(
            child: Text(
              value,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ),
        ],
      ),
    );
  }
}

class _SettingsLink extends StatelessWidget {
  const _SettingsLink({
    required this.label,
    required this.icon,
    required this.onPressed,
  });

  final String label;
  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return AppActionButton(
      label: label,
      icon: icon,
      tone: AppActionButtonTone.secondary,
      onPressed: onPressed,
    );
  }
}

AppStatusTone _toneForAppState(AppStatusLevel level) {
  return switch (level) {
    AppStatusLevel.neutral => AppStatusTone.neutral,
    AppStatusLevel.success => AppStatusTone.success,
    AppStatusLevel.warning => AppStatusTone.warning,
    AppStatusLevel.danger => AppStatusTone.danger,
  };
}

String _formatDateTime(DateTime? value) {
  if (value == null) {
    return 'Never';
  }
  return value.toLocal().toIso8601String().split('.').first;
}
