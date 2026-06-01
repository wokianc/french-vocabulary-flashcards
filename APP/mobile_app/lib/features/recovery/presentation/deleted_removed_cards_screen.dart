import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:french_vocab_mobile/app/app_providers.dart';
import 'package:french_vocab_mobile/app/router.dart';
import 'package:french_vocab_mobile/core/design/design.dart';
import 'package:french_vocab_mobile/data/repositories/group_repository.dart';
import 'package:french_vocab_mobile/features/recovery/application/deleted_removed_recovery_data.dart';
import 'package:french_vocab_mobile/features/recovery/data/card_recovery_actions.dart';

class DeletedRemovedCardsScreen extends ConsumerStatefulWidget {
  const DeletedRemovedCardsScreen({
    required this.groupRepository,
    required this.cardRecoveryActions,
    required this.userId,
    super.key,
  });

  final GroupRepository groupRepository;
  final CardRecoveryActions cardRecoveryActions;
  final String userId;

  @override
  ConsumerState<DeletedRemovedCardsScreen> createState() {
    return _DeletedRemovedCardsScreenState();
  }
}

class _DeletedRemovedCardsScreenState
    extends ConsumerState<DeletedRemovedCardsScreen> {
  late Future<GroupRepositorySnapshot> _snapshotFuture;
  String? _busyRestoreKey;

  @override
  void initState() {
    super.initState();
    _snapshotFuture = _loadSnapshot();
  }

  @override
  void didUpdateWidget(DeletedRemovedCardsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.groupRepository != widget.groupRepository ||
        oldWidget.userId != widget.userId) {
      _snapshotFuture = _loadSnapshot();
    }
  }

  Future<GroupRepositorySnapshot> _loadSnapshot() {
    return widget.groupRepository.loadSnapshot(widget.userId);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<GroupRepositorySnapshot>(
      future: _snapshotFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const _RecoveryLoading();
        }
        if (snapshot.hasError) {
          return _RecoveryFailure(
            onRetry: () => setState(() {
              _snapshotFuture = _loadSnapshot();
            }),
          );
        }

        final data = buildDeletedRemovedRecoveryData(
          snapshot: snapshot.requireData,
          userId: widget.userId,
        );

        return ListView(
          padding: const EdgeInsets.all(AppSpacing.screenHorizontal),
          children: <Widget>[
            Text(
              'Deleted / Removed Cards',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: AppSpacing.gapMedium),
            AppStatusPill(
              label:
                  '${data.globallyDeleted.length} deleted / '
                  '${data.removedFromGroups.length} removed',
              tone: data.isEmpty
                  ? AppStatusTone.success
                  : AppStatusTone.warning,
            ),
            const SizedBox(height: AppSpacing.gapLarge),
            _RecoverySection(
              title: 'Globally deleted cards',
              emptyLabel: 'No globally deleted cards.',
              children: [
                for (final item in data.globallyDeleted)
                  _RecoveryCardRow(
                    item: item,
                    restoreKey: ValueKey<String>(
                      'restore-global-${item.cardKey}',
                    ),
                    isRestoring: _busyRestoreKey == 'global:${item.cardKey}',
                    onRestore: () => _restoreGlobal(item),
                    onOpen: () =>
                        context.push(AppRoutes.cardDetail(item.cardKey)),
                    onEdit: () =>
                        context.push(AppRoutes.cardEdit(item.cardKey)),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.gapLarge),
            _RecoverySection(
              title: 'Removed from group cards',
              emptyLabel: 'No group-removed cards.',
              children: [
                for (final item in data.removedFromGroups)
                  _RecoveryCardRow(
                    item: item,
                    restoreKey: ValueKey<String>(
                      'restore-group-${item.group.id}-${item.cardKey}',
                    ),
                    isRestoring:
                        _busyRestoreKey ==
                        'group:${item.group.id}:${item.cardKey}',
                    onRestore: () => _restoreGroup(item),
                    onOpen: () =>
                        context.push(AppRoutes.cardDetail(item.cardKey)),
                    onEdit: () =>
                        context.push(AppRoutes.cardEdit(item.cardKey)),
                  ),
              ],
            ),
          ],
        );
      },
    );
  }

  Future<void> _restoreGlobal(GloballyDeletedRecoveryItem item) async {
    await _runRestore(
      busyKey: 'global:${item.cardKey}',
      restoredWord: item.card.frenchWord,
      action: () => widget.cardRecoveryActions.saveGlobalDeletion(
        userId: widget.userId,
        cardKey: item.cardKey,
        isDeletedGlobal: false,
      ),
    );
  }

  Future<void> _restoreGroup(GroupRemovedRecoveryItem item) async {
    await _runRestore(
      busyKey: 'group:${item.group.id}:${item.cardKey}',
      restoredWord: item.card.frenchWord,
      action: () => widget.cardRecoveryActions.saveGroupRemoval(
        userId: widget.userId,
        groupId: item.group.id,
        cardKey: item.cardKey,
        isRemoved: false,
      ),
    );
  }

  Future<void> _runRestore({
    required String busyKey,
    required String restoredWord,
    required Future<void> Function() action,
  }) async {
    setState(() => _busyRestoreKey = busyKey);
    try {
      await action();
      if (!mounted) {
        return;
      }
      unawaited(
        ref
            .read(appStateControllerProvider)
            .refreshPendingSyncCount(userId: widget.userId),
      );
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Restored $restoredWord')));
      setState(() {
        _busyRestoreKey = null;
        _snapshotFuture = _loadSnapshot();
      });
    } catch (error, stackTrace) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'french_vocab_mobile.recovery',
        ),
      );
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Restore failed')));
      setState(() => _busyRestoreKey = null);
    }
  }
}

