import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../models/decision_outcome.dart';
import '../models/decision_template.dart';
import '../repositories/decision_repository.dart';
import '../services/gemini_decisions_service.dart';
import '../services/image_input_service.dart';
import '../widgets/media_mode_selector.dart';
import '../widgets/question_detail_dialog.dart';
import 'compare_responses_screen.dart';
import 'image_crop_screen.dart';
import 'result_screen.dart';
import 'template_builder_screen.dart';

class RunDecisionScreen extends StatefulWidget {
  final DecisionTemplate template;
  final DecisionRepository repository;
  final GeminiDecisionsService decisionsService;
  final ImageInputService imageInputService;
  final List<DecisionOutcome> initialTemplateHistory;
  final Future<void> Function() onOpenApiSettings;
  final ValueChanged<DecisionTemplate>? onTemplateUpdated;
  final ValueChanged<String>? onTemplateDeleted;
  final ValueChanged<DecisionOutcome>? onOutcomeSaved;
  final ValueChanged<DecisionOutcome>? onOutcomeDeleted;
  final bool isMarketPreview;
  final bool isMarketSaved;
  final Future<void> Function()? onSaveMarketTemplate;

  const RunDecisionScreen({
    super.key,
    required this.template,
    required this.repository,
    required this.decisionsService,
    required this.imageInputService,
    this.initialTemplateHistory = const <DecisionOutcome>[],
    required this.onOpenApiSettings,
    this.onTemplateUpdated,
    this.onTemplateDeleted,
    this.onOutcomeSaved,
    this.onOutcomeDeleted,
    this.isMarketPreview = false,
    this.isMarketSaved = false,
    this.onSaveMarketTemplate,
  });

  @override
  State<RunDecisionScreen> createState() => _RunDecisionScreenState();
}

class _RunDecisionScreenState extends State<RunDecisionScreen> {
  final TextEditingController _textController = TextEditingController();

  late DecisionTemplate _template;
  late MediaType _activeMediaType;
  late List<DecisionOutcome> _templateHistory;
  late bool _isMarketSaved;

  PickedImageData? _pickedImage;
  bool _isDeciding = false;
  String? _errorBanner;
  bool _errorNeedsApiKey = false;

  bool get _canDecide {
    if (_isDeciding) return false;
    if (_activeMediaType == MediaType.image) {
      return _pickedImage != null;
    }
    return _textController.text.trim().isNotEmpty;
  }

  @override
  void initState() {
    super.initState();
    _template = widget.template;
    _activeMediaType =
        _template.mediaType.isAvailable ? _template.mediaType : MediaType.text;
    _templateHistory = List<DecisionOutcome>.from(widget.initialTemplateHistory);
    _isMarketSaved = widget.isMarketSaved;
    _textController.addListener(_onInputChanged);
  }

  @override
  void dispose() {
    _textController.removeListener(_onInputChanged);
    _textController.dispose();
    super.dispose();
  }

  void _onInputChanged() {
    if (mounted) {
      setState(() {
        if (_errorBanner != null) _errorBanner = null;
      });
    }
  }

  Future<void> _openEditTemplate() async {
    final result = await Navigator.push<TemplateBuilderResult>(
      context,
      MaterialPageRoute<TemplateBuilderResult>(
        builder: (_) => TemplateBuilderScreen(existingTemplate: _template),
      ),
    );

    if (result == null || !mounted) return;

    if (result.deletedTemplateId != null) {
      await widget.repository.deleteTemplate(result.deletedTemplateId!);
      widget.onTemplateDeleted?.call(result.deletedTemplateId!);
      if (mounted) {
        Navigator.pop(context);
      }
      return;
    }

    final saved = result.savedTemplate;
    if (saved != null) {
      await widget.repository.saveTemplate(saved);
      widget.onTemplateUpdated?.call(saved);
      if (!mounted) return;
      setState(() {
        _template = saved;
        _activeMediaType =
            saved.mediaType.isAvailable ? saved.mediaType : MediaType.text;
      });
    }
  }

  Future<void> _confirmDeleteTemplate() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Template?'),
        content: Text(
          'Remove "${_template.name}" from your saved templates? Existing decision history will stay intact.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              foregroundColor: Theme.of(context).colorScheme.onError,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    await widget.repository.deleteTemplate(_template.id);
    widget.onTemplateDeleted?.call(_template.id);
    if (mounted) {
      Navigator.pop(context);
    }
  }

