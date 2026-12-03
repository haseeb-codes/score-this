import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../models/decision_outcome.dart';
import '../models/decision_template.dart';
import '../repositories/decision_repository.dart';
import '../repositories/firebase_decision_repository.dart';
import '../repositories/local_decision_repository.dart';
import '../services/gemini_decisions_service.dart';
import '../services/image_input_service.dart';
import '../widgets/json_template_import_sheet.dart';
import '../widgets/media_mode_selector.dart';
import '../widgets/question_detail_dialog.dart';
import '../widgets/storage_settings_sheet.dart';
import 'compare_responses_screen.dart';
import 'image_crop_screen.dart';
import 'result_screen.dart';
import 'template_builder_screen.dart';

class HomeDecideScreen extends StatefulWidget {
  final LocalDecisionRepository localRepository;
  final FirebaseDecisionRepository firebaseRepository;
  final StorageMode initialStorageMode;
  final GeminiDecisionsService decisionsService;
  final ImageInputService imageInputService;

  const HomeDecideScreen({
    super.key,
    required this.localRepository,
    required this.firebaseRepository,
    required this.initialStorageMode,
    required this.decisionsService,
    required this.imageInputService,
  });

  @override
  State<HomeDecideScreen> createState() => _HomeDecideScreenState();
}

class _HomeDecideScreenState extends State<HomeDecideScreen> {
  final TextEditingController _textController = TextEditingController();

  late StorageMode _storageMode;
  List<DecisionTemplate> _templates = <DecisionTemplate>[];
  List<DecisionOutcome> _allHistory = <DecisionOutcome>[];
  DecisionTemplate? _selectedTemplate;
  MediaType _activeMediaType = MediaType.text;

  PickedImageData? _pickedImage;
  bool _isLoadingData = true;
  bool _isDeciding = false;
  String? _errorBanner;
  bool _errorNeedsApiKey = false;

  List<DecisionOutcome> get _recentHistory =>
      _allHistory.length > 5 ? _allHistory.sublist(0, 5) : _allHistory;

  List<DecisionOutcome> _historyForTemplate(String templateId) {
    return _allHistory
        .where((o) => o.templateId == templateId)
        .toList();
  }

  DecisionRepository get _activeRepository =>
      _storageMode == StorageMode.firebase
          ? widget.firebaseRepository
          : widget.localRepository;

  bool get _canDecide {
    if (_isDeciding || _selectedTemplate == null) return false;
    if (_activeMediaType == MediaType.image) {
      return _pickedImage != null;
    }
    return _textController.text.trim().isNotEmpty;
  }

