import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:french_vocab_mobile/app/app_providers.dart';
import 'package:french_vocab_mobile/app/router.dart';
import 'package:french_vocab_mobile/core/design/design.dart';
import 'package:french_vocab_mobile/data/models/models.dart';
import 'package:french_vocab_mobile/features/card_edit/application/editable_card_content.dart';

class CardDetailScreen extends ConsumerStatefulWidget {
  const CardDetailScreen({required this.cardKey, super.key});

  final String cardKey;

  @override
  ConsumerState<CardDetailScreen> createState() => _CardDetailScreenState();
}

class _CardDetailScreenState extends ConsumerState<CardDetailScreen> {
  late Future<EditableCardContent?> _contentFuture;

  @override
  void initState() {
    super.initState();
    _contentFuture = _loadContent(ref, widget.cardKey);
  }

  @override
  void didUpdateWidget(covariant CardDetailScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.cardKey != widget.cardKey) {
      _contentFuture = _loadContent(ref, widget.cardKey);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<EditableCardContent?>(
      future: _contentFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const _CenteredStatus(label: 'Loading card');
        }
        if (snapshot.hasError) {
          return _CenteredStatus(label: snapshot.error.toString());
        }

        final content = snapshot.data;
        if (content == null) {
          return _MissingCardState(cardKey: widget.cardKey);
        }

        return ListView(
          padding: const EdgeInsets.all(AppSpacing.screenHorizontal),
          children: <Widget>[
            _ScreenHeader(
              title: 'Full Card',
              subtitle: content.cardKey,
              onBack: () => _goBack(context),
            ),
            const SizedBox(height: AppSpacing.gapMedium),
            _CardPreviewSurface(
              content: content,
              onEdit: () => context.push(AppRoutes.cardEdit(content.cardKey)),
            ),
          ],
        );
      },
    );
  }
}

class CardEditScreen extends ConsumerStatefulWidget {
  const CardEditScreen({required this.cardKey, super.key});

  final String cardKey;

  @override
  ConsumerState<CardEditScreen> createState() => _CardEditScreenState();
}

class _CardEditScreenState extends ConsumerState<CardEditScreen> {
  final Map<String, TextEditingController> _controllers = {};
  EditableCardContent? _content;
  Object? _loadError;
  bool _loading = true;
  bool _saving = false;
  int _loadVersion = 0;

  @override
  void initState() {
    super.initState();
    _startLoad();
  }

