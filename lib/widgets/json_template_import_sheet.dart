import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/decision_template.dart';
import '../services/template_json_codec.dart';

class JsonTemplateImportResult {
  final DecisionTemplate? selectedForForm;
  final List<DecisionTemplate>? bulkTemplates;

  const JsonTemplateImportResult.forForm(this.selectedForForm)
      : bulkTemplates = null;

  const JsonTemplateImportResult.bulk(this.bulkTemplates)
      : selectedForForm = null;
}

class JsonTemplateImportSheet extends StatefulWidget {
  /// When true (from TemplateBuilderScreen), allows filling the active form
  /// with a single parsed template OR bulk-importing all parsed templates.
  /// When false (from HomeDecideScreen), imports parsed templates directly.
  final bool allowFormFill;

  const JsonTemplateImportSheet({
    super.key,
    this.allowFormFill = true,
  });

  static Future<JsonTemplateImportResult?> show(
    BuildContext context, {
    bool allowFormFill = true,
  }) {
    return showDialog<JsonTemplateImportResult>(
      context: context,
      builder: (_) => Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
        ),
        clipBehavior: Clip.antiAlias,
        child: JsonTemplateImportSheet(allowFormFill: allowFormFill),
      ),
    );
  }

  @override
  State<JsonTemplateImportSheet> createState() =>
      _JsonTemplateImportSheetState();
}

class _JsonTemplateImportSheetState extends State<JsonTemplateImportSheet> {
  final TextEditingController _jsonController = TextEditingController();

  List<DecisionTemplate> _parsedTemplates = <DecisionTemplate>[];
  int _selectedIndex = 0;
  String? _errorMessage;
  String? _loadedFileName;
  bool _isPickingFile = false;

  @override
  void initState() {
    super.initState();
    _jsonController.addListener(_parseLive);
  }

  @override
  void dispose() {
    _jsonController.removeListener(_parseLive);
    _jsonController.dispose();
    super.dispose();
  }

  void _parseLive() {
    final text = _jsonController.text;
    if (text.trim().isEmpty) {
      if (mounted) {
        setState(() {
          _parsedTemplates = <DecisionTemplate>[];
          _selectedIndex = 0;
          _errorMessage = null;
        });
      }
      return;
    }

    try {
      final parsed = TemplateJsonCodec.parseTemplates(text);
      if (!mounted) return;
      setState(() {
        _parsedTemplates = parsed;
        if (_selectedIndex >= parsed.length) {
          _selectedIndex = 0;
        }
        _errorMessage = null;
      });
    } on TemplateJsonFormatException catch (e) {
      if (!mounted) return;
      setState(() {
        _parsedTemplates = <DecisionTemplate>[];
        _selectedIndex = 0;
        _errorMessage = e.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _parsedTemplates = <DecisionTemplate>[];
        _selectedIndex = 0;
        _errorMessage = 'Could not parse JSON: $e';
      });
    }
  }

