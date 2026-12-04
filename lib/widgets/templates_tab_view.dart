import 'package:flutter/material.dart';

import '../models/decision_template.dart';
import '../repositories/decision_repository.dart';

enum _TemplateFilter {
  all,
  preStored,
  custom,
  text,
  picture;

  String get label {
    switch (this) {
      case _TemplateFilter.all:
        return 'All';
      case _TemplateFilter.preStored:
        return 'Pre-stored';
      case _TemplateFilter.custom:
        return 'Custom';
      case _TemplateFilter.text:
        return 'Text';
      case _TemplateFilter.picture:
        return 'Picture';
    }
  }
}

class TemplatesTabView extends StatefulWidget {
  final List<DecisionTemplate> templates;
  final int Function(String templateId) runCountForTemplate;
  final Future<void> Function() onRefresh;
  final ValueChanged<DecisionTemplate> onSelectTemplate;
  final ValueChanged<DecisionTemplate> onEditTemplate;
  final ValueChanged<DecisionTemplate> onDeleteTemplate;
  final ValueChanged<DecisionTemplate> onCompareRuns;
  final VoidCallback onCreateTemplate;
  final VoidCallback onImportJson;

  const TemplatesTabView({
    super.key,
    required this.templates,
    required this.runCountForTemplate,
    required this.onRefresh,
    required this.onSelectTemplate,
    required this.onEditTemplate,
    required this.onDeleteTemplate,
    required this.onCompareRuns,
    required this.onCreateTemplate,
    required this.onImportJson,
  });

  @override
  State<TemplatesTabView> createState() => _TemplatesTabViewState();
}

class _TemplatesTabViewState extends State<TemplatesTabView> {
  final TextEditingController _searchController = TextEditingController();
  _TemplateFilter _activeFilter = _TemplateFilter.all;
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<DecisionTemplate> get _filteredTemplates {
    final normalized = _query.trim().toLowerCase();
    return widget.templates.where((t) {
      final isPreStored = DecisionRepository.isStarterTemplateId(t.id);
      switch (_activeFilter) {
        case _TemplateFilter.all:
          break;
        case _TemplateFilter.preStored:
          if (!isPreStored) return false;
          break;
        case _TemplateFilter.custom:
          if (isPreStored) return false;
          break;
        case _TemplateFilter.text:
          if (t.mediaType != MediaType.text) return false;
          break;
        case _TemplateFilter.picture:
          if (t.mediaType != MediaType.image) return false;
          break;
      }

      if (normalized.isEmpty) return true;
      if (t.name.toLowerCase().contains(normalized)) return true;
      if (t.prompt.toLowerCase().contains(normalized)) return true;
      if (t.questions.any(
        (q) =>
            q.title.toLowerCase().contains(normalized) ||
            q.prompt.toLowerCase().contains(normalized),
      )) {
        return true;
      }
      return false;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final filtered = _filteredTemplates;

    return RefreshIndicator(
      onRefresh: widget.onRefresh,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
        children: [
          Row(
            children: [
              Text(
                'Templates',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '${widget.templates.length}',
                  style: theme.textTheme.labelSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              const Spacer(),
              OutlinedButton.icon(
                onPressed: widget.onImportJson,
                style: OutlinedButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                ),
                icon: const Icon(Icons.data_object_rounded, size: 17),
                label: const Text('JSON'),
              ),
              const SizedBox(width: 8),
              FilledButton.tonalIcon(
                onPressed: widget.onCreateTemplate,
                style: FilledButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                ),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('New'),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Pick a pre-stored or custom question template to start deciding.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _searchController,
            onChanged: (value) => setState(() => _query = value),
            decoration: InputDecoration(
              hintText: 'Search templates or questions...',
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
          const SizedBox(height: 10),
          SizedBox(
            height: 36,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _TemplateFilter.values.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final filter = _TemplateFilter.values[index];
                final isSelected = _activeFilter == filter;
                return FilterChip(
                  label: Text(filter.label),
                  selected: isSelected,
                  onSelected: (_) => setState(() => _activeFilter = filter),
                  visualDensity: VisualDensity.compact,
                  showCheckmark: false,
                );
              },
            ),
          ),
          const SizedBox(height: 14),
          if (widget.templates.isEmpty)
            _EmptyLibraryCard(
              icon: Icons.dashboard_customize_outlined,
              title: 'No templates yet',
              subtitle:
                  'Create your first reusable decision template or import one from JSON.',
              actionLabel: 'Create Template',
              onAction: widget.onCreateTemplate,
            )
          else if (filtered.isEmpty)
            _EmptyLibraryCard(
              icon: Icons.filter_list_off_rounded,
              title: 'No matching templates',
              subtitle:
                  'Try another search term or switch back to All templates.',
              actionLabel: 'Reset Filters',
              onAction: () {
                _searchController.clear();
                setState(() {
                  _query = '';
                  _activeFilter = _TemplateFilter.all;
                });
              },
            )
          else
            ...filtered.map((template) {
              final runCount = widget.runCountForTemplate(template.id);
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _TemplateLibraryCard(
                  template: template,
                  isPreStored:
                      DecisionRepository.isStarterTemplateId(template.id),
                  runCount: runCount,
                  onTap: () => widget.onSelectTemplate(template),
                  onEdit: () => widget.onEditTemplate(template),
                  onDelete: () => widget.onDeleteTemplate(template),
                  onCompare:
                      runCount >= 2 ? () => widget.onCompareRuns(template) : null,
                ),
              );
            }),
        ],
      ),
    );
  }
}

class _TemplateLibraryCard extends StatelessWidget {
  final DecisionTemplate template;
  final bool isPreStored;
  final int runCount;
  final VoidCallback onTap;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback? onCompare;

