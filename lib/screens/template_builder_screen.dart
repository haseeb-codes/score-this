import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/decision_template.dart';
import '../services/template_json_codec.dart';
import '../widgets/json_template_import_sheet.dart';
import '../widgets/media_mode_selector.dart';
import '../widgets/option_list_editor.dart';

class TemplateBuilderResult {
  final DecisionTemplate? savedTemplate;
  final List<DecisionTemplate>? importedTemplates;
  final String? deletedTemplateId;

  const TemplateBuilderResult.saved(this.savedTemplate)
      : importedTemplates = null,
        deletedTemplateId = null;

  const TemplateBuilderResult.imported(this.importedTemplates)
      : savedTemplate = null,
        deletedTemplateId = null;

  const TemplateBuilderResult.deleted(this.deletedTemplateId)
      : savedTemplate = null,
        importedTemplates = null;
}

class _EditableQuestionDraft {
  final String uid;
  String questionId;
  final TextEditingController titleController;
  final TextEditingController promptController;
  final TextEditingController rubricController;
  QuestionType questionType;
  List<String> options;
  Map<String, String>? optionCriteria;
  String? optionsError;

  _EditableQuestionDraft({
    required this.uid,
    required this.questionId,
    required String title,
    required String prompt,
    required String rubric,
    required this.questionType,
    required List<String> options,
    this.optionCriteria,
  })  : titleController = TextEditingController(text: title),
        promptController = TextEditingController(text: prompt),
        rubricController = TextEditingController(text: rubric),
        options = List<String>.from(options);

  void dispose() {
    titleController.dispose();
    promptController.dispose();
    rubricController.dispose();
  }
}

class TemplateBuilderScreen extends StatefulWidget {
  final DecisionTemplate? existingTemplate;

  const TemplateBuilderScreen({
    super.key,
    this.existingTemplate,
  });

  @override
  State<TemplateBuilderScreen> createState() => _TemplateBuilderScreenState();
}

