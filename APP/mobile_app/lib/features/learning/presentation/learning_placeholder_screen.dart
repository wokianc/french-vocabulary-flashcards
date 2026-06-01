import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:french_vocab_mobile/app/app_providers.dart';
import 'package:french_vocab_mobile/app/router.dart';
import 'package:french_vocab_mobile/core/design/design.dart';
import 'package:french_vocab_mobile/features/learning/application/learning_session_controller.dart';

class LearningGroupRouteArgument {
  const LearningGroupRouteArgument({
    required this.groupId,
    required this.groupName,
  });

  final String groupId;
  final String groupName;
}

class LearningPlaceholderScreen extends ConsumerStatefulWidget {
  const LearningPlaceholderScreen({
    required this.group,
    this.committer,
    this.transitionDuration = AppMotion.cardTransition,
    super.key,
  });

  final LearningGroupRouteArgument group;
  final LearningCardStateCommitter? committer;
  final Duration transitionDuration;

  @override
  ConsumerState<LearningPlaceholderScreen> createState() {
    return _LearningPlaceholderScreenState();
  }
}

class _LearningPlaceholderScreenState
    extends ConsumerState<LearningPlaceholderScreen> {
  late LearningSessionController _controller;

  @override
  void initState() {
    super.initState();
    _controller = _createController();
    unawaited(_controller.load());
  }

  @override
  void didUpdateWidget(LearningPlaceholderScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.group.groupId != widget.group.groupId ||
        oldWidget.committer != widget.committer ||
        oldWidget.transitionDuration != widget.transitionDuration) {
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

  LearningSessionController _createController() {
    return LearningSessionController(
      groupRepository: ref.read(groupRepositoryProvider),
      committer:
          widget.committer ?? ref.read(learningCardStateCommitterProvider),
      userId: ref.read(appStateControllerProvider).state.userId,
      groupId: widget.group.groupId,
      transitionDuration: widget.transitionDuration,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.screenHorizontal),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          _LearningHeader(
            groupName: widget.group.groupName,
            onBack: _handleBack,
          ),
          const SizedBox(height: AppSpacing.sectionGap),
          Expanded(
            child: AnimatedBuilder(
              animation: _controller,
              builder: (context, _) {
                return _LearningSessionBody(
                  state: _controller.state,
                  transitionDuration: widget.transitionDuration,
                );
              },
            ),
          ),
          const SizedBox(height: AppSpacing.sectionGap),
          AnimatedBuilder(
            animation: _controller,
            builder: (context, _) {
              final state = _controller.state;
              final selectedValue = state is LearningSessionLoaded
                  ? state.currentCard?.familiarity
                  : null;
              final enabled = state is LearningSessionLoaded &&
                  state.currentCard != null &&
                  !state.isTransitioning;
              return SafeArea(
                top: false,
                left: false,
                right: false,
                child: FamiliarityRatingBar(
                  selectedValue: selectedValue == 0 ? null : selectedValue,
                  enabled: enabled,
                  onSelected: enabled
                      ? (value) {
                          unawaited(_controller.selectFamiliarity(value));
                        }
                      : null,
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  void _handleBack() {
    ref
        .read(appStateControllerProvider)
        .attemptSyncOnLearningExit(widget.group.groupId);
    context.go(AppRoutes.home);
  }
}

class _LearningHeader extends StatelessWidget {
  const _LearningHeader({required this.groupName, required this.onBack});

  final String groupName;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        AppIconButton(
          key: const ValueKey<String>('learning-back-sync'),
          icon: Icons.arrow_back_rounded,
          semanticLabel: 'Back',
          onPressed: onBack,
        ),
        const SizedBox(width: AppSpacing.gapSmall),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                'Learning',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              Text(
                groupName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: AppColors.warmGoldSoft),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _LearningSessionBody extends StatelessWidget {
  const _LearningSessionBody({
    required this.state,
    required this.transitionDuration,
  });

  final LearningSessionState state;
  final Duration transitionDuration;

  @override
  Widget build(BuildContext context) {
    return switch (state) {
      LearningSessionLoading() => const _LearningLoading(),
      LearningSessionEmpty() => const _CenteredLearningMessage(
          title: 'No active cards in this group.',
          body: 'Mastered, removed, deleted, or archived cards stay out.',
        ),
      LearningSessionFailure(:final message) => _CenteredLearningMessage(
          title: 'Learning state could not load.',
          body: message,
        ),
      final LearningSessionLoaded loaded => _CardTransitionStage(
          state: loaded,
          transitionDuration: transitionDuration,
        ),
    };
  }
}

class _CardTransitionStage extends StatelessWidget {
  const _CardTransitionStage({
    required this.state,
    required this.transitionDuration,
  });

  final LearningSessionLoaded state;
  final Duration transitionDuration;

  @override
  Widget build(BuildContext context) {
    if (state.isComplete) {
      return const _CenteredLearningMessage(
        title: 'Round complete.',
        body: 'Return to the group list or start another review later.',
      );
    }

    final currentCard = state.currentCard;
    final outgoingCard = state.outgoingCard;

    return ClipRect(
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          if (outgoingCard != null)
            Positioned.fill(
              child: TweenAnimationBuilder<double>(
                key: ValueKey<String>(
                  'm12-out-${outgoingCard.card.cardKey}-${state.currentIndex}',
                ),
                tween: Tween<double>(begin: 0, end: -1),
                duration: transitionDuration,
                curve: AppMotion.standard,
                builder: (context, offset, child) {
                  return FractionalTranslation(
                    translation: Offset(0, offset),
                    child: child,
                  );
                },
                child: _LearningCard(card: outgoingCard),
              ),
            ),
          if (currentCard != null)
            Positioned.fill(
              child: TweenAnimationBuilder<double>(
                key: ValueKey<String>(
                  'm12-in-${currentCard.card.cardKey}-${outgoingCard?.card.cardKey ?? 'stable'}',
                ),
                tween: Tween<double>(
                  begin: outgoingCard == null ? 0 : 1,
                  end: 0,
                ),
                duration: transitionDuration,
                curve: AppMotion.standard,
                builder: (context, offset, child) {
                  return FractionalTranslation(
                    translation: Offset(0, offset),
                    child: child,
                  );
                },
                child: _LearningCard(card: currentCard),
              ),
            ),
        ],
      ),
    );
  }
}

class _LearningCard extends StatelessWidget {
  const _LearningCard({required this.card});

  final LearningQueueCard card;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.gapSmall),
      child: AppSectionSurface(
        padding: const EdgeInsets.all(AppSpacing.gapLarge),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    card.card.frenchWord,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.frenchWordDark.copyWith(
                      color: AppColors.textPrimaryDark,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                _FamiliarityBadge(value: card.familiarity),
              ],
            ),
            const SizedBox(height: AppSpacing.gapMedium),
            if (card.card.zhTranslation != null)
              Text(
                card.card.zhTranslation!,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.translationDark.copyWith(
                  color: AppColors.textPrimaryDark,
                ),
              ),
            if (card.card.enTranslation != null) ...<Widget>[
              const SizedBox(height: AppSpacing.gapTiny),
              Text(
                card.card.enTranslation!,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.exampleTranslationDark.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            ],
            if (card.card.conceptExplanation != null) ...<Widget>[
              const SizedBox(height: AppSpacing.gapMedium),
              Text(
                card.card.conceptExplanation!,
                maxLines: 5,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.conceptDark.copyWith(
                  color: AppColors.textPrimaryDark,
                ),
              ),
            ],
            const Spacer(),
            Text(
              card.card.cardKey,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textTheme.bodySmall?.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FamiliarityBadge extends StatelessWidget {
  const _FamiliarityBadge({required this.value});

  final int value;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 30, minWidth: 44),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.warmGoldSoft,
        borderRadius: BorderRadius.circular(AppRadii.pill),
      ),
      child: Text(
        '$value/10',
        textAlign: TextAlign.center,
        style: AppTextStyles.smallLabel.copyWith(
          color: AppColors.textPrimaryDark,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _LearningLoading extends StatelessWidget {
  const _LearningLoading();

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

class _CenteredLearningMessage extends StatelessWidget {
  const _CenteredLearningMessage({required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.gapLarge),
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
      ),
    );
  }
}
