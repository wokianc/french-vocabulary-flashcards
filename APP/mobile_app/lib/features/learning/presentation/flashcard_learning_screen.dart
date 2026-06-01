import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:french_vocab_mobile/app/app_providers.dart';
import 'package:french_vocab_mobile/app/router.dart';
import 'package:french_vocab_mobile/core/design/design.dart';
import 'package:french_vocab_mobile/data/models/models.dart' as models;
import 'package:french_vocab_mobile/data/repositories/group_repository.dart';
import 'package:french_vocab_mobile/data/repositories/settings_repository.dart'
    as settings;
import 'package:french_vocab_mobile/features/learning/data/group_flashcard_content_repository.dart';
import 'package:french_vocab_mobile/features/learning/domain/flashcard_content.dart';
import 'package:french_vocab_mobile/features/learning/presentation/previous_card_recovery_gesture.dart';
import 'package:french_vocab_mobile/features/recovery/data/card_recovery_actions.dart';
import 'package:french_vocab_mobile/features/sync/sync.dart';

class LearningGroupRouteArgument {
  const LearningGroupRouteArgument({
    required this.groupId,
    required this.groupName,
  });

  final String groupId;
  final String groupName;
}

class FlashcardLearningScreen extends ConsumerStatefulWidget {
  const FlashcardLearningScreen({
    required this.group,
    this.repository,
    this.groupRepository,
    this.cardRecoveryActions,
    this.userId,
    super.key,
  });

  final LearningGroupRouteArgument group;
  final FlashcardContentRepository? repository;
  final GroupRepository? groupRepository;
  final CardRecoveryActions? cardRecoveryActions;
  final String? userId;

  @override
  ConsumerState<FlashcardLearningScreen> createState() {
    return _FlashcardLearningScreenState();
  }
}

