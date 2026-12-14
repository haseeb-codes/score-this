import 'package:flutter/material.dart';

import '../models/decision_outcome.dart';
import '../models/decision_template.dart';

class RecentTabView extends StatefulWidget {
  final List<DecisionOutcome> history;
  final int Function(String templateId) runCountForTemplate;
  final Future<void> Function() onRefresh;
  final ValueChanged<DecisionOutcome> onOpenOutcome;
  final ValueChanged<DecisionOutcome>? onDiscussOutcome;
  final ValueChanged<DecisionOutcome> onShareOutcome;
  final ValueChanged<DecisionOutcome> onDeleteOutcome;
  final ValueChanged<DecisionOutcome> onCompareTemplate;
  final VoidCallback onClearAll;
  final VoidCallback onBrowseTemplates;

  const RecentTabView({
    super.key,
    required this.history,
    required this.runCountForTemplate,
    required this.onRefresh,
    required this.onOpenOutcome,
    this.onDiscussOutcome,
    required this.onShareOutcome,
    required this.onDeleteOutcome,
    required this.onCompareTemplate,
    required this.onClearAll,
    required this.onBrowseTemplates,
  });

  @override
  State<RecentTabView> createState() => _RecentTabViewState();
}

class _RecentTabViewState extends State<RecentTabView> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';
  String? _selectedTemplateId;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<MapEntry<String, String>> get _templateFilters {
    final seen = <String, String>{};
    for (final item in widget.history) {
      seen.putIfAbsent(item.templateId, () => item.templateName);
    }
    return seen.entries.toList();
  }

  List<DecisionOutcome> get _filteredHistory {
    final normalized = _query.trim().toLowerCase();
    return widget.history.where((outcome) {
      if (_selectedTemplateId != null &&
          outcome.templateId != _selectedTemplateId) {
        return false;
      }
      if (normalized.isEmpty) return true;
      return outcome.headlineSummary.toLowerCase().contains(normalized) ||
          outcome.templateName.toLowerCase().contains(normalized) ||
          (outcome.inputSummary?.toLowerCase().contains(normalized) ?? false);
    }).toList();
  }

  String _formatTimestamp(DateTime timestamp) {
    final diff = DateTime.now().difference(timestamp);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inHours < 1) return '${diff.inMinutes}m ago';
    if (diff.inDays < 1) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    const months = <String>[
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${months[timestamp.month - 1]} ${timestamp.day}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final templateFilters = _templateFilters;

    if (_selectedTemplateId != null &&
        !templateFilters.any((entry) => entry.key == _selectedTemplateId)) {
      _selectedTemplateId = null;
    }

    final filtered = _filteredHistory;

    return RefreshIndicator(
      onRefresh: widget.onRefresh,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
        children: [
          Row(
            children: [
              Text(
                'Recent Decisions',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(width: 8),
              if (widget.history.isNotEmpty)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '${widget.history.length}',
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              const Spacer(),
              if (widget.history.isNotEmpty)
                TextButton.icon(
                  onPressed: widget.onClearAll,
                  style: TextButton.styleFrom(
                    foregroundColor: colorScheme.error,
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                  icon: const Icon(Icons.delete_sweep_outlined, size: 18),
                  label: const Text('Clear All'),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Review, compare, or share decisions you have already run.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          if (widget.history.isEmpty) ...[
            const SizedBox(height: 24),
            Container(
              padding: const EdgeInsets.all(28),
              decoration: BoxDecoration(
                color: theme.brightness == Brightness.light
                    ? Colors.white
                    : colorScheme.surfaceContainerLow,
                borderRadius: BorderRadius.circular(22),
              ),
              child: Column(
                children: [
                  Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      color: colorScheme.primaryContainer,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    alignment: Alignment.center,
                    child: Icon(
                      Icons.history_toggle_off_rounded,
                      size: 28,
                      color: colorScheme.onPrimaryContainer,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'No recent decisions yet',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Run any template and your scored results will appear here.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 18),
                  FilledButton.icon(
                    onPressed: widget.onBrowseTemplates,
                    icon: const Icon(Icons.dashboard_customize_outlined,
                        size: 18),
                    label: const Text('Browse Templates'),
                  ),
                ],
              ),
            ),
          ] else ...[
            const SizedBox(height: 12),
            TextField(
              controller: _searchController,
              onChanged: (value) => setState(() => _query = value),
              decoration: InputDecoration(
                hintText: 'Search results or templates...',
                prefixIcon: const Icon(Icons.search_rounded, size: 20),
                suffixIcon: _query.isNotEmpty
                    ? IconButton(
                        tooltip: 'Clear search',
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _query = '');
                        },
                        icon: const Icon(Icons.close_rounded, size: 18),
                      )
                    : null,
                isDense: true,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              ),
            ),
            if (templateFilters.length > 1) ...[
              const SizedBox(height: 10),
              SizedBox(
                height: 36,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    FilterChip(
                      label: const Text('All'),
                      selected: _selectedTemplateId == null,
                      onSelected: (_) =>
                          setState(() => _selectedTemplateId = null),
                      visualDensity: VisualDensity.compact,
                      showCheckmark: false,
                    ),
                    const SizedBox(width: 8),
                    ...templateFilters.map(
                      (entry) => Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: FilterChip(
                          label: Text(entry.value),
                          selected: _selectedTemplateId == entry.key,
                          onSelected: (_) => setState(
                            () => _selectedTemplateId =
                                _selectedTemplateId == entry.key
                                    ? null
                                    : entry.key,
                          ),
                          visualDensity: VisualDensity.compact,
                          showCheckmark: false,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 14),
            if (filtered.isEmpty)
              Container(
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  color: colorScheme.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: colorScheme.outlineVariant),
                ),
                child: Column(
                  children: [
                    Text(
                      'No runs match your filter',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 10),
                    OutlinedButton(
                      onPressed: () {
                        _searchController.clear();
                        setState(() {
                          _query = '';
                          _selectedTemplateId = null;
                        });
                      },
                      child: const Text('Show All Runs'),
                    ),
                  ],
                ),
              )
            else
              ...filtered.map((outcome) {
                final templateRuns =
                    widget.runCountForTemplate(outcome.templateId);
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _RecentOutcomeCard(
                    outcome: outcome,
                    relativeTime: _formatTimestamp(outcome.timestamp),
                    canCompare: templateRuns >= 2,
                    onTap: () => widget.onOpenOutcome(outcome),
                    onDiscuss: widget.onDiscussOutcome == null
                        ? null
                        : () => widget.onDiscussOutcome!(outcome),
                    onShare: () => widget.onShareOutcome(outcome),
                    onCompare: templateRuns >= 2
                        ? () => widget.onCompareTemplate(outcome)
                        : null,
                    onDelete: () => widget.onDeleteOutcome(outcome),
                  ),
                );
              }),
          ],
        ],
      ),
    );
  }
}

class _RecentOutcomeCard extends StatelessWidget {
  final DecisionOutcome outcome;
  final String relativeTime;
  final bool canCompare;
  final VoidCallback onTap;
  final VoidCallback? onDiscuss;
  final VoidCallback onShare;
  final VoidCallback? onCompare;
  final VoidCallback onDelete;

  const _RecentOutcomeCard({
    required this.outcome,
    required this.relativeTime,
    required this.canCompare,
    required this.onTap,
    this.onDiscuss,
    required this.onShare,
    this.onCompare,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final thumbnailBytes = outcome.imageBytes;

    final isLight = theme.brightness == Brightness.light;
    return Material(
      color: isLight ? Colors.white : colorScheme.surfaceContainerLow,
      borderRadius: BorderRadius.circular(18),
      elevation: isLight ? 0.5 : 0,
      shadowColor: Colors.black.withValues(alpha: 0.08),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 10, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  if (thumbnailBytes != null) ...[
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: Image.memory(
                        thumbnailBytes,
                        width: 48,
                        height: 48,
                        fit: BoxFit.cover,
                        gaplessPlayback: true,
                        errorBuilder: (_, _, _) => Container(
                          width: 48,
                          height: 48,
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
                      width: 48,
                      height: 48,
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
                              ? '${outcome.templateName} • ${outcome.questionOutcomes.length} questions • $relativeTime'
                              : '${outcome.templateName} • $relativeTime',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                        if (outcome.inputSummary != null &&
                            outcome.inputSummary!.trim().isNotEmpty) ...[
                          const SizedBox(height: 3),
                          Text(
                            outcome.inputSummary!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: colorScheme.onSurfaceVariant
                                  .withValues(alpha: 0.85),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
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
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  if (canCompare && onCompare != null)
                    TextButton.icon(
                      onPressed: onCompare,
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                      ),
                      icon: const Icon(Icons.compare_arrows_rounded, size: 16),
                      label: const Text('Compare'),
                    ),
                  const Spacer(),
                  if (onDiscuss != null && !outcome.isMultiQuestion)
                    IconButton(
                      tooltip: 'Discuss result with AI',
                      visualDensity: VisualDensity.compact,
                      onPressed: onDiscuss,
                      icon: Icon(
                        Icons.forum_outlined,
                        size: 19,
                        color: colorScheme.primary,
                      ),
                    ),
                  IconButton(
                    tooltip: 'Share result',
                    visualDensity: VisualDensity.compact,
                    onPressed: onShare,
                    icon: Icon(
                      Icons.share_outlined,
                      size: 19,
                      color: colorScheme.primary,
                    ),
                  ),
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
            ],
          ),
        ),
      ),
    );
  }
}