  @override
  void didUpdateWidget(covariant CardEditScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.cardKey != widget.cardKey) {
      _disposeControllers();
      setState(() {
        _content = null;
        _loadError = null;
        _loading = true;
      });
      _startLoad();
    }
  }

  @override
  void dispose() {
    _disposeControllers();
    super.dispose();
  }

  void _startLoad() {
    final version = ++_loadVersion;
    _loadContent(ref, widget.cardKey).then((content) {
      if (!mounted || version != _loadVersion) {
        return;
      }
      setState(() {
        _replaceContent(content);
        _loadError = null;
        _loading = false;
      });
    }).catchError((Object error) {
      if (!mounted || version != _loadVersion) {
        return;
      }
      setState(() {
        _replaceContent(null);
        _loadError = error;
        _loading = false;
      });
    });
  }

  void _replaceContent(EditableCardContent? content) {
    _disposeControllers();
    _content = content;
    if (content == null) {
      return;
    }
    for (final field in content.fields) {
      final controller = TextEditingController(
        text: content.effectiveText(field.key),
      );
      controller.addListener(_onFieldTextChanged);
      _controllers[field.key] = controller;
    }
  }

  void _disposeControllers() {
    for (final controller in _controllers.values) {
      controller.removeListener(_onFieldTextChanged);
      controller.dispose();
    }
    _controllers.clear();
  }

  void _onFieldTextChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  bool get _hasChanges {
    return _changedFields().isNotEmpty;
  }

  List<EditableCardField> _changedFields() {
    final content = _content;
    if (content == null) {
      return const <EditableCardField>[];
    }
    return content.fields.where((field) {
      return _desiredOverride(field) != content.overrides[field.key];
    }).toList(growable: false);
  }

  String? _desiredOverride(EditableCardField field) {
    final text = _controllers[field.key]?.text ?? field.defaultText;
    return text == field.defaultText ? null : text;
  }

  Future<void> _saveChanges() async {
    final content = _content;
    if (content == null || _saving) {
      return;
    }
    final changedFields = _changedFields();
    if (changedFields.isEmpty) {
      _showMessage('No text changes to save.');
      return;
    }

    final appState = ref.read(appStateControllerProvider).state;
    final repository = ref.read(userStateRepositoryProvider);
    final timestamp = DateTime.now().toUtc();
    var nextContent = content;

    setState(() {
      _saving = true;
    });
    try {
      for (final field in changedFields) {
        final overrideText = _desiredOverride(field);
        await repository.saveTextOverride(
          userId: appState.userId,
          cardKey: content.cardKey,
          fieldKey: field.key,
          overrideText: overrideText,
          updatedAt: timestamp,
        );
        nextContent = nextContent.copyWithOverride(field.key, overrideText);
      }
      await _refreshPendingSyncCount(appState.userId);
      if (!mounted) {
        return;
      }
      setState(() {
        _content = nextContent;
        _saving = false;
      });
      _showMessage('Saved ${changedFields.length} field change(s).');
    } catch (error, stackTrace) {
      _reportCardEditFailure(error, stackTrace);
      if (!mounted) {
        return;
      }
      setState(() {
        _saving = false;
      });
      _showMessage(error.toString());
    }
  }

  Future<void> _restoreField(EditableCardField field) async {
    final content = _content;
    final controller = _controllers[field.key];
    if (content == null || controller == null || _saving) {
      return;
    }

    controller.text = field.defaultText;
    if (!content.hasOverride(field.key)) {
      setState(() {});
      return;
    }

    final appState = ref.read(appStateControllerProvider).state;
    final repository = ref.read(userStateRepositoryProvider);

    setState(() {
      _saving = true;
    });
    try {
      await repository.saveTextOverride(
        userId: appState.userId,
        cardKey: content.cardKey,
        fieldKey: field.key,
        overrideText: null,
      );
      await _refreshPendingSyncCount(appState.userId);
      if (!mounted) {
        return;
      }
      setState(() {
        _content = content.copyWithOverride(field.key, null);
        _saving = false;
      });
      _showMessage('Restored ${field.label}.');
    } catch (error, stackTrace) {
      _reportCardEditFailure(error, stackTrace);
      if (!mounted) {
        return;
      }
      setState(() {
        _saving = false;
      });
      _showMessage(error.toString());
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _refreshPendingSyncCount(String userId) async {
    try {
      await ref
          .read(appStateControllerProvider)
          .refreshPendingSyncCount(userId: userId);
    } on Object {
      // Text changes are already persisted; a failed badge refresh should not
      // turn a successful save into a user-visible failure.
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const _CenteredStatus(label: 'Loading card editor');
    }

    final loadError = _loadError;
    if (loadError != null) {
      return _ErrorState(
        message: loadError.toString(),
        onRetry: () {
          setState(() {
            _loading = true;
            _loadError = null;
          });
          _startLoad();
        },
      );
    }

    final content = _content;
    if (content == null) {
      return _MissingCardState(cardKey: widget.cardKey);
    }

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.screenHorizontal),
      children: <Widget>[
        _ScreenHeader(
          title: 'Card Edit',
          subtitle: content.cardKey,
          onBack: () => _goBack(context),
        ),
        const SizedBox(height: AppSpacing.gapMedium),
        _EditSummary(content: content, hasChanges: _hasChanges),
        const SizedBox(height: AppSpacing.gapMedium),
        for (final group in EditableCardFieldGroup.values) ...[
          _FieldGroupSection(
            group: group,
            content: content,
            controllers: _controllers,
            saving: _saving,
            onRestore: _restoreField,
          ),
          const SizedBox(height: AppSpacing.gapMedium),
        ],
        Row(
          children: <Widget>[
            Expanded(
              child: AppActionButton(
                key: const ValueKey<String>('card-edit-save'),
                label: _saving ? 'Saving' : 'Save',
                icon: Icons.save_outlined,
                onPressed: _hasChanges && !_saving ? _saveChanges : null,
              ),
            ),
            const SizedBox(width: AppSpacing.gapSmall),
            AppActionButton(
              label: 'Back',
              icon: Icons.arrow_back_rounded,
              tone: AppActionButtonTone.secondary,
              onPressed: _saving ? null : () => _goBack(context),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.gapLarge),
      ],
    );
  }
}

class CardSearchPreview extends ConsumerStatefulWidget {
  const CardSearchPreview({
    required this.cardKey,
    required this.fallbackTitle,
    required this.fallbackSubtitle,
    super.key,
  });

  final String cardKey;
  final String fallbackTitle;
  final String fallbackSubtitle;

  @override
  ConsumerState<CardSearchPreview> createState() => _CardSearchPreviewState();
}

class _CardSearchPreviewState extends ConsumerState<CardSearchPreview> {
  late Future<EditableCardContent?> _contentFuture;

  @override
  void initState() {
    super.initState();
    _contentFuture = _loadContent(ref, widget.cardKey);
  }

  @override
  void didUpdateWidget(covariant CardSearchPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.cardKey != widget.cardKey) {
      _contentFuture = _loadContent(ref, widget.cardKey);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<EditableCardContent?>(
      future: _contentFuture,
      builder: (context, snapshot) {
        final content = snapshot.data;
        if (content == null) {
          return _PreviewResultRow(
            title: widget.fallbackTitle,
            subtitle: widget.fallbackSubtitle,
            edited: false,
            onOpen: () => context.push(AppRoutes.cardDetail(widget.cardKey)),
            onEdit: () => context.push(AppRoutes.cardEdit(widget.cardKey)),
          );
        }

        final zh = content.effectiveText(EditableFieldKeys.zhTranslation);
        final en = content.effectiveText(EditableFieldKeys.enTranslation);
        return _PreviewResultRow(
          title: content.effectiveText(EditableFieldKeys.frenchWord),
          subtitle: '${content.cardKey} · $zh · $en',
          edited: content.overrides.isNotEmpty,
          onOpen: () => context.push(AppRoutes.cardDetail(content.cardKey)),
          onEdit: () => context.push(AppRoutes.cardEdit(content.cardKey)),
        );
      },
    );
  }
}

Future<EditableCardContent?> _loadContent(WidgetRef ref, String cardKey) {
  final userId = ref.read(appStateControllerProvider).state.userId;
  return loadEditableCardContent(
    cardRepository: ref.read(cardRepositoryProvider),
    textOverrideRepository: ref.read(textOverrideRepositoryProvider),
    userId: userId,
    cardKey: cardKey,
  );
}

class _ScreenHeader extends StatelessWidget {
  const _ScreenHeader({
    required this.title,
    required this.subtitle,
    required this.onBack,
  });

  final String title;
  final String subtitle;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(title, style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: AppSpacing.gapSmall),
              Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
        ),
        AppIconButton(
          icon: Icons.arrow_back_rounded,
          semanticLabel: 'Back',
          onPressed: onBack,
        ),
      ],
    );
  }
}