class _FlashcardLearningScreenState
    extends ConsumerState<FlashcardLearningScreen> {
  late Future<void> _contentsFuture;
  late final PageController _pageController;
  final Map<String, int> _familiarityByCardKey = <String, int>{};
  final Map<String, Map<String, bool>> _visibilityByCardKey =
      <String, Map<String, bool>>{};
  final Map<String, int> _imageIndexByCardKey = <String, int>{};
  final Set<String> _surfaceLoadedCardKeys = <String>{};
  final Set<String> _firstPageDeferredLoadedCardKeys = <String>{};
  final Set<String> _pageTwoLoadedCardKeys = <String>{};
  List<FlashcardContent> _contents = const <FlashcardContent>[];
  ProgressiveFlashcardContentRepository? _progressiveRepository;
  int _loadGeneration = 0;
  int _currentIndex = 0;
  int? _previousIndex;
  int? _returnIndexAfterRecovery;
  bool _isRecoveringPrevious = false;
  bool _nounBubbleVisible = false;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
    _contentsFuture = _loadContents();
  }

  @override
  void didUpdateWidget(FlashcardLearningScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.group.groupId != widget.group.groupId ||
        oldWidget.group.groupName != widget.group.groupName ||
        oldWidget.repository != widget.repository ||
        oldWidget.groupRepository != widget.groupRepository ||
        oldWidget.userId != widget.userId) {
      _familiarityByCardKey.clear();
      _visibilityByCardKey.clear();
      _imageIndexByCardKey.clear();
      _surfaceLoadedCardKeys.clear();
      _firstPageDeferredLoadedCardKeys.clear();
      _pageTwoLoadedCardKeys.clear();
      _contents = const <FlashcardContent>[];
      _loadGeneration += 1;
      _currentIndex = 0;
      _previousIndex = null;
      _returnIndexAfterRecovery = null;
      _isRecoveringPrevious = false;
      _nounBubbleVisible = false;
      _contentsFuture = _loadContents();
    }
  }

  Future<void> _loadContents() async {
    final userId =
        widget.userId ?? ref.read(appStateControllerProvider).state.userId;
    final GroupRepository groupRepository =
        widget.groupRepository ?? ref.read(groupRepositoryProvider);
    final repository = widget.repository ??
        GroupFlashcardContentRepository(
          groupRepository: groupRepository,
          userId: userId,
          cardRepository: ref.read(cardRepositoryProvider),
        );
    final generation = _loadGeneration;
    final progressiveRepository =
        repository is ProgressiveFlashcardContentRepository ? repository : null;
    _progressiveRepository = progressiveRepository;
    var contents = await repository.cardsForGroup(
      groupId: widget.group.groupId,
      groupName: widget.group.groupName,
    );
    if (!_isActiveGeneration(generation)) {
      return;
    }
    if (progressiveRepository != null) {
      contents = await _loadFirstPageSurfaceWindow(
        repository: progressiveRepository,
        contents: contents,
        currentIndex: _currentIndex,
        generation: generation,
        updateState: false,
      );
    }
    _contents = contents;
    if (progressiveRepository != null) {
      _scheduleProgressiveLoads();
    }
  }

  @override
  void dispose() {
    _loadGeneration += 1;
    _releaseAllLoadedContent();
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final userSettings = ref.watch(userSettingsControllerProvider).state;
    final GroupRepository groupRepository =
        widget.groupRepository ?? ref.watch(groupRepositoryProvider);
    final CardRecoveryActions cardRecoveryActions =
        widget.cardRecoveryActions ?? ref.watch(cardRecoveryActionsProvider);
    final String userId =
        widget.userId ?? ref.watch(appStateControllerProvider).state.userId;

    return FutureBuilder<void>(
      future: _contentsFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const _LearningLoadingState();
        }
        if (snapshot.hasError) {
          return _LearningMessageState(
            title: 'Unable to load this card.',
            body: snapshot.error.toString(),
            onBackPressed: _handleBack,
          );
        }
        final contents = _contents;
        if (contents.isEmpty) {
          return _LearningMessageState(
            title: 'No active card in this group.',
            body: widget.group.groupName,
            onBackPressed: _handleBack,
          );
        }

        final currentIndex = _currentIndex.clamp(0, contents.length - 1);
        if (currentIndex != _currentIndex) {
          _currentIndex = currentIndex;
        }
        final content = contents[currentIndex];
        final previousContent =
            _canRecoverPrevious(contents) ? contents[_previousIndex!] : null;

        return _LoadedFlashcardLayout(
          content: content,
          previousContent: previousContent,
          groupId: widget.group.groupId,
          groupRepository: groupRepository,
          cardRecoveryActions: cardRecoveryActions,
          userId: userId,
          pageController: _pageController,
          translationMode: _effectiveTranslationMode(
            content,
            _flashcardTranslationMode(
              userSettings.effectiveTranslationMode(widget.group.groupId),
            ),
          ),
          hapticsEnabled: userSettings.hapticsEnabled,
          selectedFamiliarity: _selectedFamiliarityFor(content),
          isVisible: (elementKey) => _isVisible(content, elementKey),
          onToggleVisibility: (elementKey) =>
              _toggleVisibility(content, elementKey),
          currentImageIndex: _imageIndexFor(content),
          onImageSwipe: (verticalDelta) =>
              _handleImageSwipe(content, verticalDelta),
          onImageSelected: (imageIndex) =>
              _handleImageSelected(content, imageIndex),
          nounBubbleVisible: _nounBubbleVisible,
          onOpenNounBubble: _openNounBubble,
          onCloseNounBubble: _closeNounBubble,
          onFamiliaritySelected: (value) =>
              _handleFamiliaritySelected(contents, value),
          onRecoverPrevious: () => _recoverPrevious(contents),
          onEditCard: () => _handleEditCard(content),
          onBackPressed: _handleBack,
          onUserStateChanged: () => _refreshPendingSyncCount(userId),
        );
      },
    );
  }

  bool _isActiveGeneration(int generation) {
    return mounted && generation == _loadGeneration;
  }

  void _scheduleProgressiveLoads() {
    final repository = _progressiveRepository;
    if (repository == null || _contents.isEmpty) {
      return;
    }
    final generation = _loadGeneration;
    unawaited(
      _loadFirstPageSurfaceWindow(
        repository: repository,
        contents: _contents,
        currentIndex: _currentIndex,
        generation: generation,
        updateState: true,
      ).then((contents) async {
        if (!_isActiveGeneration(generation)) {
          return;
        }
        await _loadCurrentDeferredContent(
          repository: repository,
          contents: contents,
          currentIndex: _currentIndex,
          generation: generation,
        );
      }),
    );
  }

  Future<List<FlashcardContent>> _loadFirstPageSurfaceWindow({
    required ProgressiveFlashcardContentRepository repository,
    required List<FlashcardContent> contents,
    required int currentIndex,
    required int generation,
    required bool updateState,
  }) async {
    var nextContents = List<FlashcardContent>.of(contents);
    if (nextContents.isEmpty) {
      return nextContents;
    }
    final startIndex = currentIndex.clamp(0, nextContents.length - 1).toInt();
    final endIndex = (startIndex + 3).clamp(0, nextContents.length).toInt();
    for (var index = startIndex; index < endIndex; index += 1) {
      final content = nextContents[index];
      if (_surfaceLoadedCardKeys.contains(content.cardKey)) {
        continue;
      }
      final loaded = await repository.loadFirstPageSurface(content: content);
      if (!_isActiveGeneration(generation)) {
        return nextContents;
      }
      _surfaceLoadedCardKeys.add(loaded.cardKey);
      nextContents = _replaceContentAt(nextContents, index, loaded);
      await _precacheFirstVisibleImage(loaded);
      if (updateState && _isActiveGeneration(generation)) {
        setState(() {
          _contents = List<FlashcardContent>.unmodifiable(nextContents);
        });
      }
    }
    return List<FlashcardContent>.unmodifiable(nextContents);
  }

  Future<void> _loadCurrentDeferredContent({
    required ProgressiveFlashcardContentRepository repository,
    required List<FlashcardContent> contents,
    required int currentIndex,
    required int generation,
  }) async {
    if (contents.isEmpty ||
        currentIndex < 0 ||
        currentIndex >= contents.length) {
      return;
    }
    final content = _contents[currentIndex];
    var nextContent = content;
    if (!_firstPageDeferredLoadedCardKeys.contains(content.cardKey)) {
      nextContent = await repository.loadCurrentFirstPageDeferred(
        content: nextContent,
      );
      if (!_isActiveGeneration(generation)) {
        return;
      }
      _firstPageDeferredLoadedCardKeys.add(nextContent.cardKey);
      _replaceContentInState(currentIndex, nextContent);
      await _precacheFirstVisibleImage(nextContent);
    }
    if (!_pageTwoLoadedCardKeys.contains(nextContent.cardKey)) {
      final pageContent = await repository.loadPageContent(
        content: nextContent,
        pageIndex: 2,
      );
      if (!_isActiveGeneration(generation)) {
        return;
      }
      _pageTwoLoadedCardKeys.add(pageContent.cardKey);
      _replaceContentInState(currentIndex, pageContent);
    }
  }

  Future<void> _precacheFirstVisibleImage(FlashcardContent content) async {
    if (!mounted || content.images.isEmpty) {
      return;
    }
    final imageIndex = _imageIndexFor(content);
    final localPath = content.images[imageIndex].localPath;
    if (localPath == null || localPath.trim().isEmpty) {
      return;
    }
    await precacheImage(
      FileImage(File(localPath)),
      context,
      onError: (_, __) {},
    );
  }

  void _replaceContentInState(int index, FlashcardContent content) {
    if (!mounted || index < 0 || index >= _contents.length) {
      return;
    }
    setState(() {
      _contents = List<FlashcardContent>.unmodifiable(
        _replaceContentAt(_contents, index, content),
      );
    });
  }

  List<FlashcardContent> _replaceContentAt(
    List<FlashcardContent> contents,
    int index,
    FlashcardContent content,
  ) {
    return <FlashcardContent>[
      for (var itemIndex = 0; itemIndex < contents.length; itemIndex += 1)
        if (itemIndex == index) content else contents[itemIndex],
    ];
  }

  void _releaseAllLoadedContent() {
    _contents = <FlashcardContent>[
      for (final content in _contents) content.releaseLoadedContent(),
    ];
    _surfaceLoadedCardKeys.clear();
    _firstPageDeferredLoadedCardKeys.clear();
    _pageTwoLoadedCardKeys.clear();
  }

  void _releaseContentAt(int? index) {
    if (index == null || index < 0 || index >= _contents.length) {
      return;
    }
    final content = _contents[index].releaseLoadedContent();
    _contents = List<FlashcardContent>.unmodifiable(
      _replaceContentAt(_contents, index, content),
    );
    _surfaceLoadedCardKeys.remove(content.cardKey);
    _firstPageDeferredLoadedCardKeys.remove(content.cardKey);
    _pageTwoLoadedCardKeys.remove(content.cardKey);
  }

  void _retainFirstPageSurfaceAt(int index) {
    if (index < 0 || index >= _contents.length) {
      return;
    }
    final content = _contents[index].retainFirstPageSurfaceOnly(
      currentImageIndex: _imageIndexFor(_contents[index]),
    );
    _contents = List<FlashcardContent>.unmodifiable(
      _replaceContentAt(_contents, index, content),
    );
    _surfaceLoadedCardKeys.add(content.cardKey);
    _firstPageDeferredLoadedCardKeys.remove(content.cardKey);
    _pageTwoLoadedCardKeys.remove(content.cardKey);
  }

  int? _selectedFamiliarityFor(FlashcardContent content) {
    return _familiarityByCardKey[content.cardKey] ??
        _selectedFamiliarityFrom(content.initialFamiliarity);
  }

  bool _isVisible(FlashcardContent content, String elementKey) {
    models.ElementKeys.requireAccepted(elementKey);
    return _visibilityByCardKey[content.cardKey]?[elementKey] ?? true;
  }

  void _toggleVisibility(FlashcardContent content, String elementKey) {
    models.ElementKeys.requireAccepted(elementKey);
    setState(() {
      final states = _visibilityByCardKey.putIfAbsent(
        content.cardKey,
        () => <String, bool>{},
      );
      states[elementKey] = !(states[elementKey] ?? true);
    });
  }

  int _imageIndexFor(FlashcardContent content) {
    final imageCount = content.images.take(4).length;
    if (imageCount == 0) {
      return 0;
    }
    return (_imageIndexByCardKey[content.cardKey] ?? 0).clamp(
      0,
      imageCount - 1,
    );
  }

  void _handleImageSwipe(FlashcardContent content, double verticalDelta) {
    const threshold = 32;
    if (verticalDelta.abs() < threshold) {
      return;
    }
    final imageCount = content.images.take(4).length;
    if (imageCount < 2) {
      return;
    }
    final current = _imageIndexFor(content);
    final next = (verticalDelta < 0 ? current + 1 : current - 1).clamp(
      0,
      imageCount - 1,
    );
    if (next == current) {
      return;
    }
    setState(() {
      _imageIndexByCardKey[content.cardKey] = next;
    });
  }

  void _handleImageSelected(FlashcardContent content, int imageIndex) {
    final imageCount = content.images.take(4).length;
    if (imageCount < 2) {
      return;
    }
    final next = imageIndex.clamp(0, imageCount - 1);
    if (next == _imageIndexFor(content)) {
      return;
    }
    setState(() {
      _imageIndexByCardKey[content.cardKey] = next;
    });
  }

  bool _canRecoverPrevious(List<FlashcardContent> contents) {
    return !_isRecoveringPrevious &&
        _previousIndex != null &&
        _previousIndex! >= 0 &&
        _previousIndex! < contents.length;
  }

  void _recoverPrevious(List<FlashcardContent> contents) {
    if (!_canRecoverPrevious(contents)) {
      return;
    }
    setState(() {
      _returnIndexAfterRecovery = _currentIndex;
      _currentIndex = _previousIndex!;
      _isRecoveringPrevious = true;
      _nounBubbleVisible = false;
    });
    _resetToFirstPage();
    _scheduleProgressiveLoads();
  }

  void _handleFamiliaritySelected(List<FlashcardContent> contents, int value) {
    final scoredIndex = _currentIndex.clamp(0, contents.length - 1).toInt();
    final oldPreviousIndex = _previousIndex;
    final content = contents[scoredIndex];
    final userId =
        widget.userId ?? ref.read(appStateControllerProvider).state.userId;
    final GroupRepository groupRepository =
        widget.groupRepository ?? ref.read(groupRepositoryProvider);
    setState(() {
      _familiarityByCardKey[content.cardKey] = value;
      _nounBubbleVisible = false;
      if (_isRecoveringPrevious) {
        _releaseContentAt(scoredIndex);
        _currentIndex = _returnIndexAfterRecovery ?? _currentIndex;
        _previousIndex = null;
        _returnIndexAfterRecovery = null;
        _isRecoveringPrevious = false;
        return;
      }

      final nextIndex = _currentIndex + 1;
      if (nextIndex < contents.length) {
        _releaseContentAt(oldPreviousIndex);
        _retainFirstPageSurfaceAt(scoredIndex);
        _previousIndex = _currentIndex;
        _currentIndex = nextIndex;
      } else {
        _releaseContentAt(oldPreviousIndex);
        _releaseContentAt(scoredIndex);
        _previousIndex = null;
      }
    });
    final familiarityUpdater = groupRepository is CardFamiliarityUpdater
        ? groupRepository as CardFamiliarityUpdater
        : null;
    if (familiarityUpdater != null) {
      unawaited(
        familiarityUpdater
            .setCardFamiliarity(
          userId: userId,
          cardKey: content.cardKey,
          familiarity: value,
        )
            .whenComplete(() {
          if (!mounted) {
            return;
          }
          unawaited(_refreshPendingSyncCount(userId));
        }),
      );
    }
    _resetToFirstPage();
    _scheduleProgressiveLoads();
  }

  void _openNounBubble() {
    if (_nounBubbleVisible) {
      return;
    }
    setState(() {
      _nounBubbleVisible = true;
    });
  }

  void _closeNounBubble() {
    if (!_nounBubbleVisible) {
      return;
    }
    setState(() {
      _nounBubbleVisible = false;
    });
  }

  void _resetToFirstPage() {
    if (!_pageController.hasClients) {
      return;
    }
    _pageController.jumpToPage(0);
  }

  void _handleEditCard(FlashcardContent content) {
    unawaited(context.push(AppRoutes.cardEdit(content.cardKey)));
  }

  void _handleBack() {
    setState(_releaseAllLoadedContent);
    final appStateController = ref.read(appStateControllerProvider);
    appStateController.attemptSyncOnLearningExit(widget.group.groupId);
    final syncCoordinator = ref.read(mobileSyncCoordinatorProvider);
    if (syncCoordinator != null) {
      unawaited(
        syncCoordinator.sync(SyncTrigger.learningSessionExit).whenComplete(() {
          unawaited(appStateController.refreshPendingSyncCount());
        }),
      );
    }
    context.go(AppRoutes.home);
  }

  Future<void> _refreshPendingSyncCount(String userId) {
    return ref
        .read(appStateControllerProvider)
        .refreshPendingSyncCount(userId: userId);
  }
}

