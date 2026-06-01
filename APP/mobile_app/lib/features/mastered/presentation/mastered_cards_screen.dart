import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:french_vocab_mobile/app/app_providers.dart';
import 'package:french_vocab_mobile/app/router.dart';
import 'package:french_vocab_mobile/core/design/design.dart';
import 'package:french_vocab_mobile/data/models/models.dart' as models;
import 'package:french_vocab_mobile/data/repositories/group_repository.dart';

class MasteredCardsScreen extends ConsumerStatefulWidget {
  const MasteredCardsScreen({super.key});

  @override
  ConsumerState<MasteredCardsScreen> createState() {
    return _MasteredCardsScreenState();
  }
}

class _MasteredCardsScreenState extends ConsumerState<MasteredCardsScreen> {
  final TextEditingController _searchController = TextEditingController();
  late Future<GroupRepositorySnapshot> _snapshotFuture;
  String? _selectedGroupId;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _snapshotFuture = _loadSnapshot();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<GroupRepositorySnapshot> _loadSnapshot() {
    final userId = ref.read(appStateControllerProvider).state.userId;
    return ref.read(groupRepositoryProvider).loadSnapshot(userId);
  }

  void _reload() {
    setState(() {
      _snapshotFuture = _loadSnapshot();
    });
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<GroupRepositorySnapshot>(
      future: _snapshotFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const _MasteredLoadingState();
        }
        if (snapshot.hasError) {
          return _MasteredFailureState(
            message: 'Could not load mastered cards.',
            onRetry: _reload,
          );
        }

        final data = snapshot.data;
        if (data == null || data.library == null) {
          return const _MasteredEmptyState(
            title: 'No vocabulary library found.',
            body: 'Connect to your local server to download one.',
          );
        }

        final userId = ref.read(appStateControllerProvider).state.userId;
        final items = _masteredItems(
          snapshot: data,
          userId: userId,
          selectedGroupId: _selectedGroupId,
          query: _query,
        );

        return ListView(
          padding: const EdgeInsets.all(AppSpacing.screenHorizontal),
          children: <Widget>[
            _MasteredHeader(
              count: items.length,
              syncStatusText: data.syncStatusText,
            ),
            const SizedBox(height: AppSpacing.gapMedium),
            TextField(
              key: const ValueKey<String>('mastered-search'),
              controller: _searchController,
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search_rounded),
                hintText: 'Search French, Chinese, English, card_key',
              ),
              textInputAction: TextInputAction.search,
              onChanged: (value) {
                setState(() => _query = value);
              },
            ),
            const SizedBox(height: AppSpacing.gapMedium),
            _GroupFilterBar(
              groups: data.groups,
              selectedGroupId: _selectedGroupId,
              onSelected: (groupId) {
                setState(() => _selectedGroupId = groupId);
              },
            ),
            const SizedBox(height: AppSpacing.gapLarge),
            if (items.isEmpty)
              const _MasteredEmptyState(
                title: 'No mastered cards.',
                body: 'Cards rated 10 will appear here.',
              )
            else
              for (final item in items) ...<Widget>[
                _MasteredCardRow(
                  item: item,
                  onOpen: () => unawaited(_openCard(item.card.cardKey)),
                ),
                const SizedBox(height: AppSpacing.gapSmall),
              ],
          ],
        );
      },
    );
  }

  Future<void> _openCard(String cardKey) async {
    await context.push(AppRoutes.cardDetail(cardKey));
    if (mounted) {
      _reload();
    }
  }
}

class _MasteredHeader extends StatelessWidget {
  const _MasteredHeader({required this.count, required this.syncStatusText});

  final int count;
  final String syncStatusText;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                'Mastered Cards',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
            ),
            AppStatusPill(
              label: '$count mastered',
              tone: AppStatusTone.success,
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.gapSmall),
        Text(
          syncStatusText,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(
            context,
          ).textTheme.bodySmall?.copyWith(color: AppColors.warmGoldSoft),
        ),
      ],
    );
  }
}

class _GroupFilterBar extends StatelessWidget {
  const _GroupFilterBar({
    required this.groups,
    required this.selectedGroupId,
    required this.onSelected,
  });

  final List<models.VocabularyGroup> groups;
  final String? selectedGroupId;
  final ValueChanged<String?> onSelected;

  @override
  Widget build(BuildContext context) {
    final sortedGroups = [...groups]..sort((left, right) {
        final order = left.sortOrder.compareTo(right.sortOrder);
        if (order != 0) {
          return order;
        }
        return left.name.compareTo(right.name);
      });

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: <Widget>[
          _FilterChipButton(
            label: 'All groups',
            selected: selectedGroupId == null,
            onSelected: () => onSelected(null),
          ),
          for (final group in sortedGroups) ...<Widget>[
            const SizedBox(width: AppSpacing.gapSmall),
            _FilterChipButton(
              label: group.name,
              selected: selectedGroupId == group.id,
              onSelected: () => onSelected(group.id),
            ),
          ],
        ],
      ),
    );
  }
}

class _FilterChipButton extends StatelessWidget {
  const _FilterChipButton({
    required this.label,
    required this.selected,
    required this.onSelected,
  });

  final String label;
  final bool selected;
  final VoidCallback onSelected;

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onSelected(),
      selectedColor: AppColors.champagneGold,
      backgroundColor: AppColors.navySurfaceLight,
      labelStyle: TextStyle(
        color: selected ? AppColors.appBackgroundNavy : AppColors.warmGoldSoft,
        fontWeight: FontWeight.w700,
        letterSpacing: 0,
      ),
      side: BorderSide.none,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadii.pill),
      ),
    );
  }
}

