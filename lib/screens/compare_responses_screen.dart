import 'package:flutter/material.dart';

import '../models/decision_outcome.dart';

class OptionDelta {
  final String option;
  final double probA;
  final double probB;

  const OptionDelta({
    required this.option,
    required this.probA,
    required this.probB,
  });

  int get percentA => (probA.clamp(0.0, 1.0) * 100).round();
  int get percentB => (probB.clamp(0.0, 1.0) * 100).round();
  int get deltaPercent => percentB - percentA;
  double get delta => probB - probA;
}

class CompareResponsesScreen extends StatefulWidget {
  final String templateName;
  final String prompt;

  /// Saved outcomes for this template, expected newest-first (will be sorted
  /// newest-first automatically if not already sorted).
  final List<DecisionOutcome> outcomes;
  final String? initialRunAId;
  final String? initialRunBId;

  const CompareResponsesScreen({
    super.key,
    required this.templateName,
    required this.prompt,
    required this.outcomes,
    this.initialRunAId,
    this.initialRunBId,
  });

  static List<OptionDelta> computeOptionDeltas(
    DecisionOutcome runA,
    DecisionOutcome runB,
  ) {
    return computeQuestionDeltas(runA.primaryOutcome, runB.primaryOutcome);
  }

  static List<OptionDelta> computeQuestionDeltas(
    QuestionOutcome? qA,
    QuestionOutcome? qB,
  ) {
    final probsA = qA?.probabilities ?? const <String, double>{};
    final probsB = qB?.probabilities ?? const <String, double>{};
    final allOptions = <String>{
      ...probsB.keys,
      ...probsA.keys,
    };

    final deltas = allOptions
        .map(
          (option) => OptionDelta(
            option: option,
            probA: probsA[option] ?? 0.0,
            probB: probsB[option] ?? 0.0,
          ),
        )
        .toList();

    deltas.sort((a, b) {
      final byB = b.probB.compareTo(a.probB);
      if (byB != 0) return byB;
      return b.probA.compareTo(a.probA);
    });
    return deltas;
  }

  @override
  State<CompareResponsesScreen> createState() => _CompareResponsesScreenState();
}

class _CompareResponsesScreenState extends State<CompareResponsesScreen> {
  late final List<DecisionOutcome> _sortedOutcomes;
  late int _indexA;
  late int _indexB;

  @override
  void initState() {
    super.initState();
    _sortedOutcomes = List<DecisionOutcome>.from(widget.outcomes)
      ..sort((a, b) => b.timestamp.compareTo(a.timestamp));

    if (_sortedOutcomes.length >= 2) {
      final foundB = widget.initialRunBId != null
          ? _sortedOutcomes.indexWhere((o) => o.id == widget.initialRunBId)
          : 0;
      _indexB = foundB >= 0 ? foundB : 0;

      final foundA = widget.initialRunAId != null
          ? _sortedOutcomes.indexWhere((o) => o.id == widget.initialRunAId)
          : (_indexB == 0 ? 1 : 0);
      _indexA = (foundA >= 0 && foundA != _indexB)
          ? foundA
          : (_indexB == 0 ? 1 : 0);
    } else {
      _indexA = 0;
      _indexB = 0;
    }
  }

  void _swapRuns() {
    if (_sortedOutcomes.length < 2) return;
    setState(() {
      final temp = _indexA;
      _indexA = _indexB;
      _indexB = temp;
    });
  }

