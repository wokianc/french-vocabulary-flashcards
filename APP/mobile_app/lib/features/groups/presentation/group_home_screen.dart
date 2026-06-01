import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:french_vocab_mobile/app/router.dart';
import 'package:french_vocab_mobile/core/design/app_colors.dart';
import 'package:french_vocab_mobile/core/design/app_spacing.dart';
import 'package:french_vocab_mobile/core/design/components/app_icon_button.dart';
import 'package:french_vocab_mobile/data/repositories/group_repository.dart';
import 'package:french_vocab_mobile/features/groups/application/group_list_controller.dart';
import 'package:french_vocab_mobile/features/groups/domain/group_dashboard_item.dart';

class GroupHomeScreen extends StatefulWidget {
  const GroupHomeScreen({
    required this.groupRepository,
    required this.userId,
    super.key,
  });

  final GroupRepository groupRepository;
  final String userId;

  @override
  State<GroupHomeScreen> createState() => _GroupHomeScreenState();
}

class _GroupHomeScreenState extends State<GroupHomeScreen> {
  late GroupListController _controller;

  @override
  void initState() {
    super.initState();
    _controller = _createController();
    unawaited(_controller.load());
  }

  @override
  void didUpdateWidget(GroupHomeScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.groupRepository != widget.groupRepository ||
        oldWidget.userId != widget.userId) {
      _controller.dispose();
      _controller = _createController();
      unawaited(_controller.load());
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  GroupListController _createController() {
    return GroupListController(
      groupRepository: widget.groupRepository,
      userId: widget.userId,
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return switch (_controller.state) {
          GroupListLoading() => const _LoadingDashboard(),
          GroupListEmpty(:final syncStatusText) => _EmptyLibraryDashboard(
              syncStatusText: syncStatusText,
              onSearchPressed: _openSearch,
              onSettingsPressed: _openSettings,
            ),
          GroupListLoaded(:final data) => _LoadedDashboard(
              data: data,
              onGroupPressed: _openLearning,
              onSearchPressed: _openSearch,
              onSettingsPressed: _openSettings,
            ),
          GroupListFailure(:final message) => _FailureDashboard(
              message: message,
              onRetryPressed: () => unawaited(_controller.load()),
            ),
        };
      },
    );
  }

  void _openLearning(GroupDashboardItem group) {
    if (!group.isEnabled) {
      return;
    }
    context.go(AppRoutes.learning(group.id, groupName: group.name));
  }

  void _openSearch() {
    context.go(AppRoutes.search);
  }

  void _openSettings() {
    context.go(AppRoutes.settings);
  }
}

class _LoadedDashboard extends StatelessWidget {
  const _LoadedDashboard({
    required this.data,
    required this.onGroupPressed,
    required this.onSearchPressed,
    required this.onSettingsPressed,
  });

  final HomeDashboardData data;
  final ValueChanged<GroupDashboardItem> onGroupPressed;
  final VoidCallback onSearchPressed;
  final VoidCallback onSettingsPressed;

  @override
  Widget build(BuildContext context) {
    return CustomScrollView(
      slivers: <Widget>[
        SliverToBoxAdapter(
          child: _DashboardHeader(
            title: data.libraryName,
            syncStatusText: data.syncStatusText,
            onSearchPressed: onSearchPressed,
            onSettingsPressed: onSettingsPressed,
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screenHorizontal,
            AppSpacing.sectionGap,
            AppSpacing.screenHorizontal,
            AppSpacing.largeGap,
          ),
          sliver: SliverList.separated(
            itemBuilder: (context, index) {
              final group = data.groups[index];
              return GroupDashboardRow(
                key: ValueKey<String>('group-${group.id}'),
                group: group,
                onPressed: () => onGroupPressed(group),
              );
            },
            separatorBuilder: (context, index) {
              return const SizedBox(height: AppSpacing.sectionGap);
            },
            itemCount: data.groups.length,
          ),
        ),
      ],
    );
  }
}

class GroupDashboardRow extends StatelessWidget {
  const GroupDashboardRow({
    required this.group,
    required this.onPressed,
    super.key,
  });

  final GroupDashboardItem group;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final titleStyle = Theme.of(context).textTheme.titleMedium;
    final bodySmall = Theme.of(context).textTheme.bodySmall;
    final effectiveOpacity = group.isEnabled ? 1.0 : 0.72;