  const _TemplateLibraryCard({
    required this.template,
    required this.isPreStored,
    required this.runCount,
    required this.onTap,
    required this.onEdit,
    required this.onDelete,
    this.onCompare,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final previewChips = template.isMultiQuestion
        ? template.questions.map((q) => q.title).toList()
        : template.effectiveOptions;

    return Material(
      color: colorScheme.surfaceContainerLow,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: colorScheme.outlineVariant),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: colorScheme.primaryContainer,
                      borderRadius: BorderRadius.circular(11),
                    ),
                    alignment: Alignment.center,
                    child: Icon(
                      template.mediaType == MediaType.image
                          ? Icons.photo_camera_outlined
                          : Icons.notes_rounded,
                      size: 18,
                      color: colorScheme.onPrimaryContainer,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          template.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            _MiniBadge(
                              label: isPreStored ? 'Pre-stored' : 'Custom',
                              background: isPreStored
                                  ? colorScheme.secondaryContainer
                                  : colorScheme.tertiaryContainer,
                              foreground: isPreStored
                                  ? colorScheme.onSecondaryContainer
                                  : colorScheme.onTertiaryContainer,
                            ),
                            Text(
                              template.isMultiQuestion
                                  ? '${template.questions.length} questions • ${template.mediaType.displayLabel}'
                                  : (template.questionType ==
                                          QuestionType.trueFalse
                                      ? 'True / False • ${template.mediaType.displayLabel}'
                                      : '${template.effectiveOptions.length} options • ${template.mediaType.displayLabel}'),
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
                  IconButton(
                    tooltip: 'Edit template',
                    visualDensity: VisualDensity.compact,
                    onPressed: onEdit,
                    icon: const Icon(Icons.edit_outlined, size: 19),
                  ),
                  IconButton(
                    tooltip: 'Delete template',
                    visualDensity: VisualDensity.compact,
                    onPressed: onDelete,
                    icon: Icon(
                      Icons.delete_outline_rounded,
                      size: 19,
                      color: colorScheme.error,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                template.isMultiQuestion
                    ? 'Evaluates ${template.questions.length} questions together in a single run.'
                    : template.prompt,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              if (previewChips.isNotEmpty) ...[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    ...previewChips.take(3).map(
                          (item) => Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: colorScheme.surface,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: colorScheme.outlineVariant,
                              ),
                            ),
                            child: Text(
                              item,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.labelSmall?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                    if (previewChips.length > 3)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: colorScheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          '+${previewChips.length - 3} more',
                          style: theme.textTheme.labelSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 12),
              Row(
                children: [
                  if (onCompare != null)
                    OutlinedButton.icon(
                      onPressed: onCompare,
                      style: OutlinedButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                      ),
                      icon: const Icon(Icons.compare_arrows_rounded, size: 16),
                      label: Text('Compare ($runCount)'),
                    )
                  else if (runCount == 1)
                    Text(
                      '1 past run',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  const Spacer(),
                  FilledButton.icon(
                    onPressed: onTap,
                    style: FilledButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                    ),
                    icon: const Icon(Icons.auto_awesome_rounded, size: 16),
                    label: const Text('Decide'),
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

class _MiniBadge extends StatelessWidget {
  final String label;
  final Color background;
  final Color foreground;

  const _MiniBadge({
    required this.label,
    required this.background,
    required this.foreground,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: foreground,
            ),
      ),
    );
  }
}

class _EmptyLibraryCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final String actionLabel;
  final VoidCallback onAction;

  const _EmptyLibraryCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.actionLabel,
    required this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: Column(
        children: [
          Icon(icon, size: 36, color: colorScheme.primary),
          const SizedBox(height: 10),
          Text(
            title,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 14),
          FilledButton(
            onPressed: onAction,
            child: Text(actionLabel),
          ),
        ],
      ),
    );
  }
}
