import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../models/decision_outcome.dart';
import '../models/decision_template.dart';
import '../services/gemini_chat_service.dart';
import '../services/result_share_service.dart';
import '../widgets/share_result_sheet.dart';
import 'compare_responses_screen.dart';
import 'gemini_chat_screen.dart';

enum ResultAction {
  decideAgain,
  done,
  delete,
}

class ResultScreen extends StatelessWidget {
  final DecisionOutcome outcome;
  final Uint8List? imagePreviewBytes;
  final List<DecisionOutcome> templateHistory;
  final bool allowDelete;
  final ResultShareService shareService;
  final GeminiChatService? chatService;
  final Future<void> Function()? onOpenApiSettings;

  const ResultScreen({
    super.key,
    required this.outcome,
    this.imagePreviewBytes,
    this.templateHistory = const <DecisionOutcome>[],
    this.allowDelete = false,
    this.shareService = const ResultShareService(),
    this.chatService,
    this.onOpenApiSettings,
  });

  List<DecisionOutcome> get _comparableOutcomes {
    final map = <String, DecisionOutcome>{
      for (final item in templateHistory) item.id: item,
      outcome.id: outcome,
    };
    final list = map.values.toList()
      ..sort((a, b) => b.timestamp.compareTo(a.timestamp));
    return list;
  }

  void _openCompare(BuildContext context, List<DecisionOutcome> comparable) {
    final currentIndex = comparable.indexWhere((o) => o.id == outcome.id);
    final previousIndex =
        currentIndex >= 0 && currentIndex + 1 < comparable.length
            ? currentIndex + 1
            : (currentIndex == 0 ? 1 : 0);

    Navigator.push<void>(
      context,
      MaterialPageRoute<void>(
        builder: (_) => CompareResponsesScreen(
          templateName: outcome.templateName,
          prompt: outcome.isMultiQuestion
              ? '${outcome.questionOutcomes.length} questions evaluated together'
              : outcome.prompt,
          outcomes: comparable,
          initialRunBId: outcome.id,
          initialRunAId: comparable[previousIndex].id,
        ),
      ),
    );
  }

  static Future<void> showQuestionProbabilitiesDialog(
    BuildContext context, {
    required int index,
    required QuestionOutcome questionOutcome,
    VoidCallback? onDiscussWithAi,
  }) {
    return showDialog<void>(
      context: context,
      builder: (dialogContext) => _QuestionProbabilitiesDialog(
        index: index,
        questionOutcome: questionOutcome,
        onDiscussWithAi: onDiscussWithAi == null
            ? null
            : () {
                Navigator.pop(dialogContext);
                onDiscussWithAi();
              },
      ),
    );
  }

