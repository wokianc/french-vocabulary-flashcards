import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:french_vocab_mobile/app/app_providers.dart';
import 'package:french_vocab_mobile/app/router.dart';
import 'package:french_vocab_mobile/core/design/design.dart';
import 'package:french_vocab_mobile/data/repositories/settings_repository.dart'
    as settings;
import 'package:french_vocab_mobile/features/search/application/global_search_controller.dart';
import 'package:french_vocab_mobile/features/search/domain/global_search_models.dart';

class GlobalSearchScreen extends ConsumerStatefulWidget {
  const GlobalSearchScreen({super.key});

  @override
  ConsumerState<GlobalSearchScreen> createState() => _GlobalSearchScreenState();
}

class _GlobalSearchScreenState extends ConsumerState<GlobalSearchScreen> {
  late final TextEditingController _textController;
  late GlobalSearchController _controller;

  @override
  void initState() {
    super.initState();
    _textController = TextEditingController();
    _controller = _createController();
  }

  @override
  void dispose() {
    _textController.dispose();
    _controller.dispose();
    super.dispose();
  }

  GlobalSearchController _createController() {
    final translationMode =
        ref.read(userSettingsControllerProvider).state.globalTranslationMode;
    return GlobalSearchController(
      repository: ref.read(globalSearchRepositoryProvider),
      userId: ref.read(appStateControllerProvider).state.userId,
      translationLanguage:
          translationMode == settings.TranslationDisplayMode.englishOnly
              ? SearchTranslationLanguage.english
              : SearchTranslationLanguage.chinese,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screenHorizontal,
            AppSpacing.sectionGap,
            AppSpacing.screenHorizontal,
            AppSpacing.gapMedium,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                'Global Search',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: AppSpacing.gapMedium),
              TextField(
                controller: _textController,
                textInputAction: TextInputAction.search,
                onChanged: (value) {
                  setState(() {});
                  unawaited(_controller.search(value));
                },
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search_rounded),
                  hintText: 'French, Chinese, English, example, card_key',
                  suffixIcon: _textController.text.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Clear search',
                          icon: const Icon(Icons.close_rounded),
                          onPressed: _clearSearch,
                        ),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, _) {
              return switch (_controller.state) {
                GlobalSearchIdle() => const _SearchMessage(
                    title: 'Search local library',
                    body:
                        'Deleted, removed, mastered, and active cards appear here.',
                  ),
                GlobalSearchLoading() => const _SearchLoading(),
                GlobalSearchLoaded(:final results) => _SearchResultsList(
                    results: results,
                    onOpen: _openCard,
                    onEdit: _editCard,
                    onRestore: _restoreCard,
                  ),
                GlobalSearchEmpty(:final query) => _SearchMessage(
                    title: 'No matches',
                    body: query,
                  ),
                GlobalSearchFailure(:final message) => _SearchFailure(
                    message: message,
                    onRetry: () =>
                        unawaited(_controller.search(_textController.text)),
                  ),
              };
            },
          ),
        ),
      ],
    );
  }

  void _clearSearch() {
    _textController.clear();
    unawaited(_controller.search(''));
    setState(() {});
  }

  void _openCard(GlobalSearchResult result) {
    context.push(AppRoutes.cardDetail(result.cardKey));
  }

  void _editCard(GlobalSearchResult result) {
    context.push(AppRoutes.cardEdit(result.cardKey));
  }

  void _restoreCard(GlobalSearchResult result) {
    unawaited(_controller.restore(result));
  }
}

class _SearchResultsList extends StatelessWidget {
  const _SearchResultsList({
    required this.results,
    required this.onOpen,
    required this.onEdit,
    required this.onRestore,
  });

  final List<GlobalSearchResult> results;
  final ValueChanged<GlobalSearchResult> onOpen;
  final ValueChanged<GlobalSearchResult> onEdit;
  final ValueChanged<GlobalSearchResult> onRestore;

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screenHorizontal,
        0,
        AppSpacing.screenHorizontal,
        AppSpacing.largeGap,
      ),
      itemBuilder: (context, index) {
        final result = results[index];
        return _SearchResultRow(
          result: result,
          onOpen: () => onOpen(result),
          onEdit: () => onEdit(result),
          onRestore: result.canRestore ? () => onRestore(result) : null,
        );
      },
      separatorBuilder: (context, index) {
        return const SizedBox(height: AppSpacing.sectionGap);
      },
      itemCount: results.length,
    );
  }
}

class _SearchResultRow extends StatelessWidget {
  const _SearchResultRow({
    required this.result,
    required this.onOpen,
    required this.onEdit,
    required this.onRestore,
  });

  final GlobalSearchResult result;
  final VoidCallback onOpen;
  final VoidCallback onEdit;
  final VoidCallback? onRestore;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '${result.frenchWord}, ${result.status.label}',
      child: Material(
        color: AppColors.deepNavySurface,
        borderRadius: BorderRadius.circular(AppSpacing.rowRadius),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppSpacing.rowRadius),
          onTap: onOpen,
          child: Padding(
            padding: const EdgeInsets.all(13),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        result.frenchWord,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.gapSmall),
                    AppStatusPill(
                      label: result.status.label,
                      tone: _toneForStatus(result.status),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.gapSmall),
                Text(
                  result.translation,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: AppSpacing.gapSmall),
                Text(
                  result.matchedSnippet,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: AppSpacing.gapSmall),
                Wrap(
                  spacing: AppSpacing.gapSmall,
                  runSpacing: AppSpacing.gapSmall,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: <Widget>[
                    _CompactPill(label: result.familiarityLabel),
                    _CompactPill(label: result.groupLabel),
                  ],
                ),
                const SizedBox(height: AppSpacing.gapSmall),
                Wrap(
                  spacing: AppSpacing.gapSmall,
                  runSpacing: AppSpacing.gapSmall,
                  children: <Widget>[
                    AppIconButton(
                      icon: Icons.open_in_new_rounded,
                      semanticLabel: 'Open full card',
                      onPressed: onOpen,
                    ),
                    AppIconButton(
                      icon: Icons.edit_note_rounded,
                      semanticLabel: 'Edit card',
                      onPressed: onEdit,
                    ),
                    if (onRestore != null)
                      AppIconButton(
                        icon: Icons.restore_rounded,
                        semanticLabel: 'Restore card',
                        onPressed: onRestore,
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CompactPill extends StatelessWidget {
  const _CompactPill({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.navySurfaceLight,
        borderRadius: BorderRadius.circular(AppRadii.pill),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Text(
          label,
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

class _SearchLoading extends StatelessWidget {
  const _SearchLoading();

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

class _SearchMessage extends StatelessWidget {
  const _SearchMessage({required this.title, required this.body});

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

class _SearchFailure extends StatelessWidget {
  const _SearchFailure({required this.message, required this.onRetry});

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
            const SizedBox(height: AppSpacing.gapMedium),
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

AppStatusTone _toneForStatus(SearchCardStatus status) {
  return switch (status) {
    SearchCardStatus.active => AppStatusTone.neutral,
    SearchCardStatus.mastered => AppStatusTone.success,
    SearchCardStatus.deleted => AppStatusTone.danger,
    SearchCardStatus.removed => AppStatusTone.warning,
  };
}