  Future<void> _pickRun({required bool pickingA}) async {
    final selected = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) {
        final theme = Theme.of(context);
        final colorScheme = theme.colorScheme;
        final currentIndex = pickingA ? _indexA : _indexB;
        final otherIndex = pickingA ? _indexB : _indexA;

        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * 0.72,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                  child: Text(
                    pickingA ? 'Select Run A (Baseline)' : 'Select Run B (Compare)',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                    itemCount: _sortedOutcomes.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final outcome = _sortedOutcomes[index];
                      final runNumber = _sortedOutcomes.length - index;
                      final isSelected = index == currentIndex;
                      final isOther = index == otherIndex;

                      return Material(
                        color: isSelected
                            ? colorScheme.primaryContainer
                                .withValues(alpha: 0.6)
                            : colorScheme.surfaceContainerLow,
                        borderRadius: BorderRadius.circular(14),
                        child: InkWell(
                          onTap: () => Navigator.pop(context, index),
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
                            child: Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? colorScheme.primary
                                        : colorScheme.surfaceContainerHighest,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    '#$runNumber',
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      fontWeight: FontWeight.w700,
                                      color: isSelected
                                          ? colorScheme.onPrimary
                                          : colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                                if (outcome.imageBytes != null) ...[
                                  const SizedBox(width: 10),
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(8),
                                    child: Image.memory(
                                      outcome.imageBytes!,
                                      width: 38,
                                      height: 38,
                                      fit: BoxFit.cover,
                                      gaplessPlayback: true,
                                      errorBuilder: (_, _, _) => Container(
                                        width: 38,
                                        height: 38,
                                        color: colorScheme.surfaceContainerHighest,
                                        alignment: Alignment.center,
                                        child: Icon(
                                          Icons.broken_image_outlined,
                                          size: 16,
                                          color: colorScheme.onSurfaceVariant,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              '${outcome.winningChoice} (${outcome.winningPercentage}%)',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: theme.textTheme.titleSmall
                                                  ?.copyWith(
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ),
                                          if (isOther)
                                            Container(
                                              margin: const EdgeInsets.only(
                                                  left: 6),
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 6,
                                                vertical: 2,
                                              ),
                                              decoration: BoxDecoration(
                                                color: colorScheme
                                                    .secondaryContainer,
                                                borderRadius:
                                                    BorderRadius.circular(999),
                                              ),
                                              child: Text(
                                                pickingA ? 'Run B' : 'Run A',
                                                style: theme
                                                    .textTheme.labelSmall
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
                                      const SizedBox(height: 2),
                                      Text(
                                        _formatTimestamp(outcome.timestamp),
                                        style:
                                            theme.textTheme.labelSmall?.copyWith(
                                          color: colorScheme.onSurfaceVariant,
                                        ),
                                      ),
                                      if (outcome.inputSummary != null &&
                                          outcome.inputSummary!
                                              .trim()
                                              .isNotEmpty) ...[
                                        const SizedBox(height: 2),
                                        Text(
                                          outcome.inputSummary!,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: theme.textTheme.bodySmall
                                              ?.copyWith(
                                            color: colorScheme.onSurfaceVariant,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );

    if (selected == null || !mounted) return;
    setState(() {
      if (pickingA) {
        if (selected == _indexB) {
          _indexB = _indexA;
        }
        _indexA = selected;
      } else {
        if (selected == _indexA) {
          _indexA = _indexB;
        }
        _indexB = selected;
      }
    });
  }

  String _formatTimestamp(DateTime dt) {
    final local = dt.toLocal();
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    final month = local.month.toString().padLeft(2, '0');
    final day = local.day.toString().padLeft(2, '0');
    return '${local.year}-$month-$day $hour:$minute';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    if (_sortedOutcomes.length < 2) {
      return Scaffold(
        appBar: AppBar(title: const Text('Compare Responses')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.compare_arrows_rounded,
                  size: 48,
                  color: colorScheme.onSurfaceVariant,
                ),
                const SizedBox(height: 12),
                Text(
                  'Need at least 2 responses',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Run "${widget.templateName}" again to compare calibrated probabilities side by side.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final runA = _sortedOutcomes[_indexA];
    final runB = _sortedOutcomes[_indexB];
    final runNumberA = _sortedOutcomes.length - _indexA;
    final runNumberB = _sortedOutcomes.length - _indexB;

    final mapA = <String, QuestionOutcome>{
      for (final q in runA.questionOutcomes) q.questionId: q,
    };
    final mapB = <String, QuestionOutcome>{
      for (final q in runB.questionOutcomes) q.questionId: q,
    };
    final orderedQuestionIds = <String>[
      ...runB.questionOutcomes.map((q) => q.questionId),
      ...runA.questionOutcomes
          .map((q) => q.questionId)
          .where((id) => !mapB.containsKey(id)),
    ];
    final isMulti = orderedQuestionIds.length > 1;
    final winnerChanged = runA.winningChoice != runB.winningChoice;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Compare Responses'),
        actions: [
          IconButton(
            tooltip: 'Swap Run A and Run B',
            onPressed: _swapRuns,
            icon: const Icon(Icons.swap_horiz_rounded),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 32),
        children: [
          Text(
            widget.templateName,
            style: theme.textTheme.labelLarge?.copyWith(
              color: colorScheme.primary,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            widget.prompt,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _RunSelectorCard(
                  badge: 'Run A • #$runNumberA',
                  outcome: runA,
                  timestampText: _formatTimestamp(runA.timestamp),
                  accentColor: colorScheme.secondary,
                  onTap: () => _pickRun(pickingA: true),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filledTonal(
                tooltip: 'Swap A and B',
                onPressed: _swapRuns,
                icon: const Icon(Icons.swap_horiz_rounded, size: 20),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _RunSelectorCard(
                  badge: 'Run B • #$runNumberB',
                  outcome: runB,
                  timestampText: _formatTimestamp(runB.timestamp),
                  accentColor: colorScheme.primary,
                  onTap: () => _pickRun(pickingA: false),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (!isMulti) ...[
            _WinnerComparisonBanner(
              runA: runA.primaryOutcome,
              runB: runB.primaryOutcome,
              winnerChanged: winnerChanged,
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Text(
                  'Option-by-Option Shift (A → B)',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const Spacer(),
                _LegendDot(color: colorScheme.secondary, label: 'Run A'),
                const SizedBox(width: 10),
                _LegendDot(color: colorScheme.primary, label: 'Run B'),
              ],
            ),
            const SizedBox(height: 10),
            ...CompareResponsesScreen.computeOptionDeltas(runA, runB).map(
              (delta) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _OptionComparisonCard(
                  delta: delta,
                  isWinnerB: delta.option == runB.winningChoice,
                  isWinnerA: delta.option == runA.winningChoice,
                ),
              ),
            ),
          ] else ...[
            Row(
              children: [
                Text(
                  'Per-Question Comparison (${orderedQuestionIds.length})',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const Spacer(),
                _LegendDot(color: colorScheme.secondary, label: 'Run A'),
                const SizedBox(width: 10),
                _LegendDot(color: colorScheme.primary, label: 'Run B'),
              ],
            ),
            const SizedBox(height: 12),
            ...List<Widget>.generate(orderedQuestionIds.length, (i) {
              final qId = orderedQuestionIds[i];
              final qA = mapA[qId];
              final qB = mapB[qId];
              final title = qB?.questionTitle ?? qA?.questionTitle ?? qId;
              final qPrompt = qB?.prompt ?? qA?.prompt ?? '';
              final qDeltas =
                  CompareResponsesScreen.computeQuestionDeltas(qA, qB);
              final qChanged = qA != null &&
                  qB != null &&
                  qA.winningChoice != qB.winningChoice;

              return Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: colorScheme.surfaceContainerLow,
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
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: colorScheme.primaryContainer,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              'Q${i + 1}',
                              style: theme.textTheme.labelSmall?.copyWith(
                                fontWeight: FontWeight.w800,
                                color: colorScheme.onPrimaryContainer,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              title,
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          if (qA != null && qB != null)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: qChanged
                                    ? colorScheme.tertiaryContainer
                                    : colorScheme.primaryContainer
                                        .withValues(alpha: 0.6),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                qChanged ? 'Top Choice Changed' : 'Same #1',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: qChanged
                                      ? colorScheme.onTertiaryContainer
                                      : colorScheme.onPrimaryContainer,
                                ),
                              ),
                            ),
                        ],
                      ),
                      if (qPrompt.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          qPrompt,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                      const SizedBox(height: 10),
                      ...qDeltas.map(
                        (delta) => Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: _OptionComparisonCard(
                            delta: delta,
                            isWinnerA: delta.option == qA?.winningChoice,
                            isWinnerB: delta.option == qB?.winningChoice,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ],
          if ((runA.inputSummary?.trim().isNotEmpty ?? false) ||
              (runB.inputSummary?.trim().isNotEmpty ?? false)) ...[
            const SizedBox(height: 12),
            Text(
              'Input Context Compared',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: colorScheme.surfaceContainerLow,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: colorScheme.outlineVariant),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _ContextLine(
                    label: 'Run A (#$runNumberA)',
                    text: runA.inputSummary ?? 'No text summary recorded',
                    color: colorScheme.secondary,
                  ),
                  const Divider(height: 18),
                  _ContextLine(
                    label: 'Run B (#$runNumberB)',
                    text: runB.inputSummary ?? 'No text summary recorded',
                    color: colorScheme.primary,
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _RunSelectorCard extends StatelessWidget {
  final String badge;
  final DecisionOutcome outcome;
  final String timestampText;
  final Color accentColor;
  final VoidCallback onTap;

  const _RunSelectorCard({
    required this.badge,
    required this.outcome,
    required this.timestampText,
    required this.accentColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Material(
      color: colorScheme.surfaceContainerLowest,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: accentColor.withValues(alpha: 0.55),
              width: 1.4,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: accentColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      badge,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: accentColor,
                      ),
                    ),
                  ),
                  Icon(
                    Icons.expand_more_rounded,
                    size: 16,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ],
              ),
              if (outcome.imageBytes != null) ...[
                const SizedBox(height: 8),
                Container(
                  height: 76,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Image.memory(
                    outcome.imageBytes!,
                    height: 76,
                    width: double.infinity,
                    fit: BoxFit.contain,
                    gaplessPlayback: true,
                    errorBuilder: (_, _, _) => Container(
                      height: 76,
                      width: double.infinity,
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
              ],
              const SizedBox(height: 6),
              Text(
                outcome.isMultiQuestion
                    ? '${outcome.questionOutcomes.length} questions'
                    : outcome.winningChoice,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                outcome.isMultiQuestion
                    ? timestampText
                    : '${outcome.winningPercentage}% • $timestampText',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WinnerComparisonBanner extends StatelessWidget {
  final QuestionOutcome runA;
  final QuestionOutcome runB;
  final bool winnerChanged;

  const _WinnerComparisonBanner({
    required this.runA,
    required this.runB,
    required this.winnerChanged,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final winnerDelta = runB.winningPercentage - runA.winningPercentage;
    final deltaSign = winnerDelta > 0 ? '+' : '';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: winnerChanged
            ? colorScheme.tertiaryContainer
            : colorScheme.primaryContainer.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: winnerChanged
              ? colorScheme.tertiary.withValues(alpha: 0.45)
              : colorScheme.primary.withValues(alpha: 0.35),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            winnerChanged
                ? Icons.shuffle_rounded
                : Icons.verified_rounded,
            color: winnerChanged
                ? colorScheme.onTertiaryContainer
                : colorScheme.onPrimaryContainer,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  winnerChanged ? 'Top Choice Changed' : 'Same Top Choice',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: winnerChanged
                        ? colorScheme.onTertiaryContainer
                        : colorScheme.onPrimaryContainer,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  winnerChanged
                      ? 'Shifted from "${runA.winningChoice}" (${runA.winningPercentage}%) to "${runB.winningChoice}" (${runB.winningPercentage}%).'
                      : '"${runB.winningChoice}" remained #1 (${runA.winningPercentage}% → ${runB.winningPercentage}%, $deltaSign$winnerDelta%).',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: winnerChanged
                        ? colorScheme.onTertiaryContainer
                        : colorScheme.onPrimaryContainer,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _OptionComparisonCard extends StatelessWidget {
  final OptionDelta delta;
  final bool isWinnerA;
  final bool isWinnerB;

  const _OptionComparisonCard({
    required this.delta,
    required this.isWinnerA,
    required this.isWinnerB,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final diff = delta.deltaPercent;

    final Color deltaBg;
    final Color deltaFg;
    final String deltaText;
    if (diff > 0) {
      deltaBg = Colors.green.withValues(alpha: 0.14);
      deltaFg = Colors.green.shade800;
      deltaText = '+$diff%';
    } else if (diff < 0) {
      deltaBg = colorScheme.errorContainer;
      deltaFg = colorScheme.onErrorContainer;
      deltaText = '$diff%';
    } else {
      deltaBg = colorScheme.surfaceContainerHighest;
      deltaFg = colorScheme.onSurfaceVariant;
      deltaText = '0%';
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isWinnerB ? colorScheme.primary : colorScheme.outlineVariant,
          width: isWinnerB ? 1.4 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  delta.option,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: isWinnerB ? FontWeight.w700 : FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: deltaBg,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  deltaText,
                  style: theme.textTheme.labelSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: deltaFg,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _StackedBarRow(
            label: 'A',
            probability: delta.probA,
            percentage: delta.percentA,
            color: colorScheme.secondary,
            isWinner: isWinnerA,
          ),
          const SizedBox(height: 6),
          _StackedBarRow(
            label: 'B',
            probability: delta.probB,
            percentage: delta.percentB,
            color: colorScheme.primary,
            isWinner: isWinnerB,
          ),
        ],
      ),
    );
  }
}

class _StackedBarRow extends StatelessWidget {
  final String label;
  final double probability;
  final int percentage;
  final Color color;
  final bool isWinner;

  const _StackedBarRow({
    required this.label,
    required this.probability,
    required this.percentage,
    required this.color,
    required this.isWinner,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Row(
      children: [
        SizedBox(
          width: 18,
          child: Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0, end: probability.clamp(0.0, 1.0)),
            duration: const Duration(milliseconds: 420),
            curve: Curves.easeOutCubic,
            builder: (context, value, _) {
              return ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: value,
                  minHeight: 7,
                  backgroundColor: colorScheme.surfaceContainerHighest,
                  valueColor: AlwaysStoppedAnimation<Color>(color),
                ),
              );
            },
          ),
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: 42,
          child: Text(
            '$percentage%',
            textAlign: TextAlign.right,
            style: theme.textTheme.labelMedium?.copyWith(
              fontWeight: isWinner ? FontWeight.w800 : FontWeight.w600,
              color: isWinner ? color : colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }
}

class _LegendDot extends StatelessWidget {
  final Color color;
  final String label;

  const _LegendDot({
    required this.color,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                fontWeight: FontWeight.w600,
              ),
        ),
      ],
    );
  }
}

class _ContextLine extends StatelessWidget {
  final String label;
  final String text;
  final Color color;

  const _ContextLine({
    required this.label,
    required this.text,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            fontWeight: FontWeight.w700,
            color: color,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          text,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}