class _EditSummary extends StatelessWidget {
  const _EditSummary({required this.content, required this.hasChanges});

  final EditableCardContent content;
  final bool hasChanges;

  @override
  Widget build(BuildContext context) {
    return AppSectionSurface(
      backgroundColor: AppColors.deepNavySurface,
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              'Text-only overrides. Default library content remains intact.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
          const SizedBox(width: AppSpacing.gapSmall),
          AppStatusPill(
            label:
                hasChanges ? 'Unsaved' : '${content.overrides.length} edited',
            tone: hasChanges ? AppStatusTone.warning : AppStatusTone.neutral,
          ),
        ],
      ),
    );
  }
}

class _FieldGroupSection extends StatelessWidget {
  const _FieldGroupSection({
    required this.group,
    required this.content,
    required this.controllers,
    required this.saving,
    required this.onRestore,
  });

  final EditableCardFieldGroup group;
  final EditableCardContent content;
  final Map<String, TextEditingController> controllers;
  final bool saving;
  final ValueChanged<EditableCardField> onRestore;

  @override
  Widget build(BuildContext context) {
    final fields = content.fields
        .where((field) => field.group == group)
        .toList(growable: false);

    return AppSectionSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(group.label, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: AppSpacing.gapSmall),
          for (final field in fields) ...[
            _EditableFieldRow(
              field: field,
              controller: controllers[field.key]!,
              hasOverride: content.hasOverride(field.key),
              canRestore: content.hasOverride(field.key) ||
                  controllers[field.key]!.text != field.defaultText,
              saving: saving,
              onRestore: () => onRestore(field),
            ),
            if (field != fields.last)
              const SizedBox(height: AppSpacing.gapMedium),
          ],
        ],
      ),
    );
  }
}

class _EditableFieldRow extends StatelessWidget {
  const _EditableFieldRow({
    required this.field,
    required this.controller,
    required this.hasOverride,
    required this.canRestore,
    required this.saving,
    required this.onRestore,
  });

  final EditableCardField field;
  final TextEditingController controller;
  final bool hasOverride;
  final bool canRestore;
  final bool saving;
  final VoidCallback onRestore;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(child: Text(field.label, style: AppTextStyles.smallLabel)),
            if (hasOverride)
              const AppStatusPill(label: 'Edited', tone: AppStatusTone.success),
          ],
        ),
        const SizedBox(height: AppSpacing.gapSmall),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Expanded(
              child: TextField(
                key: ValueKey<String>('card-edit-field-${field.key}'),
                controller: controller,
                minLines: 1,
                maxLines: field.maxLines,
                decoration: InputDecoration(
                  isDense: true,
                  hintText: field.label,
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.gapSmall),
            AppIconButton(
              key: ValueKey<String>('card-edit-restore-${field.key}'),
              icon: Icons.restore_rounded,
              semanticLabel: 'Restore default for ${field.label}',
              onPressed: canRestore && !saving ? onRestore : null,
            ),
          ],
        ),
      ],
    );
  }
}