  Future<void> _pickJsonFile() async {
    if (_isPickingFile) return;
    setState(() => _isPickingFile = true);

    try {
      final file = await FilePicker.pickFile(
        dialogTitle: 'Select a JSON questions file',
        type: FileType.custom,
        allowedExtensions: const <String>['json'],
      );

      if (!mounted) return;
      if (file == null) {
        setState(() => _isPickingFile = false);
        return;
      }

      final bytes = await file.readAsBytes();
      if (!mounted) return;
      if (bytes.isEmpty) {
        setState(() {
          _isPickingFile = false;
          _errorMessage =
              'The selected file "${file.name}" is empty. Please pick another file or paste JSON text.';
        });
        return;
      }

      final decodedText = utf8.decode(bytes, allowMalformed: false);
      setState(() {
        _loadedFileName = file.name;
        _isPickingFile = false;
      });
      _jsonController.text = decodedText;
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isPickingFile = false;
        _errorMessage = 'Failed to load JSON file: $e';
      });
    }
  }

  Future<void> _pasteFromClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text;
    if (!mounted) return;
    if (text == null || text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Clipboard is empty.')),
      );
      return;
    }
    setState(() => _loadedFileName = null);
    _jsonController.text = text;
  }

  void _loadSimpleExample() {
    setState(() => _loadedFileName = null);
    _jsonController.text = TemplateJsonCodec.sampleSingleTemplateJson;
  }

  void _loadGeminiSample() {
    setState(() => _loadedFileName = null);
    _jsonController.text = TemplateJsonCodec.sampleGeminiDecisionsJson;
  }

  Future<void> _copyGeminiSample() async {
    await Clipboard.setData(
      const ClipboardData(text: TemplateJsonCodec.sampleGeminiDecisionsJson),
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Sample Gemini Decisions JSON copied to clipboard.'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final maxHeight = MediaQuery.sizeOf(context).height * 0.85;

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: 560,
        maxHeight: maxHeight,
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.data_object_rounded, color: colorScheme.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Load Questions from JSON',
                    style: theme.textTheme.titleLarge?.copyWith(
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
              const SizedBox(height: 4),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Load a .json file or paste JSON text for one or more questions (supports template JSON or Gemini Decisions "questions" JSON).',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          FilledButton.tonalIcon(
                            onPressed: _isPickingFile ? null : _pickJsonFile,
                            icon: _isPickingFile
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.upload_file_rounded,
                                    size: 18),
                            label: const Text('Load .json File'),
                          ),
                          OutlinedButton.icon(
                            onPressed: _pasteFromClipboard,
                            icon: const Icon(Icons.content_paste_rounded,
                                size: 18),
                            label: const Text('Paste'),
                          ),
                          TextButton.icon(
                            onPressed: _loadGeminiSample,
                            icon: const Icon(Icons.auto_awesome_rounded,
                                size: 18),
                            label: const Text('Gemini Sample'),
                          ),
                          TextButton.icon(
                            onPressed: _loadSimpleExample,
                            icon: const Icon(Icons.code_rounded, size: 18),
                            label: const Text('Simple Example'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      ExpansionTile(
                        tilePadding: const EdgeInsets.symmetric(horizontal: 12),
                        childrenPadding:
                            const EdgeInsets.fromLTRB(12, 0, 12, 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: BorderSide(color: colorScheme.outlineVariant),
                        ),
                        collapsedShape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: BorderSide(color: colorScheme.outlineVariant),
                        ),
                        backgroundColor: colorScheme.surfaceContainerLow,
                        collapsedBackgroundColor:
                            colorScheme.surfaceContainerLow,
                        dense: true,
                        title: Text(
                          'View Sample JSON Format (noul, choice, score)',
                          style: theme.textTheme.labelMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        children: [
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: colorScheme.surface,
                              borderRadius: BorderRadius.circular(10),
                              border:
                                  Border.all(color: colorScheme.outlineVariant),
                            ),
                            child: const SelectableText(
                              TemplateJsonCodec.sampleGeminiDecisionsJson,
                              style: TextStyle(
                                fontFamily: 'monospace',
                                fontSize: 11,
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              TextButton.icon(
                                onPressed: _copyGeminiSample,
                                icon: const Icon(Icons.copy_rounded, size: 16),
                                label: const Text('Copy Sample'),
                              ),
                              const SizedBox(width: 6),
                              FilledButton.tonal(
                                onPressed: _loadGeminiSample,
                                style: FilledButton.styleFrom(
                                  visualDensity: VisualDensity.compact,
                                ),
                                child: const Text('Use This Sample'),
                              ),
                            ],
                          ),
                        ],
                      ),
                      if (_loadedFileName != null) ...[
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Icon(
                              Icons.description_outlined,
                              size: 16,
                              color: colorScheme.primary,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                'Loaded file: $_loadedFileName',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.labelMedium?.copyWith(
                                  color: colorScheme.primary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 10),
                      TextField(
                        controller: _jsonController,
                        maxLines: 7,
                        minLines: 4,
                        style: const TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 12.5,
                        ),
                        decoration: InputDecoration(
                          hintText:
                              '{\n  "model": "gemini-decision-1",\n  "input": "Evaluate the uploaded portrait image.",\n  "questions": { ... }\n}',
                          suffixIcon: _jsonController.text.isNotEmpty
                              ? IconButton(
                                  tooltip: 'Clear JSON',
                                  onPressed: () {
                                    setState(() => _loadedFileName = null);
                                    _jsonController.clear();
                                  },
                                  icon:
                                      const Icon(Icons.clear_rounded, size: 18),
                                )
                              : null,
                        ),
                      ),
                      if (_errorMessage != null) ...[
                        const SizedBox(height: 10),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: colorScheme.errorContainer,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                Icons.error_outline_rounded,
                                size: 18,
                                color: colorScheme.onErrorContainer,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  _errorMessage!,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: colorScheme.onErrorContainer,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      if (_parsedTemplates.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Icon(
                              Icons.check_circle_rounded,
                              size: 18,
                              color: colorScheme.primary,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                _parsedTemplates.length == 1
                                    ? (_parsedTemplates.first.isMultiQuestion
                                        ? 'Ready to load 1 template with ${_parsedTemplates.first.questions.length} questions'
                                        : 'Ready to load 1 template')
                                    : 'Found ${_parsedTemplates.length} templates${widget.allowFormFill ? ' (tap one to fill form, or import all)' : ''}',
                                style: theme.textTheme.labelLarge?.copyWith(
                                  color: colorScheme.primary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        ...List<Widget>.generate(_parsedTemplates.length,
                            (index) {
                          final item = _parsedTemplates[index];
                          final isSelected =
                              widget.allowFormFill && _selectedIndex == index;
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Material(
                              color: isSelected
                                  ? colorScheme.primaryContainer
                                      .withValues(alpha: 0.55)
                                  : colorScheme.surfaceContainerLow,
                              borderRadius: BorderRadius.circular(14),
                              child: InkWell(
                                onTap: widget.allowFormFill
                                    ? () =>
                                        setState(() => _selectedIndex = index)
                                    : null,
                                borderRadius: BorderRadius.circular(14),
                                child: Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: isSelected
                                          ? colorScheme.primary
                                          : colorScheme.outlineVariant,
                                      width: isSelected ? 1.5 : 1,
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              item.name,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: theme.textTheme.titleSmall
                                                  ?.copyWith(
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Text(
                                            item.isMultiQuestion
                                                ? '${item.mediaType.displayLabel} • ${item.questions.length} questions'
                                                : '${item.mediaType.displayLabel} • ${item.questionType == QuestionType.trueFalse ? 'True/False' : '${item.effectiveOptions.length} options'}',
                                            style: theme.textTheme.labelSmall
                                                ?.copyWith(
                                              color:
                                                  colorScheme.onSurfaceVariant,
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 4),
                                      if (item.isMultiQuestion)
                                        Wrap(
                                          spacing: 6,
                                          runSpacing: 4,
                                          children: item.questions
                                              .map(
                                                (q) => Container(
                                                  padding: const EdgeInsets
                                                      .symmetric(
                                                    horizontal: 7,
                                                    vertical: 2,
                                                  ),
                                                  decoration: BoxDecoration(
                                                    color: colorScheme.surface,
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            999),
                                                    border: Border.all(
                                                      color: colorScheme
                                                          .outlineVariant,
                                                    ),
                                                  ),
                                                  child: Text(
                                                    '${q.title} (${q.questionType.shortLabel})',
                                                    style: theme
                                                        .textTheme.labelSmall
                                                        ?.copyWith(
                                                      fontSize: 10.5,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                    ),
                                                  ),
                                                ),
                                              )
                                              .toList(),
                                        )
                                      else
                                        Text(
                                          item.prompt,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: theme.textTheme.bodySmall
                                              ?.copyWith(
                                            color: colorScheme.onSurfaceVariant,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          );
                        }),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              if (widget.allowFormFill)
                Row(
                  children: [
                    if (_parsedTemplates.length > 1) ...[
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.pop(
                            context,
                            JsonTemplateImportResult.bulk(_parsedTemplates),
                          ),
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size.fromHeight(48),
                          ),
                          child: Text('Import All (${_parsedTemplates.length})'),
                        ),
                      ),
                      const SizedBox(width: 10),
                    ],
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: _parsedTemplates.isEmpty
                            ? null
                            : () => Navigator.pop(
                                  context,
                                  JsonTemplateImportResult.forForm(
                                    _parsedTemplates[_selectedIndex],
                                  ),
                                ),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(48),
                        ),
                        icon: const Icon(Icons.check_rounded),
                        label: Text(
                          _parsedTemplates.length > 1
                              ? 'Load Selected'
                              : 'Load into Form',
                        ),
                      ),
                    ),
                  ],
                )
              else
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _parsedTemplates.isEmpty
                        ? null
                        : () => Navigator.pop(
                              context,
                              JsonTemplateImportResult.bulk(_parsedTemplates),
                            ),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                    ),
                    icon: const Icon(Icons.download_done_rounded),
                    label: Text(
                      _parsedTemplates.length <= 1
                          ? 'Import Template'
                          : 'Import ${_parsedTemplates.length} Templates',
                    ),
                  ),
                ),
            ],
          ),
        ),
    );
  }
}