class _LoadedFlashcardLayout extends StatelessWidget {
  const _LoadedFlashcardLayout({
    required this.content,
    required this.previousContent,
    required this.groupId,
    required this.groupRepository,
    required this.cardRecoveryActions,
    required this.userId,
    required this.pageController,
    required this.translationMode,
    required this.hapticsEnabled,
    required this.selectedFamiliarity,
    required this.isVisible,
    required this.onToggleVisibility,
    required this.currentImageIndex,
    required this.onImageSwipe,
    required this.onImageSelected,
    required this.nounBubbleVisible,
    required this.onOpenNounBubble,
    required this.onCloseNounBubble,
    required this.onFamiliaritySelected,
    required this.onRecoverPrevious,
    required this.onEditCard,
    required this.onBackPressed,
    required this.onUserStateChanged,
  });

  final FlashcardContent content;
  final FlashcardContent? previousContent;
  final String groupId;
  final GroupRepository groupRepository;
  final CardRecoveryActions cardRecoveryActions;
  final String userId;
  final PageController pageController;
  final TranslationDisplayMode translationMode;
  final bool hapticsEnabled;
  final int? selectedFamiliarity;
  final bool Function(String elementKey) isVisible;
  final ValueChanged<String> onToggleVisibility;
  final int currentImageIndex;
  final ValueChanged<double> onImageSwipe;
  final ValueChanged<int> onImageSelected;
  final bool nounBubbleVisible;
  final VoidCallback onOpenNounBubble;
  final VoidCallback onCloseNounBubble;
  final ValueChanged<int> onFamiliaritySelected;
  final VoidCallback onRecoverPrevious;
  final VoidCallback onEditCard;
  final VoidCallback onBackPressed;
  final VoidCallback onUserStateChanged;

  @override
  Widget build(BuildContext context) {
    final palette = _FlashcardPalette.fromGender(content.gender);

    return Stack(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screenHorizontal,
            AppSpacing.gapSmall,
            AppSpacing.screenHorizontal,
            AppSpacing.gapSmall,
          ),
          child: Column(
            children: <Widget>[
              Expanded(
                child: _HorizontalPageGestureArea(
                  key: const ValueKey<String>('learning-main-area'),
                  pageController: pageController,
                  child: PageView(
                    key: const ValueKey<String>('m10-main-page-view'),
                    controller: pageController,
                    physics: const NeverScrollableScrollPhysics(),
                    children: <Widget>[
                      _FirstFlashcardPage(
                        key: const ValueKey<String>('first-page'),
                        content: content,
                        previousContent: previousContent,
                        translationMode: translationMode,
                        hapticsEnabled: hapticsEnabled,
                        palette: palette,
                        isVisible: isVisible,
                        onToggleVisibility: onToggleVisibility,
                        currentImageIndex: currentImageIndex,
                        onImageSwipe: onImageSwipe,
                        onImageSelected: onImageSelected,
                        onOpenNounBubble: onOpenNounBubble,
                        onRecoverPrevious: onRecoverPrevious,
                        onBackPressed: onBackPressed,
                      ),
                      _SecondFlashcardPage(
                        key: const ValueKey<String>('second-page'),
                        content: content,
                        previousContent: previousContent,
                        translationMode: translationMode,
                        hapticsEnabled: hapticsEnabled,
                        palette: palette,
                        isVisible: isVisible,
                        onToggleVisibility: onToggleVisibility,
                        onOpenNounBubble: onOpenNounBubble,
                        onRecoverPrevious: onRecoverPrevious,
                        onBackPressed: onBackPressed,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.sectionGap),
              FamiliarityRatingBar(
                key: const ValueKey<String>('m10-familiarity-bar'),
                selectedValue: selectedFamiliarity,
                hapticsEnabled: hapticsEnabled,
                surfaceColor: palette.familiaritySurface,
                buttonColor: palette.familiarityButton,
                borderColor: palette.familiarityBorder,
                foregroundColor: Colors.white,
                selectedForegroundColor: AppColors.appBackgroundNavy,
                selectedBackgroundColor: palette.gold,
                onSelected: onFamiliaritySelected,
              ),
            ],
          ),
        ),
        if (nounBubbleVisible)
          _NounFormsOverlay(content: content, onClose: onCloseNounBubble),
        Positioned(
          top: AppSpacing.gapSmall + AppSpacing.gapMedium,
          right: AppSpacing.screenHorizontal,
          child: _LearningEditMenuButton(
            groupId: groupId,
            cardKey: content.cardKey,
            palette: palette,
            groupRepository: groupRepository,
            cardRecoveryActions: cardRecoveryActions,
            userId: userId,
            onEditCard: onEditCard,
            onUserStateChanged: onUserStateChanged,
          ),
        ),
      ],
    );
  }
}

enum _LearningCardAction { edit, removeFromGroup, deleteGlobally, cancel }

class _LearningEditMenuButton extends StatefulWidget {
  const _LearningEditMenuButton({
    required this.groupId,
    required this.cardKey,
    required this.palette,
    required this.groupRepository,
    required this.cardRecoveryActions,
    required this.userId,
    required this.onEditCard,
    required this.onUserStateChanged,
  });

