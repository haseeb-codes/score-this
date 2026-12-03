import 'package:flutter/material.dart';

import '../models/decision_template.dart';
import 'option_list_editor.dart';

class QuestionDetailResult {
  final DecisionQuestion? updatedQuestion;
  final bool deleted;

  const QuestionDetailResult._({
    this.updatedQuestion,
    this.deleted = false,
  });

  const QuestionDetailResult.updated(DecisionQuestion question)
      : this._(updatedQuestion: question);

  const QuestionDetailResult.deleted() : this._(deleted: true);
}

class _EditableChoiceRow {
  final String keyId;
  final TextEditingController labelController;
  final TextEditingController criteriaController;

  _EditableChoiceRow({
    required this.keyId,
    required String label,
    String criteria = '',
  })  : labelController = TextEditingController(text: label),
        criteriaController = TextEditingController(text: criteria);

  void dispose() {
    labelController.dispose();
    criteriaController.dispose();
  }
}

class QuestionDetailDialog extends StatefulWidget {
  final DecisionQuestion question;
  final int questionIndex;
  final int totalQuestions;
  final bool startInEditMode;

  const QuestionDetailDialog({
    super.key,
    required this.question,
    required this.questionIndex,
    required this.totalQuestions,
    this.startInEditMode = false,
  });

  static Future<QuestionDetailResult?> show(
    BuildContext context, {
    required DecisionQuestion question,
    required int questionIndex,
    required int totalQuestions,
    bool startInEditMode = false,
  }) {
    return showDialog<QuestionDetailResult>(
      context: context,
      builder: (_) => QuestionDetailDialog(
        question: question,
        questionIndex: questionIndex,
        totalQuestions: totalQuestions,
        startInEditMode: startInEditMode,
      ),
    );
  }

  @override
  State<QuestionDetailDialog> createState() => _QuestionDetailDialogState();
}

class _QuestionDetailDialogState extends State<QuestionDetailDialog> {
  final _formKey = GlobalKey<FormState>();

  late bool _isEditing;
  late final TextEditingController _titleController;
  late final TextEditingController _promptController;
  late final TextEditingController _rubricController;
  late QuestionType _questionType;
  final List<_EditableChoiceRow> _choiceRows = <_EditableChoiceRow>[];
  int _rowSeed = 0;
  String? _optionsError;

  bool get _canDelete => widget.totalQuestions > 1;

  @override
  void initState() {
    super.initState();
    _isEditing = widget.startInEditMode;
    _titleController = TextEditingController(text: widget.question.title);
    _promptController = TextEditingController(text: widget.question.prompt);
    _rubricController = TextEditingController(text: widget.question.rubric ?? '');
    _questionType = widget.question.questionType;
    _seedChoiceRows();
  }

  void _seedChoiceRows() {
    for (final row in _choiceRows) {
      row.dispose();
    }
    _choiceRows.clear();

    final sourceOptions =
        widget.question.questionType == QuestionType.trueFalse
            ? const <String>['Option 1', 'Option 2']
            : widget.question.effectiveOptions;
    final normalized = sourceOptions.length >= DecisionTemplate.minOptions
        ? sourceOptions
        : <String>[...sourceOptions, if (sourceOptions.isEmpty) 'Option 1', 'Option 2'];

    for (final opt in normalized) {
      final criteria = widget.question.optionCriteria?[opt] ?? '';
      _choiceRows.add(
        _EditableChoiceRow(
          keyId: 'choice_row_${_rowSeed++}',
          label: opt,
          criteria: criteria == opt ? '' : criteria,
        ),
      );
    }
  }

  void _resetEditFields() {
    _titleController.text = widget.question.title;
    _promptController.text = widget.question.prompt;
    _rubricController.text = widget.question.rubric ?? '';
    _questionType = widget.question.questionType;
    _optionsError = null;
    _seedChoiceRows();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _promptController.dispose();
    _rubricController.dispose();
    for (final row in _choiceRows) {
      row.dispose();
    }
    super.dispose();
  }

  void _addChoiceRow() {
    if (_choiceRows.length >= DecisionTemplate.maxOptions) return;
    setState(() {
      _choiceRows.add(
        _EditableChoiceRow(
          keyId: 'choice_row_${_rowSeed++}',
          label: '',
        ),
      );
      _optionsError = null;
    });
  }

  void _removeChoiceRow(int index) {
    if (_choiceRows.length <= DecisionTemplate.minOptions) return;
    setState(() {
      final removed = _choiceRows.removeAt(index);
      removed.dispose();
      _optionsError = null;
    });
  }

