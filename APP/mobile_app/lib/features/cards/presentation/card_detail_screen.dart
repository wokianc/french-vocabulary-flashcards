import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:french_vocab_mobile/app/app_providers.dart';
import 'package:french_vocab_mobile/app/router.dart';
import 'package:french_vocab_mobile/core/design/design.dart';
import 'package:french_vocab_mobile/data/models/models.dart' as models;
import 'package:french_vocab_mobile/data/repositories/group_repository.dart';

class CardDetailScreen extends ConsumerStatefulWidget {
  const CardDetailScreen({required this.cardKey, super.key});

  final String cardKey;

  @override
  ConsumerState<CardDetailScreen> createState() => _CardDetailScreenState();
}

class _CardDetailScreenState extends ConsumerState<CardDetailScreen> {
  late Future<GroupRepositorySnapshot> _snapshotFuture;
  bool _saving = false;
  int? _selectedValue;

  @override
  void initState() {
    super.initState();
    _snapshotFuture = _loadSnapshot();
  }

  @override
  void didUpdateWidget(CardDetailScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.cardKey != widget.cardKey) {
      _selectedValue = null;
      _snapshotFuture = _loadSnapshot();
    }
  }

  Future<GroupRepositorySnapshot> _loadSnapshot() {
    final userId = ref.read(appStateControllerProvider).state.userId;
    return ref.read(groupRepositoryProvider).loadSnapshot(userId);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<GroupRepositorySnapshot>(
      future: _snapshotFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const _DetailLoadingState();
        }
        if (snapshot.hasError) {
          return _DetailMessage(
            title: 'Full Card',
            body: 'Could not load this card.',
            actionLabel: 'Back',
            onAction: _close,
          );
        }

        final data = snapshot.data;
        final userId = ref.read(appStateControllerProvider).state.userId;
        final detail = data == null
            ? null
            : _CardDetailData.fromSnapshot(
                snapshot: data,
                userId: userId,
                cardKey: widget.cardKey,
              );
        if (detail == null) {
          return _DetailMessage(
            title: 'Full Card',
            body: widget.cardKey,
            actionLabel: 'Back',
            onAction: _close,
          );
        }

        final repository = ref.read(groupRepositoryProvider);
        final CardFamiliarityUpdater? updater =
            repository is CardFamiliarityUpdater
                ? repository as CardFamiliarityUpdater
                : null;
        final ValueChanged<int>? onRatingSelected;
        if (!_saving && updater != null && !detail.isDeleted) {
          onRatingSelected =
              (value) => unawaited(_setFamiliarity(updater, value));
        } else {
          onRatingSelected = null;
        }
        final selected = _selectedValue ?? detail.familiarity;

        return ListView(
          padding: const EdgeInsets.all(AppSpacing.screenHorizontal),
          children: <Widget>[
            Row(
              children: <Widget>[
                IconButton(
                  tooltip: 'Back',
                  icon: const Icon(Icons.arrow_back_rounded),
                  onPressed: _close,
                ),
                const SizedBox(width: AppSpacing.gapSmall),
                Expanded(
                  child: Text(
                    'Full Card',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.gapMedium),
            AppSectionSurface(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          detail.card.frenchWord,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.frenchWordDark,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.gapSmall),
                      AppStatusPill(
                        label: detail.statusLabel,
                        tone: detail.statusTone,
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.gapSmall),
                  Text(
                    detail.translationText,
                    style: AppTextStyles.translationDark,
                  ),
                  const SizedBox(height: AppSpacing.gapSmall),
                  Text(detail.card.cardKey, style: AppTextStyles.smallLabel),
                  const SizedBox(height: AppSpacing.gapMedium),
                  Text(
                    detail.groupNames,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.conceptDark,
                  ),
                  if (detail.card.conceptExplanation?.isNotEmpty ??
                      false) ...<Widget>[
                    const SizedBox(height: AppSpacing.gapMedium),
                    Text(
                      detail.card.conceptExplanation!,
                      style: AppTextStyles.conceptDark,
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.gapLarge),
            FamiliarityRatingBar(
              selectedValue: selected == 0 ? null : selected,
              enabled: onRatingSelected != null,
              onSelected: onRatingSelected,
            ),
            const SizedBox(height: AppSpacing.gapLarge),
            AppActionButton(
              label: 'Edit card',
              icon: Icons.edit_note_rounded,
              tone: AppActionButtonTone.secondary,
              onPressed: () => context.push(AppRoutes.cardEdit(widget.cardKey)),
            ),
          ],
        );
      },
    );
  }

  Future<void> _setFamiliarity(
    CardFamiliarityUpdater updater,
    int value,
  ) async {
    final userId = ref.read(appStateControllerProvider).state.userId;
    final now = DateTime.now().toUtc();
    setState(() {
      _saving = true;
      _selectedValue = value;
    });
    await updater.setCardFamiliarity(
      userId: userId,
      cardKey: widget.cardKey,
      familiarity: value,
      updatedAt: now,
    );
    if (!mounted) {
      return;
    }
    setState(() {
      _saving = false;
      _snapshotFuture = _loadSnapshot();
    });
    if (value < 10 && context.canPop()) {
      context.pop();
    }
  }

  void _close() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.home);
    }
  }
}