  final String groupId;
  final String cardKey;
  final _FlashcardPalette palette;
  final GroupRepository groupRepository;
  final CardRecoveryActions cardRecoveryActions;
  final String userId;
  final VoidCallback onEditCard;
  final VoidCallback onUserStateChanged;

  @override
  State<_LearningEditMenuButton> createState() {
    return _LearningEditMenuButtonState();
  }
}

class _LearningEditMenuButtonState extends State<_LearningEditMenuButton> {
  bool _isBusy = false;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<_LearningCardAction>(
      key: const ValueKey<String>('learning-edit-menu'),
      tooltip: 'Edit card',
      enabled: !_isBusy,
      icon: Icon(
        Icons.edit_outlined,
        color: _isBusy ? widget.palette.accentMuted : widget.palette.gold,
      ),
      onSelected: _handleAction,
      itemBuilder: (context) {
        return const <PopupMenuEntry<_LearningCardAction>>[
          PopupMenuItem<_LearningCardAction>(
            value: _LearningCardAction.edit,
            child: Text('Edit card text'),
          ),
          PopupMenuDivider(),
          PopupMenuItem<_LearningCardAction>(
            value: _LearningCardAction.removeFromGroup,
            child: Text('Remove from this group'),
          ),
          PopupMenuItem<_LearningCardAction>(
            value: _LearningCardAction.deleteGlobally,
            child: Text('Delete from all groups'),
          ),
          PopupMenuDivider(),
          PopupMenuItem<_LearningCardAction>(
            value: _LearningCardAction.cancel,
            child: Text('Cancel'),
          ),
        ];
      },
    );
  }

  Future<void> _handleAction(_LearningCardAction action) async {
    if (action == _LearningCardAction.cancel || _isBusy) {
      return;
    }
    if (action == _LearningCardAction.edit) {
      widget.onEditCard();
      return;
    }

    setState(() => _isBusy = true);
    try {
      final snapshot = await widget.groupRepository.loadSnapshot(widget.userId);
      final card = _visibleCardForGroup(
        snapshot: snapshot,
        groupId: widget.groupId,
        cardKey: widget.cardKey,
        userId: widget.userId,
      );
      if (card == null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('No active card to update')),
          );
        }
        return;
      }

      switch (action) {
        case _LearningCardAction.removeFromGroup:
          await widget.cardRecoveryActions.saveGroupRemoval(
            userId: widget.userId,
            groupId: widget.groupId,
            cardKey: card.cardKey,
            isRemoved: true,
          );
          break;
        case _LearningCardAction.deleteGlobally:
          await widget.cardRecoveryActions.saveGlobalDeletion(
            userId: widget.userId,
            cardKey: card.cardKey,
            isDeletedGlobal: true,
          );
          break;
        case _LearningCardAction.edit:
        case _LearningCardAction.cancel:
          break;
      }

      widget.onUserStateChanged();
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Updated ${card.frenchWord}')));
    } catch (error, stackTrace) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'french_vocab_mobile.learning',
        ),
      );
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Card update failed')));
    } finally {
      if (mounted) {
        setState(() => _isBusy = false);
      }
    }
  }
}

models.Card? _visibleCardForGroup({
  required GroupRepositorySnapshot snapshot,
  required String groupId,
  required String cardKey,
  required String userId,
}) {
  final cardsByKey = <String, models.Card>{
    for (final card in snapshot.cards) card.cardKey: card,
  };
  final statesByCardKey = <String, models.UserCardState>{
    for (final state in snapshot.userCardStates)
      if (state.userId == userId) state.cardKey: state,
  };
  final removedCardKeys = <String>{
    for (final removal in snapshot.userGroupRemovals)
      if (removal.userId == userId &&
          removal.groupId == groupId &&
          removal.isRemoved)
        removal.cardKey,
  };
  final isInGroup = snapshot.memberships.any((membership) {
    return membership.groupId == groupId && membership.cardKey == cardKey;
  });
  if (!isInGroup) {
    return null;
  }
  final card = cardsByKey[cardKey];
  if (card == null || card.archived || !card.isSupportedWordType) {
    return null;
  }
  if (statesByCardKey[card.cardKey]?.isDeletedGlobal ?? false) {
    return null;
  }
  if (removedCardKeys.contains(card.cardKey)) {
    return null;
  }
  return card;
}

abstract final class _FlashcardMetrics {
  static const double topBarHeight = 126;
  static const double topTranslationHeight = 34;
  static const double conceptPanelHeight = 134;
  static const double conceptTextHeight = 110;
}

@immutable
final class _FlashcardPalette {
  const _FlashcardPalette({
    required this.backgroundGradient,
    required this.cardBorder,
    required this.panelFill,
    required this.panelBorder,
    required this.accent,
    required this.accentMuted,
    required this.gold,
    required this.conceptText,
    required this.imageDotSelected,
    required this.imageDotIdle,
    required this.imageDotBorder,
    required this.familiaritySurface,
    required this.familiarityButton,
    required this.familiarityBorder,
  });

