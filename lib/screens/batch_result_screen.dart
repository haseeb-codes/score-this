import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../models/decision_outcome.dart';
import '../services/gemini_chat_service.dart';
import '../services/result_share_service.dart';
import 'compare_responses_screen.dart';
import 'gemini_chat_screen.dart';
import 'result_screen.dart';

class BatchImageResult {
  final int imageNumber;
  final Uint8List imageBytes;
  final DecisionOutcome? outcome;
  final String? errorMessage;

  const BatchImageResult({
    required this.imageNumber,
    required this.imageBytes,
    this.outcome,
    this.errorMessage,
  });

  bool get isSuccess => outcome != null;
}

class BatchResultScreen extends StatefulWidget {
  final String templateName;
  final List<BatchImageResult> results;
  final List<DecisionOutcome> templateHistory;
  final GeminiChatService? chatService;
  final ResultShareService shareService;
  final Future<void> Function()? onOpenApiSettings;
  final Future<void> Function(DecisionOutcome outcome)? onDeleteOutcome;

  const BatchResultScreen({
    super.key,
    required this.templateName,
    required this.results,
    this.templateHistory = const <DecisionOutcome>[],
    this.chatService,
    this.shareService = const ResultShareService(),
    this.onOpenApiSettings,
    this.onDeleteOutcome,
  });

  @override
  State<BatchResultScreen> createState() => _BatchResultScreenState();
}

class _BatchResultScreenState extends State<BatchResultScreen> {
  late List<BatchImageResult> _results;
  late List<DecisionOutcome> _history;

  @override
  void initState() {
    super.initState();
    _results = List<BatchImageResult>.from(widget.results);
    _history = List<DecisionOutcome>.from(widget.templateHistory);
  }

  List<DecisionOutcome> get _succeededOutcomes => _results
      .where((r) => r.outcome != null)
      .map((r) => r.outcome!)
      .toList();

  List<DecisionOutcome> get _comparableOutcomes {
    final map = <String, DecisionOutcome>{
      for (final item in _history) item.id: item,
      for (final item in _succeededOutcomes) item.id: item,
    };
    final list = map.values.toList()
      ..sort((a, b) => b.timestamp.compareTo(a.timestamp));
    return list;
  }

  void _openCompare() {
    final comparable = _comparableOutcomes;
    if (comparable.length < 2) return;
    final batchOutcomes = _succeededOutcomes;
    final initialB = batchOutcomes.isNotEmpty ? batchOutcomes.first.id : null;
    final initialA = batchOutcomes.length >= 2 ? batchOutcomes[1].id : null;

    Navigator.push<void>(
      context,
      MaterialPageRoute<void>(
        builder: (_) => CompareResponsesScreen(
          templateName: widget.templateName,
          prompt: batchOutcomes.isNotEmpty && batchOutcomes.first.isMultiQuestion
              ? '${batchOutcomes.first.questionOutcomes.length} questions evaluated together'
              : (batchOutcomes.isNotEmpty ? batchOutcomes.first.prompt : ''),
          outcomes: comparable,
          initialRunBId: initialB,
          initialRunAId: initialA,
        ),
      ),
    );
  }

  Future<void> _openFullResult(BatchImageResult item) async {
    final outcome = item.outcome;
    if (outcome == null) return;

    final action = await Navigator.push<ResultAction>(
      context,
      MaterialPageRoute<ResultAction>(
        builder: (_) => ResultScreen(
          outcome: outcome,
          imagePreviewBytes: item.imageBytes,
          templateHistory: _comparableOutcomes,
          allowDelete: widget.onDeleteOutcome != null,
          shareService: widget.shareService,
          chatService: widget.chatService,
          onOpenApiSettings: widget.onOpenApiSettings,
        ),
      ),
    );

    if (!mounted) return;
    if (action == ResultAction.delete && widget.onDeleteOutcome != null) {
      await widget.onDeleteOutcome!(outcome);
      if (!mounted) return;
      setState(() {
        _results.removeWhere((r) => r.outcome?.id == outcome.id);
        _history.removeWhere((o) => o.id == outcome.id);
      });
    } else if (action == ResultAction.decideAgain ||
        action == ResultAction.done) {
      Navigator.pop(context, action);
    }
  }