  @override
  void initState() {
    super.initState();
    _storageMode = widget.initialStorageMode;
    _textController.addListener(_onInputChanged);
    _loadData();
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

  Future<void> _loadData({String? preferredTemplateId}) async {
    setState(() {
      _isLoadingData = true;
      _errorBanner = null;
    });

    try {
      final templates = await _activeRepository.getTemplates();
      final history = await _activeRepository.getHistory(limit: 50);

      if (!mounted) return;
      DecisionTemplate? nextSelected;
      final targetId = preferredTemplateId ?? _selectedTemplate?.id;
      if (targetId != null) {
        for (final t in templates) {
          if (t.id == targetId) {
            nextSelected = t;
            break;
          }
        }
      }
      nextSelected ??= templates.isNotEmpty ? templates.first : null;

      setState(() {
        _templates = templates;
        _allHistory = history;
        _selectedTemplate = nextSelected;
        _activeMediaType = nextSelected != null &&
                nextSelected.mediaType.isAvailable
            ? nextSelected.mediaType
            : MediaType.text;
        _isLoadingData = false;
      });
    } catch (e) {
      if (!mounted) return;
      if (_storageMode == StorageMode.firebase) {
        // Gracefully fall back to Local Storage if cloud fetch fails.
        _storageMode = StorageMode.local;
        await widget.localRepository.setSavedStorageMode(StorageMode.local);
        final localTemplates = await widget.localRepository.getTemplates();
        final localHistory = await widget.localRepository.getHistory(limit: 50);
        if (!mounted) return;
        setState(() {
          _templates = localTemplates;
          _allHistory = localHistory;
          _selectedTemplate =
              localTemplates.isNotEmpty ? localTemplates.first : null;
          _activeMediaType = _selectedTemplate?.mediaType ?? MediaType.text;
          _isLoadingData = false;
          _errorBanner =
              'Switched back to Local Storage because Firebase Sync could not load: $e';
        });
      } else {
        setState(() {
          _isLoadingData = false;
          _errorBanner = 'Could not load templates: $e';
        });
      }
    }
  }

  void _selectTemplate(DecisionTemplate template) {
    setState(() {
      _selectedTemplate = template;
      _activeMediaType =
          template.mediaType.isAvailable ? template.mediaType : MediaType.text;
      _errorBanner = null;
    });
  }

  Future<void> _openTemplateBuilder({DecisionTemplate? existing}) async {
    final result = await Navigator.push<TemplateBuilderResult>(
      context,
      MaterialPageRoute<TemplateBuilderResult>(
        builder: (_) => TemplateBuilderScreen(existingTemplate: existing),
      ),
    );

    if (result == null) return;

    if (result.deletedTemplateId != null) {
      await _activeRepository.deleteTemplate(result.deletedTemplateId!);
      await _loadData();
      return;
    }

    if (result.importedTemplates != null &&
        result.importedTemplates!.isNotEmpty) {
      await _saveImportedTemplates(result.importedTemplates!);
      return;
    }

    final saved = result.savedTemplate;
    if (saved != null) {
      await _activeRepository.saveTemplate(saved);
      await _loadData(preferredTemplateId: saved.id);
    }
  }

  Future<void> _confirmDeleteTemplate(DecisionTemplate template) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Template?'),
        content: Text(
          'Remove "${template.name}" from your saved templates? Existing decision history will stay intact.',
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

    await _activeRepository.deleteTemplate(template.id);
    await _loadData();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Deleted "${template.name}".')),
    );
  }