  factory _FlashcardPalette.fromGender(NounGender gender) {
    return switch (gender) {
      NounGender.masculine => const _FlashcardPalette(
          backgroundGradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF071420), Color(0xFF082943)],
          ),
          cardBorder: Color(0xFF53677C),
          panelFill: Color(0xB80A1D30),
          panelBorder: Color(0xFF315A7C),
          accent: Color(0xFF20AFFF),
          accentMuted: Color(0xFF8FC9FF),
          gold: Color(0xFFFFC400),
          conceptText: Color(0xFFEAF6FF),
          imageDotSelected: Color(0xFFFFBA2E),
          imageDotIdle: Color(0x66162B47),
          imageDotBorder: Color(0xFF9ABEF2),
          familiaritySurface: Color(0x00000000),
          familiarityButton: Color(0x8A09233A),
          familiarityBorder: Color(0xFF315A7C),
        ),
      NounGender.feminine => const _FlashcardPalette(
          backgroundGradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF150711), Color(0xFF2A0C1C)],
          ),
          cardBorder: Color(0xFF6E5B65),
          panelFill: Color(0xBA25101D),
          panelBorder: Color(0xFF7A3357),
          accent: Color(0xFFFF78AD),
          accentMuted: Color(0xFFD98CAF),
          gold: Color(0xFFFFE000),
          conceptText: Color(0xFFFFEEF6),
          imageDotSelected: Color(0xFFFF68A9),
          imageDotIdle: Color(0x66351427),
          imageDotBorder: Color(0xFFC26B95),
          familiaritySurface: Color(0x00000000),
          familiarityButton: Color(0x8A2A1020),
          familiarityBorder: Color(0xFF7A3357),
        ),
      NounGender.mixed => const _FlashcardPalette(
          backgroundGradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF06131F), Color(0xFF070B18), Color(0xFF2A0B1C)],
            stops: [0, 0.52, 1],
          ),
          cardBorder: Color(0xFF65717E),
          panelFill: Color(0xB8081423),
          panelBorder: Color(0xFF77708E),
          accent: Color(0xFF28DDE8),
          accentMuted: Color(0xFFCAA3FF),
          gold: Color(0xFFFFE000),
          conceptText: Color(0xFFF4F8FF),
          imageDotSelected: Color(0xFFFF4EA5),
          imageDotIdle: Color(0x66102A3F),
          imageDotBorder: Color(0xFFB8BCDB),
          familiaritySurface: Color(0x00000000),
          familiarityButton: Color(0x85071422),
          familiarityBorder: Color(0xFF747596),
        ),
    };
  }

  static final _FlashcardPalette defaultPalette =
      _FlashcardPalette.fromGender(NounGender.masculine);

  final Gradient backgroundGradient;
  final Color cardBorder;
  final Color panelFill;
  final Color panelBorder;
  final Color accent;
  final Color accentMuted;
  final Color gold;
  final Color conceptText;
  final Color imageDotSelected;
  final Color imageDotIdle;
  final Color imageDotBorder;
  final Color familiaritySurface;
  final Color familiarityButton;
  final Color familiarityBorder;
}

class _FlashcardCardSurface extends StatelessWidget {
  const _FlashcardCardSurface({
    required this.palette,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpacing.gapMedium),
    super.key,
  });

  final _FlashcardPalette palette;
  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: key,
      decoration: BoxDecoration(
        gradient: palette.backgroundGradient,
        borderRadius: BorderRadius.circular(AppRadii.large),
        border: Border.all(color: palette.cardBorder, width: 1.4),
      ),
      child: Padding(
        padding: padding,
        child: child,
      ),
    );
  }
}

class _HorizontalPageGestureArea extends StatefulWidget {
  const _HorizontalPageGestureArea({
    required this.pageController,
    required this.child,
    super.key,
  });

  final PageController pageController;
  final Widget child;

  @override
  State<_HorizontalPageGestureArea> createState() {
    return _HorizontalPageGestureAreaState();
  }
}

class _HorizontalPageGestureAreaState
    extends State<_HorizontalPageGestureArea> {
  static const double _threshold = 56;

  double _dragOffset = 0;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onHorizontalDragStart: (_) {
        _dragOffset = 0;
      },
      onHorizontalDragUpdate: (details) {
        _dragOffset += details.delta.dx;
      },
      onHorizontalDragEnd: (_) {
        final offset = _dragOffset;
        _dragOffset = 0;
        if (offset.abs() < _threshold || !widget.pageController.hasClients) {
          return;
        }
        widget.pageController.jumpToPage(offset < 0 ? 1 : 0);
      },
      onHorizontalDragCancel: () {
        _dragOffset = 0;
      },
      child: widget.child,
    );
  }
}

class _FirstFlashcardPage extends StatelessWidget {
  const _FirstFlashcardPage({
    required this.content,
    required this.previousContent,
    required this.translationMode,
    required this.hapticsEnabled,
    required this.palette,
    required this.isVisible,
    required this.onToggleVisibility,
    required this.currentImageIndex,
    required this.onImageSwipe,
    required this.onImageSelected,
    required this.onOpenNounBubble,
    required this.onRecoverPrevious,
    required this.onBackPressed,
    super.key,
  });

  final FlashcardContent content;
  final FlashcardContent? previousContent;
  final TranslationDisplayMode translationMode;
  final bool hapticsEnabled;
  final _FlashcardPalette palette;
  final bool Function(String elementKey) isVisible;
  final ValueChanged<String> onToggleVisibility;
  final int currentImageIndex;
  final ValueChanged<double> onImageSwipe;
  final ValueChanged<int> onImageSelected;
  final VoidCallback onOpenNounBubble;
  final VoidCallback onRecoverPrevious;
  final VoidCallback onBackPressed;