class _TemplateBuilderScreenState extends State<TemplateBuilderScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;

  late MediaType _mediaType;
  final List<_EditableQuestionDraft> _questionDrafts =
      <_EditableQuestionDraft>[];
  int _draftSeed = 0;

  bool get _isEditing => widget.existingTemplate != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existingTemplate;
    _nameController = TextEditingController(text: existing?.name ?? '');
    _mediaType = (existing != null && existing.mediaType.isAvailable)
        ? existing.mediaType
        : MediaType.text;

    if (existing != null && existing.questions.isNotEmpty) {
      _loadQuestionsIntoDrafts(existing.questions);
    } else {
      _questionDrafts.add(
        _EditableQuestionDraft(
          uid: 'draft_${_draftSeed++}',
          questionId: 'decision',
          title: 'Question 1',
          prompt: '',
          rubric: '',
          questionType: QuestionType.multipleChoice,
          options: const <String>['Option 1', 'Option 2'],
        ),
      );
    }
  }

  void _loadQuestionsIntoDrafts(List<DecisionQuestion> questions) {
    for (final d in _questionDrafts) {
      d.dispose();
    }
    _questionDrafts.clear();

    for (var i = 0; i < questions.length; i++) {
      final q = questions[i];
      _questionDrafts.add(
        _EditableQuestionDraft(
          uid: 'draft_${_draftSeed++}',
          questionId: q.id,
          title: q.title,
          prompt: q.prompt,
          rubric: q.rubric ?? '',
          questionType: q.questionType,
          options: q.questionType == QuestionType.trueFalse
              ? const <String>['Option 1', 'Option 2']
              : q.effectiveOptions,
          optionCriteria: q.optionCriteria,
        ),
      );
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    for (final d in _questionDrafts) {
      d.dispose();
    }
    super.dispose();
  }

  void _addQuestion() {
    final nextNum = _questionDrafts.length + 1;
    setState(() {
      _questionDrafts.add(
        _EditableQuestionDraft(
          uid: 'draft_${_draftSeed++}',
          questionId: 'question_$nextNum',
          title: 'Question $nextNum',
          prompt: '',
          rubric: '',
          questionType: QuestionType.trueFalse,
          options: const <String>['Option 1', 'Option 2'],
        ),
      );
    });
  }

  void _removeQuestion(int index) {
    if (_questionDrafts.length <= 1) return;
    setState(() {
      final removed = _questionDrafts.removeAt(index);
      removed.dispose();
    });
  }

  void _moveQuestion(int oldIndex, int newIndex) {
    if (newIndex < 0 || newIndex >= _questionDrafts.length) return;
    setState(() {
      final item = _questionDrafts.removeAt(oldIndex);
      _questionDrafts.insert(newIndex, item);
    });
  }

  Future<void> _openJsonImportSheet() async {
    final result = await JsonTemplateImportSheet.show(
      context,
      allowFormFill: true,
    );

    if (!mounted || result == null) return;

    if (result.bulkTemplates != null && result.bulkTemplates!.isNotEmpty) {
      Navigator.pop(
        context,
        TemplateBuilderResult.imported(result.bulkTemplates!),
      );
      return;
    }

    final imported = result.selectedForForm;
    if (imported == null) return;

    setState(() {
      _nameController.text = imported.name;
      _mediaType =
          imported.mediaType.isAvailable ? imported.mediaType : MediaType.text;
      _loadQuestionsIntoDrafts(imported.questions);
    });

    final qCount = imported.questions.length;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          qCount == 1
              ? 'Loaded "${imported.name}" from JSON.'
              : 'Loaded "${imported.name}" ($qCount questions) from JSON.',
        ),
      ),
    );
  }

  Future<void> _copyCurrentAsJson() async {
    final previewQuestions = <DecisionQuestion>[];
    for (var i = 0; i < _questionDrafts.length; i++) {
      final draft = _questionDrafts[i];
      final cleanedOpts = draft.questionType == QuestionType.trueFalse
          ? DecisionTemplate.trueFalseOptions
          : draft.options
              .map((e) => e.trim())
              .where((e) => e.isNotEmpty)
              .toList();
      previewQuestions.add(
        DecisionQuestion(
          id: draft.questionId,
          title: draft.titleController.text.trim().isEmpty
              ? 'Question ${i + 1}'
              : draft.titleController.text.trim(),
          prompt: draft.promptController.text.trim().isEmpty
              ? 'Which option is best right now?'
              : draft.promptController.text.trim(),
          questionType: draft.questionType,
          options: cleanedOpts.length >= DecisionTemplate.minOptions
              ? cleanedOpts
              : const <String>['Option 1', 'Option 2'],
          optionCriteria: draft.optionCriteria,
          rubric: draft.rubricController.text.trim().isEmpty
              ? null
              : draft.rubricController.text.trim(),
        ),
      );
    }

    final previewTemplate = DecisionTemplate(
      id: widget.existingTemplate?.id ?? 'preview',
      name: _nameController.text.trim().isEmpty
          ? 'Untitled Template'
          : _nameController.text.trim(),
      mediaType: _mediaType,
      questions: previewQuestions,
    );

    final encoded = TemplateJsonCodec.encodeTemplate(previewTemplate);
    await Clipboard.setData(ClipboardData(text: encoded));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Template JSON copied to clipboard.')),
    );
  }

  void _handleSave() {
    for (final draft in _questionDrafts) {
      draft.optionsError = null;
    }

    final formValid = _formKey.currentState?.validate() ?? false;
    var hasOptionErrors = false;
    final builtQuestions = <DecisionQuestion>[];

    for (var i = 0; i < _questionDrafts.length; i++) {
      final draft = _questionDrafts[i];
      List<String> finalOptions;

      if (draft.questionType == QuestionType.trueFalse) {
        finalOptions = DecisionTemplate.trueFalseOptions;
      } else {
        finalOptions = draft.options
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty)
            .toList();

        if (finalOptions.length < DecisionTemplate.minOptions ||
            finalOptions.length > DecisionTemplate.maxOptions) {
          draft.optionsError =
              'Please provide between ${DecisionTemplate.minOptions} and ${DecisionTemplate.maxOptions} non-empty options.';
          hasOptionErrors = true;
          continue;
        }

        final uniqueLower = finalOptions.map((e) => e.toLowerCase()).toSet();
        if (uniqueLower.length != finalOptions.length) {
          draft.optionsError = 'Each option must be unique.';
          hasOptionErrors = true;
          continue;
        }
      }

      final title = draft.titleController.text.trim().isNotEmpty
          ? draft.titleController.text.trim()
          : (_questionDrafts.length == 1 &&
                  _nameController.text.trim().isNotEmpty
              ? _nameController.text.trim()
              : 'Question ${i + 1}');
      final rubricText = draft.rubricController.text.trim();
      final qId = _questionDrafts.length == 1 && draft.questionId == 'decision'
          ? 'decision'
          : _slugifyId(
              draft.questionId.isNotEmpty && draft.questionId != 'decision'
                  ? draft.questionId
                  : title,
              fallback: 'q_${i + 1}',
            );

      builtQuestions.add(
        DecisionQuestion(
          id: qId,
          title: title,
          prompt: draft.promptController.text.trim(),
          questionType: draft.questionType,
          options: finalOptions,
          optionCriteria: draft.optionCriteria,
          rubric: rubricText.isEmpty ? null : rubricText,
        ),
      );
    }

    if (!formValid || hasOptionErrors) {
      setState(() {});
      return;
    }

    final now = DateTime.now();
    final existing = widget.existingTemplate;

    final template = DecisionTemplate(
      id: existing?.id ?? 'tpl_${now.microsecondsSinceEpoch}',
      name: _nameController.text.trim(),
      mediaType: _mediaType,
      questions: builtQuestions,
      createdAt: existing?.createdAt ?? now,
      updatedAt: now,
    );

    Navigator.pop(context, TemplateBuilderResult.saved(template));
  }

  String _slugifyId(String raw, {required String fallback}) {
    final slug = raw
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    return slug.isEmpty ? fallback : slug;
  }

  Future<void> _confirmDelete() async {
    final existing = widget.existingTemplate;
    if (existing == null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Template?'),
        content: Text(
          'Remove "${existing.name}" from your saved templates? Existing decision history will stay intact.',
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

    if (confirmed == true && mounted) {
      Navigator.pop(context, TemplateBuilderResult.deleted(existing.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Edit Template' : 'New Template'),
        actions: [
          IconButton(
            tooltip: 'Load from JSON',
            onPressed: _openJsonImportSheet,
            icon: const Icon(Icons.data_object_rounded),
          ),
          IconButton(
            tooltip: 'Copy template as JSON',
            onPressed: _copyCurrentAsJson,
            icon: const Icon(Icons.copy_all_rounded),
          ),
          if (_isEditing)
            IconButton(
              tooltip: 'Delete template',
              onPressed: _confirmDelete,
              icon: Icon(Icons.delete_outline_rounded, color: colorScheme.error),
            ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 100),
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: colorScheme.secondaryContainer.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: colorScheme.outlineVariant),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.data_object_rounded,
                    color: colorScheme.primary,
                    size: 22,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Have questions in JSON?',
                          style: theme.textTheme.labelLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          'Load a .json file or paste single/multi-question JSON.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.tonal(
                    onPressed: _openJsonImportSheet,
                    style: FilledButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                    ),
                    child: const Text('Load JSON'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            const _SectionLabel(
              title: 'Template Name',
              subtitle: 'A short label shown in your template picker.',
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _nameController,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                hintText: 'e.g., Portrait Evaluation or Quick Meal Pick',
              ),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Enter a template name';
                }
                return null;
              },
            ),
            const SizedBox(height: 22),
            const _SectionLabel(
              title: 'Input Type',
              subtitle:
                  'Text and Picture are active in v1. Audio and Video are coming soon.',
            ),
            const SizedBox(height: 10),
            MediaModeSelector(
              selected: _mediaType,
              onChanged: (next) => setState(() => _mediaType = next),
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(
                  child: _SectionLabel(
                    title: 'Questions (${_questionDrafts.length})',
                    subtitle:
                        'Add one or more questions of any type — evaluated together in one API pass.',
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton.tonalIcon(
                  onPressed: _addQuestion,
                  style: FilledButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                  ),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('Add Question'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ...List<Widget>.generate(_questionDrafts.length, (index) {
              final draft = _questionDrafts[index];
              return Padding(
                key: ValueKey<String>(draft.uid),
                padding: const EdgeInsets.only(bottom: 16),
                child: _QuestionDraftCard(
                  index: index,
                  totalCount: _questionDrafts.length,
                  draft: draft,
                  onMoveUp: index > 0
                      ? () => _moveQuestion(index, index - 1)
                      : null,
                  onMoveDown: index < _questionDrafts.length - 1
                      ? () => _moveQuestion(index, index + 1)
                      : null,
                  onRemove: _questionDrafts.length > 1
                      ? () => _removeQuestion(index)
                      : null,
                  onTypeChanged: (nextType) {
                    setState(() {
                      draft.questionType = nextType;
                      draft.optionsError = null;
                    });
                  },
                  onOptionsChanged: (updated) {
                    draft.options = updated;
                    if (draft.optionsError != null) {
                      setState(() => draft.optionsError = null);
                    }
                  },
                ),
              );
            }),
            OutlinedButton.icon(
              onPressed: _addQuestion,
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(46),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: const Icon(Icons.add_circle_outline_rounded),
              label: const Text('Add Another Question'),
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 14),
          decoration: BoxDecoration(
            color: colorScheme.surface,
            border: Border(
              top: BorderSide(color: colorScheme.outlineVariant),
            ),
          ),
          child: FilledButton.icon(
            onPressed: _handleSave,
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
            ),
            icon: const Icon(Icons.check_rounded),
            label: Text(_isEditing ? 'Save Changes' : 'Create Template'),
          ),
        ),
      ),
    );
  }
}

class _QuestionDraftCard extends StatelessWidget {
  final int index;
  final int totalCount;
  final _EditableQuestionDraft draft;
  final VoidCallback? onMoveUp;
  final VoidCallback? onMoveDown;
  final VoidCallback? onRemove;
  final ValueChanged<QuestionType> onTypeChanged;
  final ValueChanged<List<String>> onOptionsChanged;

  const _QuestionDraftCard({
    required this.index,
    required this.totalCount,
    required this.draft,
    required this.onMoveUp,
    required this.onMoveDown,
    required this.onRemove,
    required this.onTypeChanged,
    required this.onOptionsChanged,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: colorScheme.primaryContainer,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  'Question ${index + 1}',
                  style: theme.textTheme.labelSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: colorScheme.onPrimaryContainer,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  draft.questionType.displayLabel,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const Spacer(),
              if (totalCount > 1) ...[
                IconButton(
                  tooltip: 'Move up',
                  visualDensity: VisualDensity.compact,
                  onPressed: onMoveUp,
                  icon: const Icon(Icons.arrow_upward_rounded, size: 18),
                ),
                IconButton(
                  tooltip: 'Move down',
                  visualDensity: VisualDensity.compact,
                  onPressed: onMoveDown,
                  icon: const Icon(Icons.arrow_downward_rounded, size: 18),
                ),
                IconButton(
                  tooltip: 'Remove question',
                  visualDensity: VisualDensity.compact,
                  onPressed: onRemove,
                  icon: Icon(
                    Icons.delete_outline_rounded,
                    size: 18,
                    color: colorScheme.error,
                  ),
                ),
              ],
            ],
          ),
          if (totalCount > 1) ...[
            const SizedBox(height: 12),
            TextFormField(
              controller: draft.titleController,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: 'Question Label',
                hintText: 'e.g., Has face, Expression, Visibility quality',
                isDense: true,
              ),
            ),
          ],
          const SizedBox(height: 12),
          TextFormField(
            controller: draft.promptController,
            textCapitalization: TextCapitalization.sentences,
            maxLines: 2,
            minLines: 1,
            decoration: const InputDecoration(
              labelText: 'Decision Question / Instructions',
              hintText: 'e.g., Which meal option fits my day best?',
            ),
            validator: (value) {
              if (value == null || value.trim().isEmpty) {
                return 'Enter the question prompt';
              }
              return null;
            },
          ),
          const SizedBox(height: 14),
          Text(
            'Question Format',
            style: theme.textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<QuestionType>(
              segments: const <ButtonSegment<QuestionType>>[
                ButtonSegment<QuestionType>(
                  value: QuestionType.trueFalse,
                  label: Text('True / False'),
                  icon: Icon(Icons.check_box_outlined, size: 17),
                ),
                ButtonSegment<QuestionType>(
                  value: QuestionType.multipleChoice,
                  label: Text('Choice'),
                  icon: Icon(Icons.format_list_bulleted_rounded, size: 17),
                ),
                ButtonSegment<QuestionType>(
                  value: QuestionType.score,
                  label: Text('Score'),
                  icon: Icon(Icons.linear_scale_rounded, size: 17),
                ),
              ],
              selected: <QuestionType>{draft.questionType},
              onSelectionChanged: (selection) => onTypeChanged(selection.first),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            draft.questionType == QuestionType.score
                ? 'Score Scale Levels (${DecisionTemplate.minOptions}–${DecisionTemplate.maxOptions}, low to high)'
                : draft.questionType == QuestionType.trueFalse
                    ? 'Options'
                    : 'Choices (${DecisionTemplate.minOptions}–${DecisionTemplate.maxOptions})',
            style: theme.textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          OptionListEditor(
            key: ValueKey<String>(draft.uid),
            initialOptions: draft.options,
            lockedToTrueFalse: draft.questionType == QuestionType.trueFalse,
            onChanged: onOptionsChanged,
          ),
          if (draft.optionsError != null) ...[
            const SizedBox(height: 6),
            Text(
              draft.optionsError!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.error,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          const SizedBox(height: 12),
          TextFormField(
            controller: draft.rubricController,
            textCapitalization: TextCapitalization.sentences,
            maxLines: 2,
            minLines: 1,
            decoration: const InputDecoration(
              labelText: 'Priority Criteria (Optional)',
              hintText: 'e.g., Low cost, under 20 minutes, high clarity',
              isDense: true,
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final String title;
  final String subtitle;

  const _SectionLabel({
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          subtitle,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}