  Future<void> _openQuestionDetail(
    DecisionTemplate template,
    int questionIndex, {
    bool startInEditMode = false,
  }) async {
    if (questionIndex < 0 || questionIndex >= template.questions.length) return;
    final originalQuestion = template.questions[questionIndex];

    final result = await QuestionDetailDialog.show(
      context,
      question: originalQuestion,
      questionIndex: questionIndex,
      totalQuestions: template.questions.length,
      startInEditMode: startInEditMode,
    );

    if (result == null || !mounted) return;

    final repo = _activeRepository;
    try {
      if (result.deleted) {
        if (template.questions.length <= 1) return;
        final updatedQuestions = List<DecisionQuestion>.from(template.questions)
          ..removeAt(questionIndex);
        final updatedTemplate = template.copyWith(questions: updatedQuestions);
        await repo.saveTemplate(updatedTemplate);
        await _loadData(preferredTemplateId: updatedTemplate.id);
        if (!mounted) return;

        final messenger = ScaffoldMessenger.of(context);
        messenger.hideCurrentSnackBar();
        messenger.showSnackBar(
          SnackBar(
            content: Text('Deleted "${originalQuestion.title}".'),
            action: SnackBarAction(
              label: 'Undo',
              onPressed: () async {
                try {
                  await repo.saveTemplate(template);
                  if (!mounted) return;
                  await _loadData(preferredTemplateId: template.id);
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
            List<DecisionQuestion>.from(template.questions);
        updatedQuestions[questionIndex] = updatedQuestion;
        final updatedTemplate = template.copyWith(questions: updatedQuestions);
        await repo.saveTemplate(updatedTemplate);
        await _loadData(preferredTemplateId: updatedTemplate.id);
        if (!mounted) return;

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

  Future<void> _confirmDeleteOutcome(DecisionOutcome outcome) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Decision?'),
        content: Text(
          'Remove "${outcome.headlineSummary}" (${outcome.templateName}) from your recent decisions?',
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
    await _deleteOutcome(outcome);
  }

  Future<void> _deleteOutcome(DecisionOutcome outcome) async {
    final repo = _activeRepository;
    try {
      await repo.deleteOutcome(outcome.id);
      final updatedHistory = await repo.getHistory(limit: 50);
      if (!mounted) return;
      setState(() {
        _allHistory = updatedHistory;
        _errorBanner = null;
      });

      final messenger = ScaffoldMessenger.of(context);
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(
        SnackBar(
          content: const Text('Deleted recent decision.'),
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () async {
              try {
                await repo.saveOutcome(outcome);
                if (!mounted) return;
                final restored = await _activeRepository.getHistory(limit: 50);
                if (!mounted) return;
                setState(() {
                  _allHistory = restored;
                });
              } catch (e) {
                if (!mounted) return;
                setState(() {
                  _errorBanner = 'Could not restore decision: $e';
                });
              }
            },
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorBanner = 'Could not delete decision: $e';
      });
    }
  }

  Future<void> _confirmClearHistory() async {
    final count = _allHistory.length;
    if (count == 0) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear Recent Decisions?'),
        content: Text(
          'Remove all $count saved ${count == 1 ? 'decision' : 'decisions'} from your history? This cannot be undone.',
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
            child: const Text('Clear All'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    try {
      await _activeRepository.clearHistory();
      if (!mounted) return;
      setState(() {
        _allHistory = <DecisionOutcome>[];
        _errorBanner = null;
      });
      final messenger = ScaffoldMessenger.of(context);
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(
        const SnackBar(content: Text('Cleared recent decisions.')),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorBanner = 'Could not clear recent decisions: $e';
      });
    }
  }

  Future<void> _openRecentOutcome(DecisionOutcome outcome) async {
    final action = await Navigator.push<ResultAction>(
      context,
      MaterialPageRoute<ResultAction>(
        builder: (_) => ResultScreen(
          outcome: outcome,
          templateHistory: _historyForTemplate(outcome.templateId),
          allowDelete: true,
        ),
      ),
    );

    if (!mounted) return;
    if (action == ResultAction.delete) {
      await _deleteOutcome(outcome);
    }
  }

  Future<void> _openJsonImportFromHome() async {
    final result = await JsonTemplateImportSheet.show(
      context,
      allowFormFill: false,
    );

    if (result == null) return;
    final imported = result.bulkTemplates;
    if (imported != null && imported.isNotEmpty) {
      await _saveImportedTemplates(imported);
    }
  }

  Future<void> _saveImportedTemplates(List<DecisionTemplate> templates) async {
    for (final template in templates) {
      await _activeRepository.saveTemplate(template);
    }
    await _loadData(preferredTemplateId: templates.first.id);
    if (!mounted) return;
    final count = templates.length;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          count == 1
              ? 'Imported "${templates.first.name}" from JSON.'
              : 'Imported $count templates from JSON.',
        ),
      ),
    );
  }

  void _openCompareForTemplate(DecisionTemplate template) {
    final runs = _historyForTemplate(template.id);
    if (runs.length < 2) return;
    Navigator.push<void>(
      context,
      MaterialPageRoute<void>(
        builder: (_) => CompareResponsesScreen(
          templateName: template.name,
          prompt: template.prompt,
          outcomes: runs,
        ),
      ),
    );
  }

  Future<void> _openStorageSettings() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: false,
      builder: (_) => StorageSettingsSheet(
        currentMode: _storageMode,
        firebaseStatus: widget.firebaseRepository.getStatus(),
        onSwitchMode: _handleSwitchStorageMode,
        initialCustomApiKey: widget.localRepository.getCustomApiKey(),
        hasEnvApiKey: widget.decisionsService.hasEnvApiKey,
        onSaveApiKey: (apiKey) async {
          await widget.localRepository.setCustomApiKey(apiKey);
          if (mounted) {
            setState(() {
              if (widget.decisionsService.hasApiKey && _errorNeedsApiKey) {
                _errorBanner = null;
                _errorNeedsApiKey = false;
              }
            });
          }
        },
      ),
    );
    if (mounted) {
      setState(() {});
    }
  }

  Future<String?> _handleSwitchStorageMode(StorageMode targetMode) async {
    if (targetMode == StorageMode.local) {
      await widget.localRepository.setSavedStorageMode(StorageMode.local);
      if (mounted) {
        setState(() => _storageMode = StorageMode.local);
      }
      await _loadData();
      return null;
    }

    try {
      await widget.firebaseRepository.syncFromLocal(widget.localRepository);
      await widget.localRepository.setSavedStorageMode(StorageMode.firebase);
      if (mounted) {
        setState(() => _storageMode = StorageMode.firebase);
      }
      await _loadData();
      return null;
    } on FirebaseNotConfiguredException catch (e) {
      return e.message;
    } catch (e) {
      return 'Could not enable Firebase Sync: $e';
    }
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
    final template = _selectedTemplate;
    if (template == null || !_canDecide) return;

    FocusScope.of(context).unfocus();
    setState(() {
      _isDeciding = true;
      _errorBanner = null;
      _errorNeedsApiKey = false;
    });

    final effectiveTemplate = template.mediaType == _activeMediaType
        ? template
        : template.copyWith(mediaType: _activeMediaType);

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

      await _activeRepository.saveOutcome(outcomeToSave);
      final updatedHistory = await _activeRepository.getHistory(limit: 50);

      if (!mounted) return;
      setState(() {
        _isDeciding = false;
        _allHistory = updatedHistory;
      });

      final templateHistory = _historyForTemplate(outcomeToSave.templateId);
      final action = await Navigator.push<ResultAction>(
        context,
        MaterialPageRoute<ResultAction>(
          builder: (_) => ResultScreen(
            outcome: outcomeToSave,
            imagePreviewBytes: pickedBytes,
            templateHistory: templateHistory,
            allowDelete: true,
          ),
        ),
      );

      if (!mounted) return;
      if (action == ResultAction.delete) {
        await _deleteOutcome(outcomeToSave);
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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Help Me Decide',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        actions: [
          IconButton(
            tooltip: widget.decisionsService.hasApiKey
                ? 'Gemini API key configured'
                : 'Add Gemini API key',
            onPressed: _openStorageSettings,
            icon: Stack(
              clipBehavior: Clip.none,
              children: [
                Icon(
                  Icons.key_rounded,
                  color: widget.decisionsService.hasApiKey
                      ? colorScheme.primary
                      : colorScheme.onSurfaceVariant,
                ),
                if (!widget.decisionsService.hasApiKey)
                  Positioned(
                    right: -2,
                    top: -2,
                    child: Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: colorScheme.error,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: InkWell(
              onTap: _openStorageSettings,
              borderRadius: BorderRadius.circular(999),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: _storageMode == StorageMode.firebase
                      ? colorScheme.primaryContainer
                      : colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: _storageMode == StorageMode.firebase
                        ? colorScheme.primary.withValues(alpha: 0.4)
                        : colorScheme.outlineVariant,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      _storageMode == StorageMode.firebase
                          ? Icons.cloud_done_outlined
                          : Icons.storage_rounded,
                      size: 16,
                      color: _storageMode == StorageMode.firebase
                          ? colorScheme.onPrimaryContainer
                          : colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      _storageMode.badgeLabel,
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: _storageMode == StorageMode.firebase
                            ? colorScheme.onPrimaryContainer
                            : colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
      body: _isLoadingData
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: () => _loadData(),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 110),
                children: [
                  Row(
                    children: [
                      Text(
                        'Templates',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const Spacer(),
                      OutlinedButton.icon(
                        onPressed: _openJsonImportFromHome,
                        style: OutlinedButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                        ),
                        icon: const Icon(Icons.data_object_rounded, size: 17),
                        label: const Text('JSON'),
                      ),
                      const SizedBox(width: 8),
                      FilledButton.tonalIcon(
                        onPressed: () => _openTemplateBuilder(),
                        style: FilledButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                        ),
                        icon: const Icon(Icons.add_rounded, size: 18),
                        label: const Text('New Template'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  if (_templates.isEmpty)
                    _EmptyTemplatesCard(
                      onCreate: () => _openTemplateBuilder(),
                    )
                  else
                    SizedBox(
                      height: 112,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: _templates.length + 1,
                        separatorBuilder: (_, _) => const SizedBox(width: 10),
                        itemBuilder: (context, index) {
                          if (index == _templates.length) {
                            return _AddTemplateCard(
                              onTap: () => _openTemplateBuilder(),
                            );
                          }
                          final template = _templates[index];
                          final isSelected =
                              _selectedTemplate?.id == template.id;
                          return _TemplatePickerCard(
                            template: template,
                            selected: isSelected,
                            onTap: () => _selectTemplate(template),
                            onEdit: () =>
                                _openTemplateBuilder(existing: template),
                            onDelete: () => _confirmDeleteTemplate(template),
                          );
                        },
                      ),
                    ),
                  const SizedBox(height: 18),
                  if (_selectedTemplate != null) ...[
                    _SelectedTemplateSummaryCard(
                      template: _selectedTemplate!,
                      activeMediaType: _activeMediaType,
                      savedRunCount:
                          _historyForTemplate(_selectedTemplate!.id).length,
                      onCompareRuns: () =>
                          _openCompareForTemplate(_selectedTemplate!),
                      onMediaTypeChanged: (next) {
                        setState(() {
                          _activeMediaType = next;
                          _errorBanner = null;
                        });
                      },
                      onTapQuestion: (index) =>
                          _openQuestionDetail(_selectedTemplate!, index),
                      onEdit: () =>
                          _openTemplateBuilder(existing: _selectedTemplate),
                      onDelete: () =>
                          _confirmDeleteTemplate(_selectedTemplate!),
                    ),
                    const SizedBox(height: 14),
                    _InputCard(
                      mediaType: _activeMediaType,
                      textController: _textController,
                      pickedImage: _pickedImage,
                      onTakePhoto: () => _pickImage(fromCamera: true),
                      onPickGallery: () => _pickImage(fromCamera: false),
                      onTrimImage: _pickedImage != null
                          ? () => _openTrimFlow(_pickedImage!)
                          : null,
                      onClearImage: () => setState(() => _pickedImage = null),
                    ),
                  ],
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
                                    onPressed: _openStorageSettings,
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
                  if (_recentHistory.isNotEmpty) ...[
                    const SizedBox(height: 24),
                    Row(
                      children: [
                        Text(
                          'Recent Decisions',
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                        const Spacer(),
                        TextButton.icon(
                          onPressed: _confirmClearHistory,
                          style: TextButton.styleFrom(
                            foregroundColor: colorScheme.error,
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                          ),
                          icon: const Icon(
                            Icons.delete_sweep_outlined,
                            size: 18,
                          ),
                          label: const Text('Clear All'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ..._recentHistory.map(
                      (outcome) => Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: _RecentOutcomeTile(
                          outcome: outcome,
                          onTap: () => _openRecentOutcome(outcome),
                          onDelete: () => _confirmDeleteOutcome(outcome),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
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

class _TemplatePickerCard extends StatelessWidget {
  final DecisionTemplate template;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _TemplatePickerCard({
    required this.template,
    required this.selected,
    required this.onTap,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return SizedBox(
      width: 196,
      child: Material(
        color: selected
            ? colorScheme.primaryContainer
            : colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: selected
                    ? colorScheme.primary
                    : colorScheme.outlineVariant,
                width: selected ? 1.8 : 1,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      template.mediaType == MediaType.image
                          ? Icons.photo_camera_outlined
                          : Icons.notes_rounded,
                      size: 16,
                      color: selected
                          ? colorScheme.onPrimaryContainer
                          : colorScheme.primary,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        template.isMultiQuestion
                            ? '${template.questions.length} questions'
                            : (template.questionType == QuestionType.trueFalse
                                ? 'True / False'
                                : template.questionType == QuestionType.score
                                    ? 'Score (${template.effectiveOptions.length})'
                                    : '${template.effectiveOptions.length} options'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: selected
                              ? colorScheme.onPrimaryContainer
                              : colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    InkWell(
                      onTap: onEdit,
                      borderRadius: BorderRadius.circular(999),
                      child: Padding(
                        padding: const EdgeInsets.all(2),
                        child: Icon(
                          Icons.edit_outlined,
                          size: 16,
                          color: selected
                              ? colorScheme.onPrimaryContainer
                              : colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    InkWell(
                      onTap: onDelete,
                      borderRadius: BorderRadius.circular(999),
                      child: Padding(
                        padding: const EdgeInsets.all(2),
                        child: Icon(
                          Icons.delete_outline_rounded,
                          size: 16,
                          color: colorScheme.error,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  template.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: selected
                        ? colorScheme.onPrimaryContainer
                        : colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  template.prompt,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: selected
                        ? colorScheme.onPrimaryContainer.withValues(alpha: 0.85)
                        : colorScheme.onSurfaceVariant,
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

class _AddTemplateCard extends StatelessWidget {
  final VoidCallback onTap;

  const _AddTemplateCard({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return SizedBox(
      width: 122,
      child: Material(
        color: colorScheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: colorScheme.outlineVariant),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.add_circle_outline_rounded,
                    color: colorScheme.primary, size: 26),
                const SizedBox(height: 6),
                Text(
                  'New Template',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: colorScheme.primary,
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

class _EmptyTemplatesCard extends StatelessWidget {
  final VoidCallback onCreate;

  const _EmptyTemplatesCard({required this.onCreate});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: Column(
        children: [
          Icon(Icons.dashboard_customize_outlined,
              size: 32, color: colorScheme.primary),
          const SizedBox(height: 8),
          Text(
            'No templates yet',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Create your first reusable decision template to get started.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: onCreate,
            icon: const Icon(Icons.add_rounded),
            label: const Text('Create Template'),
          ),
        ],
      ),
    );
  }
}

class _SelectedTemplateSummaryCard extends StatelessWidget {
  final DecisionTemplate template;
  final MediaType activeMediaType;
  final int savedRunCount;
  final VoidCallback onCompareRuns;
  final ValueChanged<MediaType> onMediaTypeChanged;
  final ValueChanged<int> onTapQuestion;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _SelectedTemplateSummaryCard({
    required this.template,
    required this.activeMediaType,
    required this.savedRunCount,
    required this.onCompareRuns,
    required this.onMediaTypeChanged,
    required this.onTapQuestion,
    required this.onEdit,
    required this.onDelete,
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
                Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: FilledButton.tonalIcon(
                    onPressed: onCompareRuns,
                    style: FilledButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                    ),
                    icon: const Icon(Icons.compare_arrows_rounded, size: 16),
                    label: Text('Compare ($savedRunCount)'),
                  ),
                ),
              IconButton(
                tooltip: 'Edit template',
                visualDensity: VisualDensity.compact,
                onPressed: onEdit,
                icon: const Icon(Icons.tune_rounded, size: 20),
              ),
              IconButton(
                tooltip: 'Delete template',
                visualDensity: VisualDensity.compact,
                onPressed: onDelete,
                icon: Icon(
                  Icons.delete_outline_rounded,
                  size: 20,
                  color: colorScheme.error,
                ),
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

class _InputCard extends StatelessWidget {
  final MediaType mediaType;
  final TextEditingController textController;
  final PickedImageData? pickedImage;
  final VoidCallback onTakePhoto;
  final VoidCallback onPickGallery;
  final VoidCallback? onTrimImage;
  final VoidCallback onClearImage;

  const _InputCard({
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

class _RecentOutcomeTile extends StatelessWidget {
  final DecisionOutcome outcome;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  const _RecentOutcomeTile({
    required this.outcome,
    required this.onTap,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final thumbnailBytes = outcome.imageBytes;

    return Material(
      color: colorScheme.surfaceContainerLowest,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: colorScheme.outlineVariant),
          ),
          child: Row(
            children: [
              if (thumbnailBytes != null) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.memory(
                    thumbnailBytes,
                    width: 44,
                    height: 44,
                    fit: BoxFit.cover,
                    gaplessPlayback: true,
                    errorBuilder: (_, _, _) => Container(
                      width: 44,
                      height: 44,
                      color: colorScheme.surfaceContainerHighest,
                      alignment: Alignment.center,
                      child: Icon(
                        Icons.broken_image_outlined,
                        size: 20,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
              ] else if (outcome.mediaType == MediaType.image) ...[
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  alignment: Alignment.center,
                  child: Icon(
                    Icons.image_outlined,
                    size: 20,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      outcome.headlineSummary,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      outcome.isMultiQuestion
                          ? '${outcome.templateName} • ${outcome.questionOutcomes.length} questions'
                          : outcome.templateName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: colorScheme.primaryContainer,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '${outcome.winningPercentage}%',
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: colorScheme.onPrimaryContainer,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              IconButton(
                tooltip: 'Delete decision',
                visualDensity: VisualDensity.compact,
                onPressed: onDelete,
                icon: Icon(
                  Icons.delete_outline_rounded,
                  size: 20,
                  color: colorScheme.error,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