    return Semantics(
      container: true,
      excludeSemantics: true,
      button: group.isEnabled,
      enabled: group.isEnabled,
      label: '${group.name}, ${group.visibleCardCountLabel}, '
          '${group.progressLabel}',
      onTap: group.isEnabled ? onPressed : null,
      child: Opacity(
        opacity: effectiveOpacity,
        child: Material(
          color: AppColors.deepNavySurface,
          borderRadius: BorderRadius.circular(AppSpacing.rowRadius),
          child: InkWell(
            borderRadius: BorderRadius.circular(AppSpacing.rowRadius),
            onTap: group.isEnabled ? onPressed : null,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 82),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                group.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: titleStyle,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                group.isEnabled
                                    ? group.visibleCardCountLabel
                                    : 'No active cards in this group.',
                                style: bodySmall,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        _ProgressPercent(label: group.progressLabel),
                      ],
                    ),
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        minHeight: 4,
                        value: group.progressPercent / 100,
                        backgroundColor: AppColors.navySurfaceLight,
                        color: AppColors.champagneGold,
                      ),
                    ),
                    if (group.hasPendingSync) ...<Widget>[
                      const SizedBox(height: 8),
                      const _StatusPill(label: 'Pending sync'),
                    ],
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

class _DashboardHeader extends StatelessWidget {
  const _DashboardHeader({
    required this.title,
    required this.syncStatusText,
    required this.onSearchPressed,
    required this.onSettingsPressed,
  });

  final String title;
  final String syncStatusText;
  final VoidCallback onSearchPressed;
  final VoidCallback onSettingsPressed;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screenHorizontal,
        AppSpacing.sectionGap,
        AppSpacing.screenHorizontal,
        AppSpacing.sectionGap,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
              ),
              AppIconButton(
                semanticLabel: 'Search',
                icon: Icons.search_rounded,
                onPressed: onSearchPressed,
              ),
              AppIconButton(
                semanticLabel: 'Settings',
                icon: Icons.settings_outlined,
                onPressed: onSettingsPressed,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sectionGap),
          _SyncStatusBar(text: syncStatusText),
        ],
      ),
    );
  }
}

class _SyncStatusBar extends StatelessWidget {
  const _SyncStatusBar({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Sync status: $text',
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: AppColors.navySurfaceLight,
          borderRadius: BorderRadius.circular(AppSpacing.rowRadius),
        ),
        child: Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(
            context,
          ).textTheme.bodySmall?.copyWith(color: AppColors.warmGoldSoft),
        ),
      ),
    );
  }
}

class _ProgressPercent extends StatelessWidget {
  const _ProgressPercent({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      textAlign: TextAlign.right,
      style: Theme.of(context).textTheme.titleMedium?.copyWith(
            color: AppColors.warmGoldSoft,
            fontWeight: FontWeight.w800,
          ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.warmGoldSoft.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: AppColors.warmGoldSoft,
              fontWeight: FontWeight.w600,
            ),
      ),
    );
  }
}

class _LoadingDashboard extends StatelessWidget {
  const _LoadingDashboard();

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Loading vocabulary groups',
      liveRegion: true,
      child: const Center(
        child: SizedBox.square(
          dimension: 32,
          child: CircularProgressIndicator(
            strokeWidth: 3,
            color: AppColors.champagneGold,
          ),
        ),
      ),
    );
  }
}

class _EmptyLibraryDashboard extends StatelessWidget {
  const _EmptyLibraryDashboard({
    required this.syncStatusText,
    required this.onSearchPressed,
    required this.onSettingsPressed,
  });

  final String syncStatusText;
  final VoidCallback onSearchPressed;
  final VoidCallback onSettingsPressed;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        _DashboardHeader(
          title: 'French Vocabulary',
          syncStatusText: syncStatusText,
          onSearchPressed: onSearchPressed,
          onSettingsPressed: onSettingsPressed,
        ),
        const Expanded(
          child: _CenteredMessage(
            title: 'No vocabulary library found.',
            body: 'Connect to your local server to download one.',
          ),
        ),
      ],
    );
  }
}

class _FailureDashboard extends StatelessWidget {
  const _FailureDashboard({
    required this.message,
    required this.onRetryPressed,
  });

  final String message;
  final VoidCallback onRetryPressed;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.screenHorizontal),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              message,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: AppSpacing.largeGap),
            FilledButton(onPressed: onRetryPressed, child: const Text('Retry')),
          ],
        ),
      ),
    );
  }
}

class _CenteredMessage extends StatelessWidget {
  const _CenteredMessage({required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.screenHorizontal),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              title,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Text(
              body,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}