  void _openDiscussQuestion(
    DecisionOutcome outcome,
    QuestionOutcome question,
    Uint8List imageBytes,
  ) {
    Navigator.push<void>(
      context,
      MaterialPageRoute<void>(
        builder: (_) => GeminiChatScreen(
          outcome: outcome,
          questionOutcome: question,
          imageBytes: imageBytes,
          chatService: widget.chatService ?? GeminiChatService(),
          onOpenApiSettings: widget.onOpenApiSettings,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final succeeded = _succeededOutcomes;
    final canCompare = _comparableOutcomes.length >= 2;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Separate Results'),
        actions: [
          if (canCompare)
            TextButton.icon(
              onPressed: _openCompare,
              icon: const Icon(Icons.compare_arrows_rounded, size: 18),
              label: const Text('Compare'),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 110),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: <Color>[
                  colorScheme.primaryContainer,
                  colorScheme.secondaryContainer,
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: colorScheme.primary.withValues(alpha: 0.3),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: colorScheme.primary,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.photo_library_rounded,
                            size: 14,
                            color: colorScheme.onPrimary,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            '${_results.length} Separate Decisions',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: colorScheme.onPrimary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Spacer(),
                    Text(
                      '${succeeded.length}/${_results.length} scored',
                      style: theme.textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: colorScheme.onPrimaryContainer,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  widget.templateName,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: colorScheme.onPrimaryContainer,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Each image was evaluated separately and saved to Recent Decisions. Tap any card to view full details.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onPrimaryContainer.withValues(alpha: 0.85),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          ..._results.map((item) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: _BatchImageResultCard(
                item: item,
                onOpenDetails:
                    item.isSuccess ? () => _openFullResult(item) : null,
                onDiscussQuestion: item.outcome == null
                    ? null
                    : (q) => _openDiscussQuestion(
                          item.outcome!,
                          q,
                          item.imageBytes,
                        ),
              ),
            );
          }),
        ],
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
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () =>
                      Navigator.pop(context, ResultAction.decideAgain),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(50),
                  ),
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('Decide Again'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => Navigator.pop(context, ResultAction.done),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(50),
                  ),
                  icon: const Icon(Icons.check_rounded),
                  label: const Text('Done'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BatchImageResultCard extends StatelessWidget {
  final BatchImageResult item;
  final VoidCallback? onOpenDetails;
  final ValueChanged<QuestionOutcome>? onDiscussQuestion;

  const _BatchImageResultCard({
    required this.item,
    this.onOpenDetails,
    this.onDiscussQuestion,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final outcome = item.outcome;

    return Material(
      color: colorScheme.surfaceContainerLow,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        key: Key('batch_result_card_${item.imageNumber}'),
        onTap: onOpenDetails,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: colorScheme.outlineVariant),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: colorScheme.primaryContainer,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      'Image ${item.imageNumber}',
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: colorScheme.onPrimaryContainer,
                      ),
                    ),
                  ),
                  const Spacer(),
                  if (outcome != null && !outcome.isMultiQuestion)
                    Text(
                      '${outcome.winningChoice} • ${outcome.winningPercentage}%',
                      style: theme.textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: colorScheme.primary,
                      ),
                    )
                  else if (outcome != null)
                    Text(
                      '${outcome.questionOutcomes.length} questions',
                      style: theme.textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: colorScheme.primary,
                      ),
                    )
                  else
                    Text(
                      'Failed',
                      style: theme.textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: colorScheme.error,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Container(
                height: 150,
                width: double.infinity,
                decoration: BoxDecoration(
                  color: colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(14),
                ),
                clipBehavior: Clip.antiAlias,
                child: Image.memory(
                  item.imageBytes,
                  height: 150,
                  width: double.infinity,
                  fit: BoxFit.contain,
                  gaplessPlayback: true,
                ),
              ),
              const SizedBox(height: 10),
              if (outcome == null)
                Text(
                  item.errorMessage ?? 'Could not evaluate this image.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.error,
                  ),
                )
              else if (outcome.isMultiQuestion)
                Column(
                  children: List<Widget>.generate(
                    outcome.questionOutcomes.length,
                    (qIndex) {
                      final q = outcome.questionOutcomes[qIndex];
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Material(
                          color: colorScheme.surface,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                            side: BorderSide(color: colorScheme.outlineVariant),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            onTap: () =>
                                ResultScreen.showQuestionProbabilitiesDialog(
                              context,
                              index: qIndex,
                              questionOutcome: q,
                              onDiscussWithAi: onDiscussQuestion == null
                                  ? null
                                  : () => onDiscussQuestion!(q),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 8,
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          q.questionTitle,
                                          style: theme.textTheme.labelSmall
                                              ?.copyWith(
                                            color: colorScheme.onSurfaceVariant,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        Text(
                                          q.winningChoice,
                                          style: theme.textTheme.labelLarge
                                              ?.copyWith(
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Text(
                                    '${q.winningPercentage}%',
                                    style: theme.textTheme.titleSmall?.copyWith(
                                      fontWeight: FontWeight.w800,
                                      color: colorScheme.primary,
                                    ),
                                  ),
                                  const SizedBox(width: 2),
                                  Icon(
                                    Icons.chevron_right_rounded,
                                    size: 16,
                                    color: colorScheme.onSurfaceVariant,
                                  ),
                                  if (onDiscussQuestion != null) ...[
                                    const SizedBox(width: 4),
                                    IconButton.filledTonal(
                                      tooltip: 'Discuss result with AI',
                                      visualDensity: VisualDensity.compact,
                                      padding: const EdgeInsets.all(6),
                                      constraints: const BoxConstraints(
                                        minWidth: 30,
                                        minHeight: 30,
                                      ),
                                      onPressed: () => onDiscussQuestion!(q),
                                      icon: const Icon(
                                        Icons.auto_awesome_rounded,
                                        size: 15,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                )
              else ...[
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: outcome.rankedOptions
                      .take(4)
                      .toList()
                      .asMap()
                      .entries
                      .map((entry) {
                    final opt = entry.value;
                    final isTop = entry.key == 0;
                    return Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: isTop
                            ? colorScheme.primaryContainer
                            : colorScheme.surface,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: isTop
                              ? colorScheme.primary.withValues(alpha: 0.4)
                              : colorScheme.outlineVariant,
                        ),
                      ),
                      child: Text(
                        '${opt.option} • ${opt.percentage}%',
                        style: theme.textTheme.labelSmall?.copyWith(
                          fontWeight:
                              isTop ? FontWeight.w800 : FontWeight.w600,
                          color: isTop
                              ? colorScheme.onPrimaryContainer
                              : colorScheme.onSurfaceVariant,
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    if (onDiscussQuestion != null)
                      FilledButton.tonalIcon(
                        key: Key(
                          'batch_discuss_image_${item.imageNumber}',
                        ),
                        onPressed: () =>
                            onDiscussQuestion!(outcome.primaryOutcome),
                        style: FilledButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                        ),
                        icon: const Icon(Icons.auto_awesome_rounded, size: 15),
                        label: const Text('Discuss result with AI'),
                      ),
                    const Spacer(),
                    TextButton.icon(
                      onPressed: onOpenDetails,
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                      ),
                      icon: const Icon(Icons.open_in_new_rounded, size: 15),
                      label: const Text('Details'),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