  void _moveChoiceRow(int oldIndex, int newIndex) {
    if (newIndex < 0 || newIndex >= _choiceRows.length) return;
    setState(() {
      final item = _choiceRows.removeAt(oldIndex);
      _choiceRows.insert(newIndex, item);
    });
  }

  Future<void> _confirmDelete() async {
    if (!_canDelete) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete Question?'),
        content: Text(
          'Remove "${widget.question.title}" (Q${widget.questionIndex + 1}) from this template?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(dialogContext).colorScheme.error,
              foregroundColor: Theme.of(dialogContext).colorScheme.onError,
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      Navigator.pop(context, const QuestionDetailResult.deleted());
    }
  }

  void _handleSave() {
    setState(() => _optionsError = null);

    final formValid = _formKey.currentState?.validate() ?? false;
    List<String> finalOptions;
    Map<String, String>? finalCriteria;

    if (_questionType == QuestionType.trueFalse) {
      finalOptions = DecisionTemplate.trueFalseOptions;
      finalCriteria = null;
    } else {
      finalOptions = <String>[];
      final criteriaMap = <String, String>{};
      for (final row in _choiceRows) {
        final label = row.labelController.text.trim();
        if (label.isEmpty) continue;
        finalOptions.add(label);
        if (_questionType == QuestionType.multipleChoice) {
          final desc = row.criteriaController.text.trim();
          if (desc.isNotEmpty) {
            criteriaMap[label] = desc;
          }
        }
      }

      if (finalOptions.length < DecisionTemplate.minOptions ||
          finalOptions.length > DecisionTemplate.maxOptions) {
        setState(() {
          _optionsError =
              'Please provide between ${DecisionTemplate.minOptions} and ${DecisionTemplate.maxOptions} non-empty options.';
        });
        return;
      }

      final uniqueLower = finalOptions.map((e) => e.toLowerCase()).toSet();
      if (uniqueLower.length != finalOptions.length) {
        setState(() {
          _optionsError = 'Each option must be unique.';
        });
        return;
      }

      finalCriteria = criteriaMap.isEmpty ? null : criteriaMap;
    }

    if (!formValid) return;

    final trimmedTitle = _titleController.text.trim();
    final trimmedPrompt = _promptController.text.trim();
    final trimmedRubric = _rubricController.text.trim();

    final updated = widget.question.copyWith(
      title: trimmedTitle.isEmpty
          ? 'Question ${widget.questionIndex + 1}'
          : trimmedTitle,
      prompt: trimmedPrompt,
      questionType: _questionType,
      options: finalOptions,
      optionCriteria: finalCriteria,
      clearOptionCriteria: finalCriteria == null,
      rubric: trimmedRubric.isEmpty ? null : trimmedRubric,
      clearRubric: trimmedRubric.isEmpty,
    );

    Navigator.pop(context, QuestionDetailResult.updated(updated));
  }