class _CardPreviewSurface extends StatelessWidget {
  const _CardPreviewSurface({required this.content, required this.onEdit});

  final EditableCardContent content;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    return AppSectionSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Text(
                  content.effectiveText(EditableFieldKeys.frenchWord),
                  style: AppTextStyles.frenchWordDark,
                ),
              ),
              if (content.overrides.isNotEmpty)
                const AppStatusPill(
                  label: 'Edited',
                  tone: AppStatusTone.success,
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.gapMedium),
          Text(
            content.effectiveText(EditableFieldKeys.zhTranslation),
            style: AppTextStyles.translationDark,
          ),
          Text(
            content.effectiveText(EditableFieldKeys.enTranslation),
            style: AppTextStyles.exampleTranslationDark,
          ),
          const SizedBox(height: AppSpacing.gapMedium),
          Text(
            content.effectiveText(EditableFieldKeys.conceptExplanation),
            style: AppTextStyles.conceptDark,
          ),
          const SizedBox(height: AppSpacing.gapMedium),
          _PreviewLine(
            label: 'Example 1',
            value: content.effectiveText(EditableFieldKeys.example1Fr),
          ),
          _PreviewLine(
            label: 'Example 1 ZH',
            value: content.effectiveText(EditableFieldKeys.example1Zh),
          ),
          _PreviewLine(
            label: 'Example 1 EN',
            value: content.effectiveText(EditableFieldKeys.example1En),
          ),
          const SizedBox(height: AppSpacing.gapMedium),
          _PreviewLine(
            label: 'Noun forms',
            value: '${content.effectiveText(EditableFieldKeys.mascSingular)} / '
                '${content.effectiveText(EditableFieldKeys.mascPlural)} · '
                '${content.effectiveText(EditableFieldKeys.femSingular)} / '
                '${content.effectiveText(EditableFieldKeys.femPlural)}',
          ),
          const SizedBox(height: AppSpacing.gapLarge),
          AppActionButton(
            label: 'Edit card',
            icon: Icons.edit_note_rounded,
            onPressed: onEdit,
          ),
        ],
      ),
    );
  }
}

class _PreviewLine extends StatelessWidget {
  const _PreviewLine({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    if (value.isEmpty) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.gapSmall),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(label, style: AppTextStyles.smallLabel),
          const SizedBox(height: 2),
          Text(value, style: Theme.of(context).textTheme.bodyMedium),
        ],
      ),
    );
  }
}

class _PreviewResultRow extends StatelessWidget {
  const _PreviewResultRow({
    required this.title,
    required this.subtitle,
    required this.edited,
    required this.onOpen,
    required this.onEdit,
  });

  final String title;
  final String subtitle;
  final bool edited;
  final VoidCallback onOpen;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    return AppSectionSurface(
      backgroundColor: AppColors.deepNavySurface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              if (edited)
                const AppStatusPill(
                  label: 'Edited',
                  tone: AppStatusTone.success,
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.gapSmall),
          Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: AppSpacing.gapMedium),
          Wrap(
            spacing: AppSpacing.gapSmall,
            runSpacing: AppSpacing.gapSmall,
            children: <Widget>[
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

class _CenteredStatus extends StatelessWidget {
  const _CenteredStatus({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.screenHorizontal),
        child: AppStatusPill(label: label),
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.screenHorizontal),
        child: AppSectionSurface(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                'Card editor unavailable',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: AppSpacing.gapSmall),
              Text(message),
              const SizedBox(height: AppSpacing.gapLarge),
              AppActionButton(
                label: 'Retry',
                icon: Icons.refresh_rounded,
                onPressed: onRetry,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MissingCardState extends StatelessWidget {
  const _MissingCardState({required this.cardKey});

  final String cardKey;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.screenHorizontal),
        child: AppSectionSurface(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                'Card not found',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: AppSpacing.gapSmall),
              Text(cardKey),
              const SizedBox(height: AppSpacing.gapLarge),
              AppActionButton(
                label: 'Back',
                icon: Icons.arrow_back_rounded,
                onPressed: () => _goBack(context),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

void _reportCardEditFailure(Object error, StackTrace stackTrace) {
  FlutterError.reportError(
    FlutterErrorDetails(
      exception: error,
      stack: stackTrace,
      library: 'french_vocab_mobile.card_edit',
    ),
  );
}

void _goBack(BuildContext context) {
  if (context.canPop()) {
    context.pop();
  } else {
    context.go(AppRoutes.home);
  }
}