class _RecoverySection extends StatelessWidget {
  const _RecoverySection({
    required this.title,
    required this.emptyLabel,
    required this.children,
  });

  final String title;
  final String emptyLabel;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(title, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: AppSpacing.gapSmall),
        if (children.isEmpty)
          AppSectionSurface(
            backgroundColor: AppColors.deepNavySurface,
            child: Text(
              emptyLabel,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: AppColors.textPrimaryLight,
              ),
            ),
          )
        else
          ..._separated(children),
      ],
    );
  }
}

class _RecoveryCardRow extends StatelessWidget {
  const _RecoveryCardRow({
    required this.item,
    required this.restoreKey,
    required this.isRestoring,
    required this.onRestore,
    required this.onOpen,
    required this.onEdit,
  });

  final RecoveryCardListItem item;
  final Key restoreKey;
  final bool isRestoring;
  final VoidCallback onRestore;
  final VoidCallback onOpen;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final titleStyle = Theme.of(context).textTheme.titleMedium?.copyWith(
      color: AppColors.textPrimaryLight,
      fontWeight: FontWeight.w800,
    );
    final bodyStyle = Theme.of(
      context,
    ).textTheme.bodySmall?.copyWith(color: AppColors.textPrimaryLight);

    return AppSectionSurface(
      backgroundColor: AppColors.deepNavySurface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            item.card.frenchWord,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: titleStyle,
          ),
          const SizedBox(height: AppSpacing.gapSmall),
          Text(
            item.summary,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: bodyStyle,
          ),
          const SizedBox(height: AppSpacing.gapMedium),
          Wrap(
            spacing: AppSpacing.gapSmall,
            runSpacing: AppSpacing.gapSmall,
            children: <Widget>[
              AppStatusPill(
                label: item.statusLabel,
                tone: item.statusLabel == 'deleted'
                    ? AppStatusTone.danger
                    : AppStatusTone.warning,
              ),
              AppStatusPill(label: '${item.familiarity}/10'),
              AppStatusPill(label: item.sourceGroupLabel),
            ],
          ),
          const SizedBox(height: AppSpacing.gapMedium),
          Wrap(
            spacing: AppSpacing.gapSmall,
            runSpacing: AppSpacing.gapSmall,
            children: <Widget>[
              AppActionButton(
                key: restoreKey,
                label: 'Restore',
                icon: Icons.restore_rounded,
                tone: AppActionButtonTone.secondary,
                onPressed: isRestoring ? null : onRestore,
              ),
              AppActionButton(
                label: 'Open',
                icon: Icons.open_in_new_rounded,
                tone: AppActionButtonTone.secondary,
                onPressed: onOpen,
              ),
              AppActionButton(
                label: 'Edit',
                icon: Icons.edit_note_rounded,
                tone: AppActionButtonTone.secondary,
                onPressed: onEdit,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _RecoveryLoading extends StatelessWidget {
  const _RecoveryLoading();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: SizedBox.square(
        dimension: 32,
        child: CircularProgressIndicator(
          strokeWidth: 3,
          color: AppColors.champagneGold,
        ),
      ),
    );
  }
}

class _RecoveryFailure extends StatelessWidget {
  const _RecoveryFailure({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.screenHorizontal),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              'Unable to load recovery list.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: AppSpacing.gapLarge),
            AppActionButton(
              label: 'Retry',
              icon: Icons.refresh_rounded,
              onPressed: onRetry,
            ),
          ],
        ),
      ),
    );
  }
}

List<Widget> _separated(List<Widget> children) {
  return [
    for (var i = 0; i < children.length; i++) ...[
      if (i > 0) const SizedBox(height: AppSpacing.gapSmall),
      children[i],
    ],
  ];
}