  void _openDiscussWithGemini(
    BuildContext context, {
    required QuestionOutcome question,
    required Uint8List? imageBytes,
  }) {
    Navigator.push<void>(
      context,
      MaterialPageRoute<void>(
        builder: (_) => GeminiChatScreen(
          outcome: outcome,
          questionOutcome: question,
          imageBytes: imageBytes,
          chatService: chatService ?? GeminiChatService(),
          onOpenApiSettings: onOpenApiSettings,
        ),
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete Decision?'),
        content: Text(
          'Remove "${outcome.headlineSummary}" (${outcome.templateName}) from your recent decisions?',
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

    if (confirmed == true && context.mounted) {
      Navigator.pop(context, ResultAction.delete);
    }
  }

  void _openFullScreenImage(BuildContext context, Uint8List bytes) {
    showDialog<void>(
      context: context,
      barrierColor: Colors.black87,
      builder: (dialogContext) => Dialog.fullscreen(
        backgroundColor: Colors.black,
        child: Stack(
          children: [
            Center(
              child: InteractiveViewer(
                minScale: 0.8,
                maxScale: 4.0,
                child: Image.memory(
                  bytes,
                  fit: BoxFit.contain,
                  gaplessPlayback: true,
                ),
              ),
            ),
            Positioned(
              top: 12,
              right: 12,
              child: SafeArea(
                child: IconButton.filledTonal(
                  tooltip: 'Close image',
                  onPressed: () => Navigator.pop(dialogContext),
                  icon: const Icon(Icons.close_rounded),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final comparable = _comparableOutcomes;
    final canCompare = comparable.length >= 2;
    final effectiveImageBytes = imagePreviewBytes ?? outcome.imageBytes;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          outcome.isMultiQuestion ? 'Decision Results' : 'Decision Result',
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        actions: [
          IconButton(
            tooltip: 'Share result',
            onPressed: () => ShareResultSheet.show(
              context,
              outcome: outcome,
              shareService: shareService,
            ),
            icon: const Icon(Icons.share_outlined),
          ),
          if (allowDelete)
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: IconButton(
                tooltip: 'Delete decision',
                onPressed: () => _confirmDelete(context),
                icon: Icon(
                  Icons.delete_outline_rounded,
                  color: colorScheme.error,
                ),
              ),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 110),
        children: [
          if (outcome.isMultiQuestion)
            _MultiQuestionOverviewCard(
              outcome: outcome,
              onTapQuestion: (index, question) =>
                  ResultScreen.showQuestionProbabilitiesDialog(
                context,
                index: index,
                questionOutcome: question,
                onDiscussWithAi: () => _openDiscussWithGemini(
                  context,
                  question: question,
                  imageBytes: effectiveImageBytes,
                ),
              ),
              onDiscussQuestion: (question) => _openDiscussWithGemini(
                context,
                question: question,
                imageBytes: effectiveImageBytes,
              ),
            )
          else
            _WinningChoiceCard(questionOutcome: outcome.primaryOutcome),
          const SizedBox(height: 14),
          if (!outcome.isMultiQuestion) ...[
            Material(
              color: colorScheme.primaryContainer.withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(18),
              child: InkWell(
                key: const Key('result_discuss_with_gemini_button'),
                onTap: () => _openDiscussWithGemini(
                  context,
                  question: outcome.primaryOutcome,
                  imageBytes: effectiveImageBytes,
                ),
                borderRadius: BorderRadius.circular(18),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 13,
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: <Color>[
                              colorScheme.primary,
                              colorScheme.tertiary,
                            ],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(11),
                        ),
                        alignment: Alignment.center,
                        child: Icon(
                          Icons.auto_awesome_rounded,
                          size: 18,
                          color: colorScheme.onPrimary,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Discuss result with AI',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.labelLarge?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              effectiveImageBytes != null
                                  ? 'Ask why this won or explore alternatives (with photo)'
                                  : 'Ask why this won or explore alternatives',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        Icons.chevron_right_rounded,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
          ],
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => ShareResultSheet.show(
                    context,
                    outcome: outcome,
                    shareService: shareService,
                  ),
                  style: OutlinedButton.styleFrom(
                    backgroundColor: theme.brightness == Brightness.light
                        ? Colors.white
                        : colorScheme.surfaceContainerLow,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  icon: const Icon(Icons.share_rounded, size: 17),
                  label: const Text('Share Result'),
                ),
              ),
              if (canCompare) ...[
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.tonalIcon(
                    onPressed: () => _openCompare(context, comparable),
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    icon: const Icon(Icons.compare_arrows_rounded, size: 17),
                    label: const Text('Compare'),
                  ),
                ),
              ],
            ],
          ),
          if (canCompare) ...[
            const SizedBox(height: 6),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(
                'Compare with previous responses (${comparable.length} runs saved)',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
          if (effectiveImageBytes != null) ...[
            const SizedBox(height: 14),
            Material(
              color: colorScheme.surfaceContainerLow,
              borderRadius: BorderRadius.circular(18),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => _openFullScreenImage(context, effectiveImageBytes),
                child: Stack(
                  children: [
                    Image.memory(
                      effectiveImageBytes,
                      height: 220,
                      width: double.infinity,
                      fit: BoxFit.contain,
                      gaplessPlayback: true,
                      errorBuilder: (_, _, _) => Container(
                        height: 140,
                        width: double.infinity,
                        color: colorScheme.surfaceContainerHighest,
                        alignment: Alignment.center,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.broken_image_outlined,
                              color: colorScheme.onSurfaceVariant,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Unable to display saved image',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Positioned(
                      right: 10,
                      bottom: 10,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.65),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.zoom_out_map_rounded,
                              size: 14,
                              color: Colors.white,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              'Tap to view',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
          if (!outcome.isMultiQuestion) ...[
            const SizedBox(height: 22),
            Row(
              children: [
                Text(
                  'Score Breakdown',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const Spacer(),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '${outcome.rankedOptions.length} options',
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ...List<Widget>.generate(outcome.rankedOptions.length, (index) {
              final item = outcome.rankedOptions[index];
              final isWinner = index == 0;
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _ProbabilityRowCard(
                  rank: index + 1,
                  optionScore: item,
                  isWinner: isWinner,
                ),
              );
            }),
          ],
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: theme.brightness == Brightness.light
                  ? Colors.white
                  : colorScheme.surfaceContainerLow,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.auto_awesome_rounded,
                      size: 16,
                      color: colorScheme.primary,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        outcome.templateName,
                        style: theme.textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Text(
                      outcome.mediaType.displayLabel,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
                if (!outcome.isMultiQuestion) ...[
                  const SizedBox(height: 6),
                  Text(
                    outcome.prompt,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
                if (effectiveImageBytes == null &&
                    outcome.mediaType == MediaType.image) ...[
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Icon(
                        Icons.image_not_supported_outlined,
                        size: 16,
                        color: colorScheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Image preview was not saved for this earlier decision.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
                if (outcome.inputSummary != null &&
                    outcome.inputSummary!.trim().isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    outcome.inputSummary!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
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

class _MultiQuestionOverviewCard extends StatelessWidget {
  final DecisionOutcome outcome;
  final void Function(int index, QuestionOutcome question) onTapQuestion;
  final ValueChanged<QuestionOutcome> onDiscussQuestion;

  const _MultiQuestionOverviewCard({
    required this.outcome,
    required this.onTapQuestion,
    required this.onDiscussQuestion,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: <Color>[
            colorScheme.primaryContainer,
            colorScheme.secondaryContainer,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: colorScheme.primary.withValues(alpha: 0.35),
          width: 1.5,
        ),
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
                  color: colorScheme.primary,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.stars_rounded,
                      size: 14,
                      color: colorScheme.onPrimary,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      '${outcome.questionOutcomes.length} Questions Scored',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colorScheme.onPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ...List<Widget>.generate(outcome.questionOutcomes.length, (index) {
            final q = outcome.questionOutcomes[index];
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Material(
                color: colorScheme.surface.withValues(alpha: 0.85),
                borderRadius: BorderRadius.circular(14),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  key: Key('overview_question_tile_${q.questionId}'),
                  onTap: () => onTapQuestion(index, q),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                q.questionTitle,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: colorScheme.onSurfaceVariant,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                q.winningChoice,
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (q.score != null) ...[
                          Container(
                            margin: const EdgeInsets.only(right: 8),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: colorScheme.tertiaryContainer,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              'Score ${q.score!.toStringAsFixed(2)}',
                              style: theme.textTheme.labelSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: colorScheme.onTertiaryContainer,
                              ),
                            ),
                          ),
                        ],
                        Text(
                          '${q.winningPercentage}%',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: colorScheme.primary,
                          ),
                        ),
                        const SizedBox(width: 2),
                        Icon(
                          Icons.chevron_right_rounded,
                          size: 18,
                          color: colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 4),
                        IconButton.filledTonal(
                          key: Key('overview_discuss_question_${q.questionId}'),
                          tooltip: 'Discuss result with AI',
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.all(6),
                          constraints: const BoxConstraints(
                            minWidth: 32,
                            minHeight: 32,
                          ),
                          onPressed: () => onDiscussQuestion(q),
                          icon:
                              const Icon(Icons.auto_awesome_rounded, size: 16),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          }),
          const SizedBox(height: 4),
          Row(
            children: [
              Icon(
                Icons.touch_app_rounded,
                size: 14,
                color: colorScheme.onPrimaryContainer.withValues(alpha: 0.8),
              ),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  'Tap any result to view full probabilities',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onPrimaryContainer.withValues(alpha: 0.8),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _QuestionProbabilitiesDialog extends StatelessWidget {
  final int index;
  final QuestionOutcome questionOutcome;
  final VoidCallback? onDiscussWithAi;

  const _QuestionProbabilitiesDialog({
    required this.index,
    required this.questionOutcome,
    this.onDiscussWithAi,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final ranked = questionOutcome.rankedOptions;
    final maxDialogHeight = MediaQuery.sizeOf(context).height * 0.82;

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 520,
          maxHeight: maxDialogHeight,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 10, 12),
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
                          'Q${index + 1}',
                          style: theme.textTheme.labelSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: colorScheme.onPrimaryContainer,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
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
                          questionOutcome.questionType.displayLabel,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const Spacer(),
                      IconButton(
                        tooltip: 'Close',
                        visualDensity: VisualDensity.compact,
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: Text(
                      questionOutcome.questionTitle,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  if (questionOutcome.prompt.trim().isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: Text(
                        questionOutcome.prompt,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      Text(
                        '${ranked.length} options',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (questionOutcome.score != null)
                        Text(
                          'Expected score: ${questionOutcome.score!.toStringAsFixed(2)}',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: colorScheme.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      if (questionOutcome.confidence != null)
                        Text(
                          'Confidence ${(questionOutcome.confidence! * 100).round()}%',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: colorScheme.outlineVariant),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: List<Widget>.generate(ranked.length, (i) {
                    return Padding(
                      padding:
                          EdgeInsets.only(bottom: i < ranked.length - 1 ? 8 : 0),
                      child: _ProbabilityRowCard(
                        rank: i + 1,
                        optionScore: ranked[i],
                        isWinner: i == 0,
                      ),
                    );
                  }),
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
              decoration: BoxDecoration(
                color: colorScheme.surfaceContainerLowest,
                border: Border(
                  top: BorderSide(color: colorScheme.outlineVariant),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  if (onDiscussWithAi != null) ...[
                    FilledButton.tonalIcon(
                      key: Key(
                        'section_discuss_question_${questionOutcome.questionId}',
                      ),
                      onPressed: onDiscussWithAi,
                      style: FilledButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                      ),
                      icon: const Icon(Icons.auto_awesome_rounded, size: 16),
                      label: const Text('Discuss result with AI'),
                    ),
                    const SizedBox(width: 8),
                  ],
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Close'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WinningChoiceCard extends StatelessWidget {
  final QuestionOutcome questionOutcome;

  const _WinningChoiceCard({required this.questionOutcome});

  String get _strengthLabel {
    final pct = questionOutcome.winningPercentage;
    if (pct >= 75) return 'Strong pick';
    if (pct >= 55) return 'Good match';
    return 'Close call';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: <Color>[
            colorScheme.primaryContainer,
            colorScheme.secondaryContainer,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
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
                  color: colorScheme.primary,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.stars_rounded,
                      size: 14,
                      color: colorScheme.onPrimary,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      'Top Choice',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colorScheme.onPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                _strengthLabel,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: colorScheme.onPrimaryContainer,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              if (questionOutcome.score != null)
                Text(
                  'Score ${questionOutcome.score!.toStringAsFixed(2)}',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: colorScheme.onPrimaryContainer,
                    fontWeight: FontWeight.w700,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      questionOutcome.winningChoice,
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: colorScheme.onPrimaryContainer,
                        height: 1.2,
                      ),
                    ),
                    if (questionOutcome.confidence != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        'AI confidence ${(questionOutcome.confidence! * 100).round()}%',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onPrimaryContainer
                              .withValues(alpha: 0.8),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 14),
              TweenAnimationBuilder<double>(
                tween: Tween<double>(
                  begin: 0,
                  end: questionOutcome.winningProbability.clamp(0.0, 1.0),
                ),
                duration: const Duration(milliseconds: 600),
                curve: Curves.easeOutCubic,
                builder: (context, value, _) {
                  return SizedBox(
                    width: 68,
                    height: 68,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        SizedBox(
                          width: 68,
                          height: 68,
                          child: CircularProgressIndicator(
                            value: value,
                            strokeWidth: 6.5,
                            strokeCap: StrokeCap.round,
                            backgroundColor:
                                colorScheme.surface.withValues(alpha: 0.5),
                            valueColor: AlwaysStoppedAnimation<Color>(
                              colorScheme.primary,
                            ),
                          ),
                        ),
                        Text(
                          '${questionOutcome.winningPercentage}%',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: colorScheme.primary,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ProbabilityRowCard extends StatelessWidget {
  final int rank;
  final OptionScore optionScore;
  final bool isWinner;

  const _ProbabilityRowCard({
    required this.rank,
    required this.optionScore,
    required this.isWinner,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isLight = theme.brightness == Brightness.light;

    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: isWinner
            ? colorScheme.primaryContainer.withValues(alpha: isLight ? 0.35 : 0.25)
            : (isLight ? Colors.white : colorScheme.surfaceContainerLow),
        borderRadius: BorderRadius.circular(18),
        border: isWinner
            ? Border.all(
                color: colorScheme.primary.withValues(alpha: 0.5),
                width: 1.4,
              )
            : null,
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
                  color: isWinner
                      ? colorScheme.primary
                      : colorScheme.surfaceContainerHighest,
                  shape: BoxShape.circle,
                ),
                child: Text(
                  '$rank',
                  style: theme.textTheme.labelSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: isWinner
                        ? colorScheme.onPrimary
                        : colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  optionScore.option,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: isWinner ? FontWeight.w700 : FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${optionScore.percentage}%',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: isWinner
                      ? colorScheme.primary
                      : colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0, end: optionScore.probability),
            duration: Duration(
              milliseconds: 450 + (rank.clamp(1, 10) * 45),
            ),
            curve: Curves.easeOutCubic,
            builder: (context, value, _) {
              return ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: value,
                  minHeight: 8,
                  backgroundColor: colorScheme.surfaceContainerHighest,
                  valueColor: AlwaysStoppedAnimation<Color>(
                    isWinner ? colorScheme.primary : colorScheme.secondary,
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