class _DetailLoadingState extends StatelessWidget {
  const _DetailLoadingState();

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

class _DetailMessage extends StatelessWidget {
  const _DetailMessage({
    required this.title,
    required this.body,
    required this.actionLabel,
    required this.onAction,
  });

  final String title;
  final String body;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.screenHorizontal),
      children: <Widget>[
        Text(title, style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: AppSpacing.gapLarge),
        AppSectionSurface(
          backgroundColor: AppColors.deepNavySurface,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(body, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: AppSpacing.gapLarge),
              AppActionButton(
                label: actionLabel,
                icon: Icons.arrow_back_rounded,
                tone: AppActionButtonTone.secondary,
                onPressed: onAction,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

final class _CardDetailData {
  const _CardDetailData({
    required this.card,
    required this.state,
    required this.groups,
  });

  final models.Card card;
  final models.UserCardState? state;
  final List<models.VocabularyGroup> groups;

  int get familiarity => state?.familiarity ?? card.initialFamiliarity;

  String get translationText {
    final translations = [
      if (card.zhTranslation?.isNotEmpty ?? false) card.zhTranslation!,
      if (card.enTranslation?.isNotEmpty ?? false) card.enTranslation!,
    ];
    return translations.isEmpty ? card.frenchWord : translations.join(' · ');
  }

  String get groupNames {
    if (groups.isEmpty) {
      return 'Ungrouped';
    }
    return groups.map((group) => group.name).join(' · ');
  }

  String get statusLabel {
    if (isDeleted) {
      return 'Deleted';
    }
    if (familiarity == 10) {
      return 'Mastered';
    }
    return 'Active';
  }

  AppStatusTone get statusTone {
    if (isDeleted) {
      return AppStatusTone.danger;
    }
    if (familiarity == 10) {
      return AppStatusTone.success;
    }
    return AppStatusTone.neutral;
  }

  bool get isDeleted => state?.isDeletedGlobal ?? false;

  static _CardDetailData? fromSnapshot({
    required GroupRepositorySnapshot snapshot,
    required String userId,
    required String cardKey,
  }) {
    models.Card? card;
    for (final candidate in snapshot.cards) {
      if (candidate.cardKey == cardKey) {
        card = candidate;
        break;
      }
    }
    if (card == null) {
      return null;
    }

    models.UserCardState? state;
    for (final candidate in snapshot.userCardStates) {
      if (candidate.userId == userId && candidate.cardKey == cardKey) {
        state = candidate;
        break;
      }
    }

    final groupsById = {for (final group in snapshot.groups) group.id: group};
    final removedKeys = {
      for (final removal in snapshot.userGroupRemovals)
        if (removal.userId == userId && removal.isRemoved)
          '${removal.groupId}::${removal.cardKey}',
    };
    final groups = <models.VocabularyGroup>[
      for (final membership in snapshot.memberships)
        if (membership.cardKey == cardKey &&
            !removedKeys.contains(
              '${membership.groupId}::${membership.cardKey}',
            ) &&
            groupsById[membership.groupId] != null)
          groupsById[membership.groupId]!,
    ]..sort((left, right) {
        final order = left.sortOrder.compareTo(right.sortOrder);
        if (order != 0) {
          return order;
        }
        return left.name.compareTo(right.name);
      });

    return _CardDetailData(card: card, state: state, groups: groups);
  }
}