  @override
  Widget build(BuildContext context) {
    final maxHeight = MediaQuery.sizeOf(context).height * 0.84;

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 540,
          maxHeight: maxHeight,
        ),
        child: _isEditing ? _buildEditContent(context) : _buildViewContent(context),
      ),
    );
  }

  Widget _buildViewContent(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final q = widget.question;
    final options = q.effectiveOptions;

    final optionsHeader = switch (q.questionType) {
      QuestionType.trueFalse => 'Options (Yes / No)',
      QuestionType.score => 'Score Scale Levels (${options.length})',
      QuestionType.multipleChoice => 'Options (${options.length})',
    };

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 12, 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                margin: const EdgeInsets.only(top: 2),
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: colorScheme.primaryContainer,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  'Q${widget.questionIndex + 1}',
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: colorScheme.onPrimaryContainer,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      q.title,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: colorScheme.secondaryContainer,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            q.questionType.displayLabel,
                            style: theme.textTheme.labelSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: colorScheme.onSecondaryContainer,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: colorScheme.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            '${options.length} choices',
                            style: theme.textTheme.labelSmall?.copyWith(
                              fontWeight: FontWeight.w600,
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Close',
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close_rounded),
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Flexible(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Question / Instructions',
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: colorScheme.primary,
                  ),
                ),
                const SizedBox(height: 6),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: colorScheme.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: colorScheme.outlineVariant),
                  ),
                  child: SelectableText(
                    q.prompt,
                    style: theme.textTheme.bodyMedium?.copyWith(height: 1.45),
                  ),
                ),
                if (q.rubric != null && q.rubric!.trim().isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Text(
                    'Priority Criteria',
                    style: theme.textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: colorScheme.primary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: colorScheme.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: colorScheme.outlineVariant),
                    ),
                    child: SelectableText(
                      q.rubric!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                Text(
                  optionsHeader,
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: colorScheme.primary,
                  ),
                ),
                const SizedBox(height: 8),
                ...List<Widget>.generate(options.length, (i) {
                  final opt = options[i];
                  final rawCriteria = q.optionCriteria?[opt]?.trim();
                  final hasCriteria = rawCriteria != null &&
                      rawCriteria.isNotEmpty &&
                      rawCriteria.toLowerCase() != opt.toLowerCase();

                  return Padding(
                    padding: EdgeInsets.only(
                      bottom: i < options.length - 1 ? 8 : 0,
                    ),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: colorScheme.surfaceContainerLowest,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: colorScheme.outlineVariant),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 24,
                            height: 24,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: colorScheme.secondaryContainer,
                              shape: BoxShape.circle,
                            ),
                            child: Text(
                              '${i + 1}',
                              style: theme.textTheme.labelSmall?.copyWith(
                                fontWeight: FontWeight.w800,
                                color: colorScheme.onSecondaryContainer,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                SelectableText(
                                  opt,
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                if (hasCriteria) ...[
                                  const SizedBox(height: 3),
                                  SelectableText(
                                    rawCriteria,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: colorScheme.onSurfaceVariant,
                                      height: 1.35,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
              ],
            ),
          ),
        ),
        const Divider(height: 1),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
          child: Row(
            children: [
              if (_canDelete)
                TextButton.icon(
                  onPressed: _confirmDelete,
                  style: TextButton.styleFrom(
                    foregroundColor: colorScheme.error,
                  ),
                  icon: const Icon(Icons.delete_outline_rounded, size: 18),
                  label: const Text('Delete'),
                ),
              const Spacer(),
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Close'),
              ),
              const SizedBox(width: 8),
              FilledButton.icon(
                onPressed: () => setState(() => _isEditing = true),
                icon: const Icon(Icons.edit_outlined, size: 18),
                label: const Text('Edit'),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildEditContent(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final canAddOption = _choiceRows.length < DecisionTemplate.maxOptions;
    final canRemoveOption = _choiceRows.length > DecisionTemplate.minOptions;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 12, 10),
          child: Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: colorScheme.primaryContainer,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  'Edit Q${widget.questionIndex + 1}',
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: colorScheme.onPrimaryContainer,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Edit Question',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Close',
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close_rounded),
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Flexible(
          child: Form(
            key: _formKey,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextFormField(
                    controller: _titleController,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      labelText: 'Question Title',
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Question Type',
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
                          label: Text('Yes / No'),
                        ),
                        ButtonSegment<QuestionType>(
                          value: QuestionType.multipleChoice,
                          label: Text('Choices'),
                        ),
                        ButtonSegment<QuestionType>(
                          value: QuestionType.score,
                          label: Text('Score'),
                        ),
                      ],
                      selected: <QuestionType>{_questionType},
                      onSelectionChanged: (selection) {
                        setState(() {
                          _questionType = selection.first;
                          _optionsError = null;
                          if (_questionType != QuestionType.trueFalse &&
                              _choiceRows.length <
                                  DecisionTemplate.minOptions) {
                            _seedChoiceRows();
                          }
                        });
                      },
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _promptController,
                    minLines: 3,
                    maxLines: 6,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      labelText: 'Question / Instructions',
                      alignLabelWithHint: true,
                    ),
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Please enter the question or instructions.';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Text(
                        _questionType == QuestionType.score
                            ? 'Score Scale Levels'
                            : 'Options',
                        style: theme.textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const Spacer(),
                      if (_questionType != QuestionType.trueFalse)
                        TextButton.icon(
                          onPressed: canAddOption ? _addChoiceRow : null,
                          style: TextButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                          ),
                          icon: const Icon(Icons.add_rounded, size: 18),
                          label: const Text('Add Option'),
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  if (_questionType == QuestionType.trueFalse)
                    OptionListEditor(
                      initialOptions: DecisionTemplate.trueFalseOptions,
                      lockedToTrueFalse: true,
                      onChanged: (_) {},
                    )
                  else ...[
                    ...List<Widget>.generate(_choiceRows.length, (i) {
                      final row = _choiceRows[i];
                      return Padding(
                        key: ValueKey<String>(row.keyId),
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: colorScheme.surfaceContainerLow,
                            borderRadius: BorderRadius.circular(12),
                            border:
                                Border.all(color: colorScheme.outlineVariant),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    width: 24,
                                    height: 24,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: colorScheme.secondaryContainer,
                                      shape: BoxShape.circle,
                                    ),
                                    child: Text(
                                      '${i + 1}',
                                      style:
                                          theme.textTheme.labelSmall?.copyWith(
                                        fontWeight: FontWeight.w700,
                                        color: colorScheme.onSecondaryContainer,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: TextFormField(
                                      controller: row.labelController,
                                      decoration: InputDecoration(
                                        hintText:
                                            _questionType == QuestionType.score
                                                ? 'Level ${i + 1} description'
                                                : 'Option ${i + 1}',
                                        isDense: true,
                                        contentPadding:
                                            const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 10,
                                        ),
                                      ),
                                      validator: (value) {
                                        if (value == null ||
                                            value.trim().isEmpty) {
                                          return 'Enter option ${i + 1}';
                                        }
                                        return null;
                                      },
                                    ),
                                  ),
                                  if (_choiceRows.length > 1) ...[
                                    IconButton(
                                      tooltip: 'Move up',
                                      visualDensity: VisualDensity.compact,
                                      padding: EdgeInsets.zero,
                                      constraints: const BoxConstraints(
                                        minWidth: 28,
                                        minHeight: 28,
                                      ),
                                      onPressed: i > 0
                                          ? () => _moveChoiceRow(i, i - 1)
                                          : null,
                                      icon: const Icon(
                                        Icons.arrow_upward_rounded,
                                        size: 16,
                                      ),
                                    ),
                                    IconButton(
                                      tooltip: 'Move down',
                                      visualDensity: VisualDensity.compact,
                                      padding: EdgeInsets.zero,
                                      constraints: const BoxConstraints(
                                        minWidth: 28,
                                        minHeight: 28,
                                      ),
                                      onPressed: i < _choiceRows.length - 1
                                          ? () => _moveChoiceRow(i, i + 1)
                                          : null,
                                      icon: const Icon(
                                        Icons.arrow_downward_rounded,
                                        size: 16,
                                      ),
                                    ),
                                  ],
                                  IconButton(
                                    tooltip: canRemoveOption
                                        ? 'Remove option'
                                        : 'At least ${DecisionTemplate.minOptions} options required',
                                    visualDensity: VisualDensity.compact,
                                    padding: EdgeInsets.zero,
                                    constraints: const BoxConstraints(
                                      minWidth: 28,
                                      minHeight: 28,
                                    ),
                                    onPressed: canRemoveOption
                                        ? () => _removeChoiceRow(i)
                                        : null,
                                    icon: const Icon(
                                      Icons.close_rounded,
                                      size: 18,
                                    ),
                                  ),
                                ],
                              ),
                              if (_questionType ==
                                  QuestionType.multipleChoice) ...[
                                const SizedBox(height: 8),
                                TextFormField(
                                  controller: row.criteriaController,
                                  minLines: 1,
                                  maxLines: 3,
                                  decoration: const InputDecoration(
                                    hintText:
                                        'Criteria / description (optional)',
                                    isDense: true,
                                    contentPadding: EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 8,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      );
                    }),
                  ],
                  if (_optionsError != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      _optionsError!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.error,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _rubricController,
                    minLines: 1,
                    maxLines: 3,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      labelText: 'Priority Criteria / Rubric (optional)',
                      isDense: true,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const Divider(height: 1),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
          child: Row(
            children: [
              if (_canDelete)
                TextButton.icon(
                  onPressed: _confirmDelete,
                  style: TextButton.styleFrom(
                    foregroundColor: colorScheme.error,
                  ),
                  icon: const Icon(Icons.delete_outline_rounded, size: 18),
                  label: const Text('Delete'),
                ),
              const Spacer(),
              TextButton(
                onPressed: () {
                  if (widget.startInEditMode) {
                    Navigator.pop(context);
                  } else {
                    setState(() {
                      _resetEditFields();
                      _isEditing = false;
                    });
                  }
                },
                child: const Text('Cancel'),
              ),
              const SizedBox(width: 8),
              FilledButton.icon(
                onPressed: _handleSave,
                icon: const Icon(Icons.check_rounded, size: 18),
                label: const Text('Save'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