  Future<void> _openQuestionDetail(
    int questionIndex, {
    bool startInEditMode = false,
  }) async {
    if (questionIndex < 0 || questionIndex >= _template.questions.length) {
      return;
    }
    final originalTemplate = _template;
    final originalQuestion = _template.questions[questionIndex];

    final result = await QuestionDetailDialog.show(
      context,
      question: originalQuestion,
      questionIndex: questionIndex,
      totalQuestions: _template.questions.length,
      startInEditMode: startInEditMode,
    );

    if (result == null || !mounted) return;

    try {
      if (result.deleted) {
        if (_template.questions.length <= 1) return;
        final updatedQuestions =
            List<DecisionQuestion>.from(_template.questions)
              ..removeAt(questionIndex);
        final updatedTemplate =
            _template.copyWith(questions: updatedQuestions);
        if (!widget.isMarketPreview || _isMarketSaved) {
          await widget.repository.saveTemplate(updatedTemplate);
          widget.onTemplateUpdated?.call(updatedTemplate);
        }
        if (!mounted) return;
        setState(() => _template = updatedTemplate);

        final messenger = ScaffoldMessenger.of(context);
        messenger.hideCurrentSnackBar();
        messenger.showSnackBar(
          SnackBar(
            content: Text('Deleted "${originalQuestion.title}".'),
            action: SnackBarAction(
              label: 'Undo',
              onPressed: () async {
                try {
                  if (!widget.isMarketPreview || _isMarketSaved) {
                    await widget.repository.saveTemplate(originalTemplate);
                    widget.onTemplateUpdated?.call(originalTemplate);
                  }
                  if (!mounted) return;
                  setState(() => _template = originalTemplate);
                } catch (e) {
                  if (!mounted) return;
                  setState(() {
                    _errorBanner = 'Could not restore question: $e';
                  });
                }
              },
            ),
          ),
        );
        return;
      }

      final updatedQuestion = result.updatedQuestion;
      if (updatedQuestion != null) {
        final updatedQuestions =
            List<DecisionQuestion>.from(_template.questions);
        updatedQuestions[questionIndex] = updatedQuestion;
        final updatedTemplate =
            _template.copyWith(questions: updatedQuestions);
        if (!widget.isMarketPreview || _isMarketSaved) {
          await widget.repository.saveTemplate(updatedTemplate);
          widget.onTemplateUpdated?.call(updatedTemplate);
        }
        if (!mounted) return;
        setState(() => _template = updatedTemplate);

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Updated "${updatedQuestion.title}".')),
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorBanner = 'Could not update template question: $e';
      });
    }
  }

  void _openCompare() {
    if (_templateHistory.length < 2) return;
    Navigator.push<void>(
      context,
      MaterialPageRoute<void>(
        builder: (_) => CompareResponsesScreen(
          templateName: _template.name,
          prompt: _template.prompt,
          outcomes: _templateHistory,
        ),
      ),
    );
  }

  Future<void> _pickImage({required bool fromCamera}) async {
    try {
      final picked = fromCamera
          ? await widget.imageInputService.captureFromCamera()
          : await widget.imageInputService.pickFromGallery();

      if (picked == null || !mounted) return;
      await _openTrimFlow(picked);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorBanner = 'Unable to access image: $e';
      });
    }
  }

  Future<void> _openTrimFlow(PickedImageData source) async {
    final resultBytes = await Navigator.push<Uint8List>(
      context,
      MaterialPageRoute<Uint8List>(
        builder: (_) => ImageTrimScreen(
          imageBytes: source.bytes,
          fileName: source.fileName,
        ),
      ),
    );

    if (resultBytes == null || !mounted) return;

    final PickedImageData finalImage;
    if (identical(resultBytes, source.bytes)) {
      finalImage = source;
    } else {
      finalImage = await widget.imageInputService.compressBytes(
        bytes: resultBytes,
        fileName: source.fileName,
      );
    }

    if (!mounted) return;
    setState(() {
      _pickedImage = finalImage;
      _errorBanner = null;
    });
  }

  Future<void> _runDecision() async {
    if (!_canDecide) return;

    FocusScope.of(context).unfocus();
    setState(() {
      _isDeciding = true;
      _errorBanner = null;
      _errorNeedsApiKey = false;
    });

    final effectiveTemplate = _template.mediaType == _activeMediaType
        ? _template
        : _template.copyWith(mediaType: _activeMediaType);

    try {
      final pickedBytes =
          _activeMediaType == MediaType.image ? _pickedImage?.bytes : null;
      final outcome = await widget.decisionsService.evaluate(
        template: effectiveTemplate,
        textInput: _textController.text,
        imageBytes: pickedBytes,
      );

      DecisionOutcome outcomeToSave = outcome;
      if (pickedBytes != null && pickedBytes.isNotEmpty) {
        final previewBytes =
            await widget.imageInputService.createHistoryPreviewBytes(
          pickedBytes,
        );
        outcomeToSave = outcome.copyWith(
          imageBase64: base64Encode(previewBytes),
        );
      }

      await widget.repository.saveOutcome(outcomeToSave);
      widget.onOutcomeSaved?.call(outcomeToSave);

      final nextHistory = <DecisionOutcome>[
        outcomeToSave,
        ..._templateHistory.where((o) => o.id != outcomeToSave.id),
      ];

      if (!mounted) return;
      setState(() {
        _isDeciding = false;
        _templateHistory = nextHistory;
      });

      final action = await Navigator.push<ResultAction>(
        context,
        MaterialPageRoute<ResultAction>(
          builder: (_) => ResultScreen(
            outcome: outcomeToSave,
            imagePreviewBytes: pickedBytes,
            templateHistory: nextHistory,
            allowDelete: true,
          ),
        ),
      );

      if (!mounted) return;
      if (action == ResultAction.delete) {
        await widget.repository.deleteOutcome(outcomeToSave.id);
        widget.onOutcomeDeleted?.call(outcomeToSave);
        setState(() {
          _templateHistory =
              _templateHistory.where((o) => o.id != outcomeToSave.id).toList();
        });
      } else if (action == ResultAction.done) {
        setState(() {
          _textController.clear();
          _pickedImage = null;
        });
      }
    } on GeminiDecisionException catch (e) {
      if (!mounted) return;
      setState(() {
        _isDeciding = false;
        _errorBanner = e.message;
        _errorNeedsApiKey = e.isMissingApiKey;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isDeciding = false;
        _errorBanner = 'Unexpected error while deciding: $e';
        _errorNeedsApiKey = false;
      });
    }
  }

  Future<void> _handleSaveMarket() async {
    if (widget.onSaveMarketTemplate == null || _isMarketSaved) return;
    await widget.onSaveMarketTemplate!();
    if (!mounted) return;
    setState(() => _isMarketSaved = true);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Saved "${_template.name}" to your Templates.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          _template.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        actions: [
          if (widget.isMarketPreview && widget.onSaveMarketTemplate != null)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: FilledButton.tonalIcon(
                onPressed: _isMarketSaved ? null : _handleSaveMarket,
                style: FilledButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                ),
                icon: Icon(
                  _isMarketSaved
                      ? Icons.check_rounded
                      : Icons.bookmark_add_outlined,
                  size: 16,
                ),
                label: Text(_isMarketSaved ? 'Saved' : 'Save'),
              ),
            )
          else ...[
            IconButton(
              tooltip: 'Edit template',
              onPressed: _openEditTemplate,
              icon: const Icon(Icons.tune_rounded),
            ),
            IconButton(
              tooltip: 'Delete template',
              onPressed: _confirmDeleteTemplate,
              icon: Icon(
                Icons.delete_outline_rounded,
                color: colorScheme.error,
              ),
            ),
          ],
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 110),
        children: [
          _TemplateSummaryCard(
            template: _template,
            activeMediaType: _activeMediaType,
            savedRunCount: _templateHistory.length,
            onCompareRuns: _openCompare,
            onMediaTypeChanged: (next) {
              setState(() {
                _activeMediaType = next;
                _errorBanner = null;
              });
            },
            onTapQuestion: (index) => _openQuestionDetail(index),
          ),
          const SizedBox(height: 14),
          _DecisionInputCard(
            mediaType: _activeMediaType,
            textController: _textController,
            pickedImage: _pickedImage,
            onTakePhoto: () => _pickImage(fromCamera: true),
            onPickGallery: () => _pickImage(fromCamera: false),
            onTrimImage:
                _pickedImage != null ? () => _openTrimFlow(_pickedImage!) : null,
            onClearImage: () => setState(() => _pickedImage = null),
          ),
          if (_errorBanner != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: colorScheme.errorContainer,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.error_outline_rounded,
                    size: 20,
                    color: colorScheme.onErrorContainer,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _errorBanner!,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colorScheme.onErrorContainer,
                          ),
                        ),
                        if (_errorNeedsApiKey) ...[
                          const SizedBox(height: 8),
                          FilledButton.tonalIcon(
                            onPressed: () async {
                              await widget.onOpenApiSettings();
                              if (mounted &&
                                  widget.decisionsService.hasApiKey) {
                                setState(() {
                                  _errorBanner = null;
                                  _errorNeedsApiKey = false;
                                });
                              }
                            },
                            style: FilledButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                            ),
                            icon: const Icon(Icons.key_rounded, size: 16),
                            label: const Text('Set API Key'),
                          ),
                        ],
                      ],
                    ),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                    onPressed: () => setState(() {
                      _errorBanner = null;
                      _errorNeedsApiKey = false;
                    }),
                    icon: Icon(
                      Icons.close_rounded,
                      size: 18,
                      color: colorScheme.onErrorContainer,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
          decoration: BoxDecoration(
            color: colorScheme.surface,
            border: Border(
              top: BorderSide(color: colorScheme.outlineVariant),
            ),
          ),
          child: FilledButton(
            onPressed: _canDecide ? _runDecision : null,
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(54),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            child: _isDeciding
                ? Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          color: colorScheme.onPrimary,
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Text('Scoring options...'),
                    ],
                  )
                : const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.auto_awesome_rounded),
                      SizedBox(width: 8),
                      Text(
                        'Decide Now',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

class _TemplateSummaryCard extends StatelessWidget {
  final DecisionTemplate template;
  final MediaType activeMediaType;
  final int savedRunCount;
  final VoidCallback onCompareRuns;
  final ValueChanged<MediaType> onMediaTypeChanged;
  final ValueChanged<int> onTapQuestion;

  const _TemplateSummaryCard({
    required this.template,
    required this.activeMediaType,
    required this.savedRunCount,
    required this.onCompareRuns,
    required this.onMediaTypeChanged,
    required this.onTapQuestion,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: InkWell(
                  onTap: template.isMultiQuestion
                      ? null
                      : () => onTapQuestion(0),
                  borderRadius: BorderRadius.circular(8),
                  child: Text(
                    template.isMultiQuestion
                        ? '${template.name} (${template.questions.length} questions)'
                        : template.prompt,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              if (savedRunCount >= 2)
                FilledButton.tonalIcon(
                  onPressed: onCompareRuns,
                  style: FilledButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                  ),
                  icon: const Icon(Icons.compare_arrows_rounded, size: 16),
                  label: Text('Compare ($savedRunCount)'),
                ),
            ],
          ),
          if (template.isMultiQuestion) ...[
            const SizedBox(height: 10),
            ...List<Widget>.generate(template.questions.length, (i) {
              final q = template.questions[i];
              final previewOptions = q.effectiveOptions;
              return Padding(
                padding: EdgeInsets.only(
                  bottom: i < template.questions.length - 1 ? 8 : 0,
                ),
                child: Material(
                  color: colorScheme.surface,
                  borderRadius: BorderRadius.circular(12),
                  child: InkWell(
                    onTap: () => onTapQuestion(i),
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: colorScheme.outlineVariant),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Container(
                            width: 22,
                            height: 22,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: colorScheme.primaryContainer,
                              shape: BoxShape.circle,
                            ),
                            child: Text(
                              '${i + 1}',
                              style: theme.textTheme.labelSmall?.copyWith(
                                fontWeight: FontWeight.w800,
                                color: colorScheme.onPrimaryContainer,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        q.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: theme.textTheme.labelLarge
                                            ?.copyWith(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      q.questionType == QuestionType.trueFalse
                                          ? 'True / False'
                                          : '${q.questionType.shortLabel} • ${previewOptions.length}',
                                      style:
                                          theme.textTheme.labelSmall?.copyWith(
                                        color: colorScheme.onSurfaceVariant,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  q.prompt,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: colorScheme.onSurfaceVariant,
                                  ),
                                ),
                                if (q.questionType !=
                                        QuestionType.trueFalse &&
                                    previewOptions.isNotEmpty) ...[
                                  const SizedBox(height: 6),
                                  Wrap(
                                    spacing: 4,
                                    runSpacing: 4,
                                    children: [
                                      ...previewOptions.take(3).map(
                                            (opt) => Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 7,
                                                vertical: 2,
                                              ),
                                              decoration: BoxDecoration(
                                                color: colorScheme
                                                    .surfaceContainerLow,
                                                borderRadius:
                                                    BorderRadius.circular(999),
                                                border: Border.all(
                                                  color: colorScheme
                                                      .outlineVariant,
                                                ),
                                              ),
                                              child: Text(
                                                opt,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: theme
                                                    .textTheme.labelSmall
                                                    ?.copyWith(
                                                  fontSize: 10,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ),
                                          ),
                                      if (previewOptions.length > 3)
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 7,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color:
                                                colorScheme.secondaryContainer,
                                            borderRadius:
                                                BorderRadius.circular(999),
                                          ),
                                          child: Text(
                                            '+${previewOptions.length - 3} more',
                                            style: theme.textTheme.labelSmall
                                                ?.copyWith(
                                              fontSize: 10,
                                              fontWeight: FontWeight.w700,
                                              color: colorScheme
                                                  .onSecondaryContainer,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(width: 4),
                          Icon(
                            Icons.chevron_right_rounded,
                            size: 18,
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }),
          ] else ...[
            Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () => onTapQuestion(0),
                borderRadius: BorderRadius.circular(12),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (template.rubric != null &&
                          template.rubric!.trim().isNotEmpty) ...[
                        Text(
                          'Criteria: ${template.rubric!}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 8),
                      ] else
                        const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          ...template.effectiveOptions.take(12).map(
                                (opt) => Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: colorScheme.surface,
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(
                                      color: colorScheme.outlineVariant,
                                    ),
                                  ),
                                  child: Text(
                                    opt,
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ),
                          if (template.effectiveOptions.length > 12)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: colorScheme.secondaryContainer,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                '+${template.effectiveOptions.length - 12} more',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: colorScheme.onSecondaryContainer,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
          const SizedBox(height: 14),
          MediaModeSelector(
            selected: activeMediaType,
            onChanged: onMediaTypeChanged,
            compact: true,
          ),
        ],
      ),
    );
  }
}

class _DecisionInputCard extends StatelessWidget {
  final MediaType mediaType;
  final TextEditingController textController;
  final PickedImageData? pickedImage;
  final VoidCallback onTakePhoto;
  final VoidCallback onPickGallery;
  final VoidCallback? onTrimImage;
  final VoidCallback onClearImage;

  const _DecisionInputCard({
    required this.mediaType,
    required this.textController,
    required this.pickedImage,
    required this.onTakePhoto,
    required this.onPickGallery,
    required this.onTrimImage,
    required this.onClearImage,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    if (mediaType == MediaType.text) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: colorScheme.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: colorScheme.outlineVariant),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'What is the situation?',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: textController,
              maxLines: 6,
              minLines: 4,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                hintText:
                    'Add details, constraints, or how you feel right now...',
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Attach a Picture',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10),
          if (pickedImage == null)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
              decoration: BoxDecoration(
                color: colorScheme.surfaceContainerLow,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: colorScheme.outlineVariant),
              ),
              child: Column(
                children: [
                  Icon(
                    Icons.add_a_photo_outlined,
                    size: 36,
                    color: colorScheme.primary,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Snap a photo or choose from your gallery',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      FilledButton.tonalIcon(
                        onPressed: onTakePhoto,
                        icon: const Icon(Icons.photo_camera_outlined, size: 18),
                        label: const Text('Camera'),
                      ),
                      const SizedBox(width: 10),
                      OutlinedButton.icon(
                        onPressed: onPickGallery,
                        icon:
                            const Icon(Icons.photo_library_outlined, size: 18),
                        label: const Text('Gallery'),
                      ),
                    ],
                  ),
                ],
              ),
            )
          else
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Stack(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: Image.memory(
                        pickedImage!.bytes,
                        height: 210,
                        width: double.infinity,
                        fit: BoxFit.cover,
                      ),
                    ),
                    Positioned(
                      top: 8,
                      right: 8,
                      child: IconButton.filledTonal(
                        tooltip: 'Remove picture',
                        onPressed: onClearImage,
                        icon: const Icon(Icons.close_rounded, size: 18),
                      ),
                    ),
                    Positioned(
                      bottom: 8,
                      left: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.65),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          'JPEG • ${pickedImage!.formattedSize}',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 4,
                  runSpacing: 4,
                  children: [
                    if (onTrimImage != null)
                      TextButton.icon(
                        onPressed: onTrimImage,
                        icon: const Icon(Icons.crop_rounded, size: 18),
                        label: const Text('Trim'),
                      ),
                    TextButton.icon(
                      onPressed: onTakePhoto,
                      icon: const Icon(Icons.photo_camera_outlined, size: 18),
                      label: const Text('Retake'),
                    ),
                    TextButton.icon(
                      onPressed: onPickGallery,
                      icon: const Icon(Icons.photo_library_outlined, size: 18),
                      label: const Text('Change Photo'),
                    ),
                  ],
                ),
              ],
            ),
          const SizedBox(height: 12),
          TextField(
            controller: textController,
            maxLines: 3,
            minLines: 1,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Add a quick note (optional)',
              hintText: 'e.g., Prefer casual, under \$40',
            ),
          ),
        ],
      ),
    );
  }
}