  @override
  Widget build(BuildContext context) {
    return _FlashcardCardSurface(
      key: const ValueKey<String>('m10-first-page'),
      palette: palette,
      padding: const EdgeInsets.all(AppSpacing.gapMedium),
      child: Column(
        children: <Widget>[
          _FlashcardTopBar(
            content: content,
            pageKeyPrefix: 'first',
            palette: palette,
            translationMode: translationMode,
            translationVisible: isVisible(models.ElementKeys.translationBlock),
            onToggleTranslation: () => onToggleVisibility(
              models.ElementKeys.translationBlock,
            ),
            onOpenNounBubble: onOpenNounBubble,
            onBackPressed: onBackPressed,
          ),
          const SizedBox(height: AppSpacing.gapSmall),
          SizedBox(
            height: _FlashcardMetrics.conceptPanelHeight,
            child: KeyedSubtree(
              key: const ValueKey<String>('learning-non-image-area'),
              child: PreviousCardRecoveryGestureArea(
                key: const ValueKey<String>('previous-recovery-region'),
                enabled: previousContent != null,
                hapticsEnabled: hapticsEnabled,
                previousPreview: previousContent == null
                    ? null
                    : _PreviousCardPreview(content: previousContent!),
                onRecover: onRecoverPrevious,
                child: _HideableBlock(
                  elementKey: models.ElementKeys.conceptExplanation,
                  hiddenLabel: 'Concept hidden',
                  isVisible: isVisible(models.ElementKeys.conceptExplanation),
                  onToggle: () =>
                      onToggleVisibility(models.ElementKeys.conceptExplanation),
                  hiddenPalette: palette,
                  child: _ConceptBlock(
                    text: content.conceptExplanation,
                    palette: palette,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.gapSmall),
          Expanded(
            flex: 4,
            child: KeyedSubtree(
              key: const ValueKey<String>('learning-image-area'),
              child: KeyedSubtree(
                key: const ValueKey<String>('image-block'),
                child: _HideableBlock(
                  elementKey: models.ElementKeys.imageBlock,
                  hiddenLabel: 'Image hidden',
                  isVisible: isVisible(models.ElementKeys.imageBlock),
                  onToggle: () =>
                      onToggleVisibility(models.ElementKeys.imageBlock),
                  hiddenPalette: palette,
                  child: _ImageBlock(
                    images: content.images.take(4).toList(),
                    currentImageIndex: currentImageIndex,
                    palette: palette,
                    onImageSwipe: onImageSwipe,
                    onImageSelected: onImageSelected,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SecondFlashcardPage extends StatelessWidget {
  const _SecondFlashcardPage({
    required this.content,
    required this.previousContent,
    required this.translationMode,
    required this.hapticsEnabled,
    required this.palette,
    required this.isVisible,
    required this.onToggleVisibility,
    required this.onOpenNounBubble,
    required this.onRecoverPrevious,
    required this.onBackPressed,
    super.key,
  });

  final FlashcardContent content;
  final FlashcardContent? previousContent;
  final TranslationDisplayMode translationMode;
  final bool hapticsEnabled;
  final _FlashcardPalette palette;
  final bool Function(String elementKey) isVisible;
  final ValueChanged<String> onToggleVisibility;
  final VoidCallback onOpenNounBubble;
  final VoidCallback onRecoverPrevious;
  final VoidCallback onBackPressed;

  @override
  Widget build(BuildContext context) {
    final examples = <FlashcardExampleContent>[
      for (final example in <FlashcardExampleContent?>[
        content.exampleAt(1),
        content.exampleAt(2),
      ])
        if (example != null && example.hasAnyText) example,
    ];

    return _FlashcardCardSurface(
      key: const ValueKey<String>('m10-second-page'),
      palette: palette,
      padding: const EdgeInsets.all(AppSpacing.gapMedium),
      child: Column(
        children: <Widget>[
          _FlashcardTopBar(
            content: content,
            pageKeyPrefix: 'second',
            palette: palette,
            translationMode: translationMode,
            translationVisible: isVisible(models.ElementKeys.translationBlock),
            onToggleTranslation: () => onToggleVisibility(
              models.ElementKeys.translationBlock,
            ),
            onOpenNounBubble: onOpenNounBubble,
            onBackPressed: onBackPressed,
          ),
          const SizedBox(height: AppSpacing.gapSmall),
          Expanded(
            child: PreviousCardRecoveryGestureArea(
              key: const ValueKey<String>('previous-recovery-region-second'),
              enabled: previousContent != null,
              hapticsEnabled: hapticsEnabled,
              previousPreview: previousContent == null
                  ? null
                  : _PreviousCardPreview(content: previousContent!),
              onRecover: onRecoverPrevious,
              child: Column(
                key: const ValueKey<String>('m10-second-page-scroll'),
                children: <Widget>[
                  for (var index = 0; index < examples.length; index += 1) ...[
                    Expanded(
                      child: _ExampleBlock(
                        example: examples[index],
                        palette: palette,
                        isVisible: isVisible,
                        onToggleVisibility: onToggleVisibility,
                      ),
                    ),
                    if (index != examples.length - 1)
                      const SizedBox(height: AppSpacing.gapSmall),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PreviousCardPreview extends StatelessWidget {
  const _PreviousCardPreview({required this.content});

  final FlashcardContent content;

  @override
  Widget build(BuildContext context) {
    return _SoftSurface(
      child: Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            content.frenchWord,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.frenchWordDark.copyWith(fontSize: 30),
          ),
        ),
      ),
    );
  }
}

class _FlashcardTopBar extends StatelessWidget {
  const _FlashcardTopBar({
    required this.content,
    required this.pageKeyPrefix,
    required this.palette,
    required this.translationMode,
    required this.translationVisible,
    required this.onToggleTranslation,
    required this.onOpenNounBubble,
    required this.onBackPressed,
  });

  final FlashcardContent content;
  final String pageKeyPrefix;
  final _FlashcardPalette palette;
  final TranslationDisplayMode translationMode;
  final bool translationVisible;
  final VoidCallback onToggleTranslation;
  final VoidCallback onOpenNounBubble;
  final VoidCallback onBackPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: _FlashcardMetrics.topBarHeight,
      child: Stack(
        children: <Widget>[
          Align(
            alignment: Alignment.topLeft,
            child: AppIconButton(
              key: ValueKey<String>('learning-back-sync-$pageKeyPrefix'),
              icon: Icons.arrow_back_ios_new_rounded,
              semanticLabel: 'Back',
              onPressed: onBackPressed,
              enabledColor: palette.gold,
            ),
          ),
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 260),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Flexible(
                        child: GestureDetector(
                          key: const ValueKey<String>('french-word'),
                          behavior: HitTestBehavior.opaque,
                          onLongPress: onOpenNounBubble,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              content.frenchWord,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: AppTextStyles.frenchWordLight.copyWith(
                                fontSize: 36,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.gapTiny),
                      AudioControlButton(
                        key: ValueKey<String>('word-audio-$pageKeyPrefix'),
                        semanticLabel: 'Word audio',
                        state: content.hasWordAudio
                            ? AudioControlState.ready
                            : AudioControlState.disabled,
                        enabledColor: palette.gold,
                        disabledColor: palette.accentMuted.withValues(
                          alpha: 0.45,
                        ),
                        onPressed: content.hasWordAudio ? () {} : null,
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.gapTiny),
                  SizedBox(
                    height: _FlashcardMetrics.topTranslationHeight,
                    child: _HideableBlock(
                      elementKey: models.ElementKeys.translationBlock,
                      hiddenLabel: 'Translation hidden',
                      isVisible: translationVisible,
                      onToggle: onToggleTranslation,
                      hiddenPalette: palette,
                      child: _TopTranslationBlock(
                        content: content,
                        mode: translationMode,
                        palette: palette,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const Align(
            alignment: Alignment.topRight,
            child: SizedBox.square(dimension: AppSpacing.touchTarget),
          ),
        ],
      ),
    );
  }
}

class _HideableBlock extends StatelessWidget {
  const _HideableBlock({
    required this.elementKey,
    required this.hiddenLabel,
    required this.isVisible,
    required this.onToggle,
    required this.child,
    this.hiddenPalette,
  });

  final String elementKey;
  final String hiddenLabel;
  final bool isVisible;
  final VoidCallback onToggle;
  final Widget child;
  final _FlashcardPalette? hiddenPalette;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      key: ValueKey<String>('hideable-$elementKey'),
      behavior: HitTestBehavior.opaque,
      onTap: onToggle,
      child: isVisible
          ? child
          : _ThemedPanel(
              palette: hiddenPalette ?? _FlashcardPalette.defaultPalette,
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.gapMedium,
                vertical: AppSpacing.gapSmall,
              ),
              child: Text(
                hiddenLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.smallLabel.copyWith(
                  color: (hiddenPalette ?? _FlashcardPalette.defaultPalette)
                      .accentMuted,
                ),
              ),
            ),
    );
  }
}

class _TopTranslationBlock extends StatefulWidget {
  const _TopTranslationBlock({
    required this.content,
    required this.mode,
    required this.palette,
  });

  final FlashcardContent content;
  final TranslationDisplayMode mode;
  final _FlashcardPalette palette;

  @override
  State<_TopTranslationBlock> createState() => _TopTranslationBlockState();
}

class _TopTranslationBlockState extends State<_TopTranslationBlock> {
  late final ScrollController _scrollController;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = _translationText(widget.content, widget.mode);
    if (text == null) {
      return const SizedBox.shrink();
    }

    return Scrollbar(
      controller: _scrollController,
      thumbVisibility: true,
      trackVisibility: false,
      thickness: 2,
      radius: const Radius.circular(AppRadii.pill),
      child: SingleChildScrollView(
        key: const ValueKey<String>('m10-translation-block'),
        controller: _scrollController,
        padding: const EdgeInsets.only(right: AppSpacing.gapSmall),
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: _FlashcardMetrics.topTranslationHeight,
          ),
          child: Center(
            child: Text(
              text,
              key: const ValueKey<String>('m10-translation-text'),
              textAlign: TextAlign.center,
              style: AppTextStyles.translationDark.copyWith(
                color: widget.palette.accent,
                fontSize: 20,
                fontWeight: FontWeight.w500,
                height: 1.18,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

String? _translationText(
    FlashcardContent content, TranslationDisplayMode mode) {
  final effectiveMode =
      content.translationMode == TranslationDisplayMode.chineseAndEnglish
          ? mode
          : content.translationMode;
  final zh = _textOrNull(content.zhTranslation);
  final en = _textOrNull(content.enTranslation);
  final parts = <String>[
    if (effectiveMode != TranslationDisplayMode.englishOnly && zh != null) zh,
    if (effectiveMode != TranslationDisplayMode.chineseOnly && en != null) en,
  ];
  if (parts.isEmpty) {
    return null;
  }
  return parts.join(' ');
}

class _ConceptBlock extends StatefulWidget {
  const _ConceptBlock({required this.text, required this.palette});

  final String? text;
  final _FlashcardPalette palette;

  @override
  State<_ConceptBlock> createState() => _ConceptBlockState();
}

class _ConceptBlockState extends State<_ConceptBlock> {
  late final ScrollController _scrollController;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final concept = _textOrNull(widget.text);
    if (concept == null) {
      return const SizedBox.shrink();
    }

    return _ThemedPanel(
      key: const ValueKey<String>('m10-concept-block'),
      palette: widget.palette,
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.gapMedium,
        AppSpacing.gapSmall,
        AppSpacing.gapTiny,
        AppSpacing.gapSmall,
      ),
      child: Scrollbar(
        controller: _scrollController,
        thumbVisibility: true,
        trackVisibility: false,
        thickness: 3,
        radius: const Radius.circular(AppRadii.pill),
        child: SingleChildScrollView(
          controller: _scrollController,
          padding: const EdgeInsets.only(right: AppSpacing.gapMedium),
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: _FlashcardMetrics.conceptTextHeight,
            ),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                concept,
                style: AppTextStyles.conceptDark.copyWith(
                  color: widget.palette.conceptText,
                  fontSize: 17,
                  height: 1.42,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ImageBlock extends StatefulWidget {
  const _ImageBlock({
    required this.images,
    required this.currentImageIndex,
    required this.palette,
    required this.onImageSwipe,
    required this.onImageSelected,
  });

  final List<FlashcardImageContent> images;
  final int currentImageIndex;
  final _FlashcardPalette palette;
  final ValueChanged<double> onImageSwipe;
  final ValueChanged<int> onImageSelected;

  @override
  State<_ImageBlock> createState() => _ImageBlockState();
}

class _ImageBlockState extends State<_ImageBlock> {
  double _verticalDrag = 0;

  @override
  Widget build(BuildContext context) {
    final images = widget.images;
    final imageIndex = images.isEmpty
        ? 0
        : widget.currentImageIndex.clamp(0, images.length - 1);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onVerticalDragUpdate: (details) {
        _verticalDrag += details.delta.dy;
      },
      onVerticalDragEnd: (_) {
        widget.onImageSwipe(_verticalDrag);
        _verticalDrag = 0;
      },
      onVerticalDragCancel: () {
        _verticalDrag = 0;
      },
      child: _ThemedPanel(
        key: const ValueKey<String>('m10-image-block'),
        palette: widget.palette,
        padding: EdgeInsets.zero,
        clip: true,
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            images.isEmpty
                ? _ImagePlaceholder(palette: widget.palette)
                : _ImagePreviewTile(
                    image: images[imageIndex],
                    palette: widget.palette,
                    displayLabel: 'Image ${imageIndex + 1} of ${images.length}',
                  ),
            if (images.length > 1)
              Align(
                alignment: Alignment.centerRight,
                child: _ImageDotRail(
                  count: images.length,
                  selectedIndex: imageIndex,
                  palette: widget.palette,
                  onSelected: widget.onImageSelected,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ImagePlaceholder extends StatelessWidget {
  const _ImagePlaceholder({required this.palette});

  final _FlashcardPalette palette;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Icon(
        key: ValueKey<String>('m10-image-placeholder'),
        Icons.image_outlined,
        color: palette.accentMuted,
        size: 38,
      ),
    );
  }
}

class _ImagePreviewTile extends StatelessWidget {
  const _ImagePreviewTile({
    required this.image,
    required this.palette,
    required this.displayLabel,
  });

  final FlashcardImageContent image;
  final _FlashcardPalette palette;
  final String displayLabel;

  @override
  Widget build(BuildContext context) {
    final localPath = _textOrNull(image.localPath);
    return Semantics(
      image: true,
      label: image.label,
      child: SizedBox.expand(
        key: const ValueKey<String>('m10-image-list'),
        child: localPath == null
            ? Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Icon(
                      Icons.image_outlined,
                      color: palette.accentMuted,
                      size: 30,
                    ),
                    const SizedBox(height: AppSpacing.gapTiny),
                    Text(
                      displayLabel,
                      style: AppTextStyles.smallLabel.copyWith(
                        color: palette.conceptText,
                      ),
                    ),
                  ],
                ),
              )
            : Image.file(
                File(localPath),
                key: ValueKey<String>('m10-image-file-${image.id}'),
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) {
                  return Center(
                    child: Icon(
                      Icons.broken_image_outlined,
                      color: palette.accentMuted,
                      size: 34,
                    ),
                  );
                },
              ),
      ),
    );
  }
}

class _ImageDotRail extends StatelessWidget {
  const _ImageDotRail({
    required this.count,
    required this.selectedIndex,
    required this.palette,
    required this.onSelected,
  });

  final int count;
  final int selectedIndex;
  final _FlashcardPalette palette;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: AppSpacing.gapMedium),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Semantics(
          label: 'Image selector',
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              for (var index = 0; index < count; index += 1) ...[
                _ImageDotButton(
                  index: index,
                  selected: index == selectedIndex,
                  palette: palette,
                  onSelected: onSelected,
                ),
                if (index != count - 1)
                  const SizedBox(height: AppSpacing.gapLarge),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ImageDotButton extends StatelessWidget {
  const _ImageDotButton({
    required this.index,
    required this.selected,
    required this.palette,
    required this.onSelected,
  });

  final int index;
  final bool selected;
  final _FlashcardPalette palette;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: 'Image ${index + 1}',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onSelected(index),
        child: SizedBox.square(
          key: ValueKey<String>('m10-image-dot-${index + 1}'),
          dimension: AppSpacing.touchTarget,
          child: Center(
            child: AnimatedContainer(
              duration: AppMotion.micro,
              width: selected ? 14 : 12,
              height: selected ? 14 : 12,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color:
                    selected ? palette.imageDotSelected : palette.imageDotIdle,
                border: Border.all(color: palette.imageDotBorder, width: 1.4),
                boxShadow: selected
                    ? [
                        BoxShadow(
                          color: palette.imageDotSelected.withValues(
                            alpha: 0.34,
                          ),
                          blurRadius: 8,
                        ),
                      ]
                    : null,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ExampleBlock extends StatelessWidget {
  const _ExampleBlock({
    required this.example,
    required this.palette,
    required this.isVisible,
    required this.onToggleVisibility,
  });

  final FlashcardExampleContent example;
  final _FlashcardPalette palette;
  final bool Function(String elementKey) isVisible;
  final ValueChanged<String> onToggleVisibility;

  @override
  Widget build(BuildContext context) {
    final frenchText = _textOrNull(example.frenchText);
    final zh = _textOrNull(example.zhTranslation);
    final en = _textOrNull(example.enTranslation);
    final frKey = example.index == 1
        ? models.ElementKeys.example1Fr
        : models.ElementKeys.example2Fr;
    final zhKey = example.index == 1
        ? models.ElementKeys.example1Zh
        : models.ElementKeys.example2Zh;
    final enKey = example.index == 1
        ? models.ElementKeys.example1En
        : models.ElementKeys.example2En;

    return _ThemedPanel(
      key: ValueKey<String>('m10-example-${example.index}-block'),
      palette: palette,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.gapMedium,
        vertical: AppSpacing.gapSmall,
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            if (frenchText != null)
              Row(
                key: ValueKey<String>('m10-example-${example.index}-fr-row'),
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(
                    child: _HideableBlock(
                      elementKey: frKey,
                      hiddenLabel: 'Example ${example.index} French hidden',
                      isVisible: isVisible(frKey),
                      onToggle: () => onToggleVisibility(frKey),
                      hiddenPalette: palette,
                      child: Text(
                        frenchText,
                        style: AppTextStyles.exampleFrenchDark.copyWith(
                          color: Colors.white,
                          fontSize: 20,
                          height: 1.32,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.gapSmall),
                  AudioControlButton(
                    key: ValueKey<String>(
                      'example-${example.index}-audio-second',
                    ),
                    semanticLabel: 'Example ${example.index} audio',
                    state: example.hasAudio
                        ? AudioControlState.ready
                        : AudioControlState.disabled,
                    enabledColor: palette.gold,
                    disabledColor: palette.accentMuted.withValues(alpha: 0.45),
                    onPressed: example.hasAudio ? () {} : null,
                  ),
                ],
              ),
            if (zh != null) ...<Widget>[
              if (frenchText != null)
                const SizedBox(height: AppSpacing.gapSmall),
              _HideableBlock(
                elementKey: zhKey,
                hiddenLabel: 'Example ${example.index} Chinese hidden',
                isVisible: isVisible(zhKey),
                onToggle: () => onToggleVisibility(zhKey),
                hiddenPalette: palette,
                child: Text(
                  zh,
                  key: ValueKey<String>('m10-example-${example.index}-zh'),
                  style: AppTextStyles.exampleTranslationDark.copyWith(
                    color: palette.accent,
                    fontSize: 17,
                    height: 1.34,
                    fontWeight: FontWeight.w400,
                  ),
                ),
              ),
            ],
            if (en != null) ...<Widget>[
              const SizedBox(height: AppSpacing.gapTiny),
              _HideableBlock(
                elementKey: enKey,
                hiddenLabel: 'Example ${example.index} English hidden',
                isVisible: isVisible(enKey),
                onToggle: () => onToggleVisibility(enKey),
                hiddenPalette: palette,
                child: Text(
                  en,
                  key: ValueKey<String>('m10-example-${example.index}-en'),
                  style: AppTextStyles.exampleTranslationDark.copyWith(
                    color: palette.accent,
                    fontSize: 17,
                    height: 1.34,
                    fontWeight: FontWeight.w400,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _NounFormsOverlay extends StatelessWidget {
  const _NounFormsOverlay({required this.content, required this.onClose});

  final FlashcardContent content;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final forms = _NounForms.fromContent(content);

    return Positioned.fill(
      child: Stack(
        children: <Widget>[
          GestureDetector(
            key: const ValueKey<String>('noun-bubble-scrim'),
            behavior: HitTestBehavior.opaque,
            onTap: onClose,
          ),
          Align(
            alignment: Alignment.topCenter,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.screenHorizontal,
                AppSpacing.topBarHeight,
                AppSpacing.screenHorizontal,
                0,
              ),
              child: _SoftSurface(
                padding: const EdgeInsets.all(AppSpacing.gapMedium),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    _NounFormRow(
                      label: 'Masculine singular',
                      value: forms.masculineSingular,
                    ),
                    _NounFormRow(
                      label: 'Masculine plural',
                      value: forms.masculinePlural,
                    ),
                    _NounFormRow(
                      label: 'Feminine singular',
                      value: forms.feminineSingular,
                    ),
                    _NounFormRow(
                      label: 'Feminine plural',
                      value: forms.femininePlural,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NounFormRow extends StatelessWidget {
  const _NounFormRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.gapTiny),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              label,
              style: AppTextStyles.smallLabel.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.gapSmall),
          Text(_displayNounForm(value), style: AppTextStyles.translationDark),
        ],
      ),
    );
  }
}

final class _NounForms {
  const _NounForms({
    required this.masculineSingular,
    required this.masculinePlural,
    required this.feminineSingular,
    required this.femininePlural,
  });

  final String masculineSingular;
  final String masculinePlural;
  final String feminineSingular;
  final String femininePlural;

  factory _NounForms.fromContent(FlashcardContent content) {
    final word = content.frenchWord;
    return switch (content.gender) {
      NounGender.masculine => _NounForms(
          masculineSingular: word,
          masculinePlural: '${word}s',
          feminineSingular: '0',
          femininePlural: '0',
        ),
      NounGender.feminine => _NounForms(
          masculineSingular: '0',
          masculinePlural: '0',
          feminineSingular: word,
          femininePlural: '${word}s',
        ),
      NounGender.mixed => _NounForms(
          masculineSingular: word,
          masculinePlural: '${word}s',
          feminineSingular: word,
          femininePlural: '${word}s',
        ),
    };
  }
}

String _displayNounForm(String value) {
  final trimmed = value.trim();
  return trimmed.isEmpty || trimmed == '0' ? 'Not available' : trimmed;
}

class _ThemedPanel extends StatelessWidget {
  const _ThemedPanel({
    required this.palette,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpacing.gapMedium),
    this.clip = false,
    super.key,
  });

  final _FlashcardPalette palette;
  final Widget child;
  final EdgeInsetsGeometry padding;
  final bool clip;

  @override
  Widget build(BuildContext context) {
    final panel = Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: palette.panelFill,
        borderRadius: BorderRadius.circular(AppRadii.small),
        border: Border.all(color: palette.panelBorder, width: 0.9),
      ),
      child: Padding(padding: padding, child: child),
    );
    if (!clip) {
      return panel;
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadii.small),
      child: panel,
    );
  }
}

class _SoftSurface extends StatelessWidget {
  const _SoftSurface({
    required this.child,
    this.padding = const EdgeInsets.all(AppSpacing.gapMedium),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: AppColors.warmWhite.withValues(alpha: 0.78),
        borderRadius: BorderRadius.circular(AppRadii.small),
      ),
      child: Padding(padding: padding, child: child),
    );
  }
}

class _LearningLoadingState extends StatelessWidget {
  const _LearningLoadingState();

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

class _LearningMessageState extends StatelessWidget {
  const _LearningMessageState({
    required this.title,
    required this.body,
    required this.onBackPressed,
  });

  final String title;
  final String body;
  final VoidCallback onBackPressed;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.screenHorizontal),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          AppIconButton(
            icon: Icons.arrow_back_rounded,
            semanticLabel: 'Back',
            onPressed: onBackPressed,
          ),
          Expanded(
            child: Center(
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
          ),
        ],
      ),
    );
  }
}

String? _textOrNull(String? value) {
  final trimmed = value?.trim();
  if (trimmed == null || trimmed.isEmpty) {
    return null;
  }
  return trimmed;
}

int? _selectedFamiliarityFrom(int? value) {
  if (value == null || value == 0) {
    return null;
  }
  return value;
}

TranslationDisplayMode _flashcardTranslationMode(
  settings.TranslationDisplayMode mode,
) {
  return switch (mode) {
    settings.TranslationDisplayMode.chineseOnly =>
      TranslationDisplayMode.chineseOnly,
    settings.TranslationDisplayMode.englishOnly =>
      TranslationDisplayMode.englishOnly,
    settings.TranslationDisplayMode.chineseAndEnglish =>
      TranslationDisplayMode.chineseAndEnglish,
  };
}

TranslationDisplayMode _effectiveTranslationMode(
  FlashcardContent content,
  TranslationDisplayMode userMode,
) {
  if (content.translationMode != TranslationDisplayMode.chineseAndEnglish) {
    return content.translationMode;
  }
  return userMode;
}