class _MasteredCardRow extends StatelessWidget {
  const _MasteredCardRow({required this.item, required this.onOpen});

  final _MasteredCardItem item;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final translations = [
      if (item.card.zhTranslation?.isNotEmpty ?? false)
        item.card.zhTranslation!,
      if (item.card.enTranslation?.isNotEmpty ?? false)
        item.card.enTranslation!,
    ].join(' · ');
    final groupNames = item.groups.isEmpty
        ? 'Ungrouped'
        : item.groups.map((group) => group.name).join(' · ');

    return Semantics(
      button: true,
      label: '${item.card.frenchWord}, mastered',
      child: AppSectionSurface(
        backgroundColor: AppColors.deepNavySurface,
        padding: const EdgeInsets.all(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadii.large),
          onTap: onOpen,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(
                    child: Text(
                      item.card.frenchWord,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            color: AppColors.textPrimaryLight,
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.gapSmall),
                  const AppStatusPill(
                    label: 'Mastered',
                    tone: AppStatusTone.success,
                  ),
                ],
              ),
              if (translations.isNotEmpty) ...<Widget>[
                const SizedBox(height: 4),
                Text(
                  translations,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ],
              const SizedBox(height: AppSpacing.gapSmall),
              Text(
                groupNames,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: AppSpacing.gapSmall),
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      'Last studied: ${_formatDate(item.lastStudiedAt)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                  AppActionButton(
                    label: 'Open full card',
                    icon: Icons.open_in_new_rounded,
                    tone: AppActionButtonTone.secondary,
                    onPressed: onOpen,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MasteredLoadingState extends StatelessWidget {
  const _MasteredLoadingState();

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

class _MasteredFailureState extends StatelessWidget {
  const _MasteredFailureState({required this.message, required this.onRetry});

  final String message;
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
              message,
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

class _MasteredEmptyState extends StatelessWidget {
  const _MasteredEmptyState({required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.gapLarge),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            title,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: AppSpacing.gapSmall),
          Text(
            body,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

final class _MasteredCardItem {
  const _MasteredCardItem({
    required this.card,
    required this.state,
    required this.groups,
  });

  final models.Card card;
  final models.UserCardState state;
  final List<models.VocabularyGroup> groups;

  DateTime get lastStudiedAt => state.lastStudiedAt ?? state.updatedAt;
}

List<_MasteredCardItem> _masteredItems({
  required GroupRepositorySnapshot snapshot,
  required String userId,
  required String? selectedGroupId,
  required String query,
}) {
  final cardsByKey = {for (final card in snapshot.cards) card.cardKey: card};
  final groupsById = {for (final group in snapshot.groups) group.id: group};
  final removedKeys = {
    for (final removal in snapshot.userGroupRemovals)
      if (removal.userId == userId && removal.isRemoved)
        _groupCardKey(removal.groupId, removal.cardKey),
  };
  final membershipsByCard = <String, List<models.CardGroupMembership>>{};
  for (final membership in snapshot.memberships) {
    if (removedKeys.contains(
      _groupCardKey(membership.groupId, membership.cardKey),
    )) {
      continue;
    }
    membershipsByCard
        .putIfAbsent(membership.cardKey, () => <models.CardGroupMembership>[])
        .add(membership);
  }

  final normalizedQuery = query.trim().toLowerCase();
  final items = <_MasteredCardItem>[];
  for (final state in snapshot.userCardStates) {
    if (state.userId != userId ||
        state.familiarity != 10 ||
        state.isDeletedGlobal) {
      continue;
    }
    final card = cardsByKey[state.cardKey];
    if (card == null || card.archived || !card.isSupportedWordType) {
      continue;
    }
    final memberships = membershipsByCard[state.cardKey] ?? const [];
    if (selectedGroupId != null &&
        !memberships.any(
          (membership) => membership.groupId == selectedGroupId,
        )) {
      continue;
    }
    final groups = <models.VocabularyGroup>[
      for (final membership in memberships)
        if (groupsById[membership.groupId] != null)
          groupsById[membership.groupId]!,
    ]..sort((left, right) {
        final order = left.sortOrder.compareTo(right.sortOrder);
        if (order != 0) {
          return order;
        }
        return left.name.compareTo(right.name);
      });
    final item = _MasteredCardItem(card: card, state: state, groups: groups);
    if (normalizedQuery.isEmpty || _matchesQuery(item, normalizedQuery)) {
      items.add(item);
    }
  }

  items.sort((left, right) {
    final dateOrder = right.lastStudiedAt.compareTo(left.lastStudiedAt);
    if (dateOrder != 0) {
      return dateOrder;
    }
    return left.card.frenchWord.compareTo(right.card.frenchWord);
  });
  return items;
}

bool _matchesQuery(_MasteredCardItem item, String query) {
  final haystack = <String>[
    item.card.cardKey,
    item.card.frenchWord,
    item.card.zhTranslation ?? '',
    item.card.enTranslation ?? '',
    ...item.groups.map((group) => group.name),
  ].join(' ').toLowerCase();
  return haystack.contains(query);
}

String _groupCardKey(String groupId, String cardKey) {
  return '$groupId::$cardKey';
}

String _formatDate(DateTime value) {
  final utc = value.toUtc();
  final year = utc.year.toString().padLeft(4, '0');
  final month = utc.month.toString().padLeft(2, '0');
  final day = utc.day.toString().padLeft(2, '0');
  return '$year-$month-$day';
}
