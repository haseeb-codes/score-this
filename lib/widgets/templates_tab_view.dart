import 'package:flutter/material.dart';

import '../models/decision_template.dart';
import '../repositories/decision_repository.dart';

enum _TemplateFilter {
  all,
  photo,
  text,
  mine;

  String get label {
    switch (this) {
      case _TemplateFilter.all:
        return 'All';
      case _TemplateFilter.photo:
        return 'Photo';
      case _TemplateFilter.text:
        return 'Text';
      case _TemplateFilter.mine:
        return 'Mine';
    }
  }
}

class TemplatesTabView extends StatefulWidget {
  final List<DecisionTemplate> templates;
  final int Function(String templateId) runCountForTemplate;
  final bool showQuickStart;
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
    this.showQuickStart = false,
    required this.onRefresh,
    required this.onSelectTemplate,
    required this.onEditTemplate,
    required this.onDeleteTemplate,
    required this.onCompareRuns,
    required this.onCreateTemplate,
    required this.onImportJson,
  });

  /// Sorts templates so newly created/added custom templates and frequently
  /// used templates appear at the top, followed by unused pre-stored starters.
  static List<DecisionTemplate> sortTemplates(
    List<DecisionTemplate> templates, {
    required int Function(String templateId) runCountForTemplate,
  }) {
    final indexed = templates.asMap().entries.toList();

    int tierFor(DecisionTemplate template, int runs) {
      final isStarter = DecisionRepository.isStarterTemplateId(template.id);
      if (!isStarter && runs == 0) {
        return 0; // Newly created / saved custom templates not yet run.
      }
      if (runs > 0) {
        return 1; // Frequently used templates (custom or pre-stored).
      }
      return 2; // Unused pre-stored starter templates.
    }

    indexed.sort((a, b) {
      final runsA = runCountForTemplate(a.value.id);
      final runsB = runCountForTemplate(b.value.id);
      final tierA = tierFor(a.value, runsA);
      final tierB = tierFor(b.value, runsB);
      if (tierA != tierB) return tierA.compareTo(tierB);

      if (tierA == 0) {
        final byCreated = b.value.createdAt.compareTo(a.value.createdAt);
        if (byCreated != 0) return byCreated;
        final byUpdated = b.value.updatedAt.compareTo(a.value.updatedAt);
        if (byUpdated != 0) return byUpdated;
        return a.key.compareTo(b.key);
      }

      if (tierA == 1) {
        final byRuns = runsB.compareTo(runsA);
        if (byRuns != 0) return byRuns;
        final byUpdated = b.value.updatedAt.compareTo(a.value.updatedAt);
        if (byUpdated != 0) return byUpdated;
        final byCreated = b.value.createdAt.compareTo(a.value.createdAt);
        if (byCreated != 0) return byCreated;
        return a.key.compareTo(b.key);
      }

      return a.key.compareTo(b.key);
    });

    final tier0 = <DecisionTemplate>[];
    final tier1 = <DecisionTemplate>[];
    final tier2 = <DecisionTemplate>[];
    for (final entry in indexed) {
      final t = tierFor(entry.value, runCountForTemplate(entry.value.id));
      if (t == 0) {
        tier0.add(entry.value);
      } else if (t == 1) {
        tier1.add(entry.value);
      } else {
        tier2.add(entry.value);
      }
    }

    return <DecisionTemplate>[
      ...tier0,
      ...tier1,
      ..._interleaveByMediaType(tier2),
    ];
  }

  /// Evenly mixes Photo and Text starter templates so "All" shows a balanced
  /// blend instead of clustering all image templates before all text templates.
  static List<DecisionTemplate> _interleaveByMediaType(
    List<DecisionTemplate> items,
  ) {
    if (items.length <= 2) return items;
    final images = <DecisionTemplate>[];
    final texts = <DecisionTemplate>[];
    final others = <DecisionTemplate>[];
    for (final item in items) {
      if (item.mediaType == MediaType.image) {
        images.add(item);
      } else if (item.mediaType == MediaType.text) {
        texts.add(item);
      } else {
        others.add(item);
      }
    }
    if (images.isEmpty || texts.isEmpty) return items;

    final firstIsImage = items.first.mediaType == MediaType.image;
    final primary = firstIsImage ? images : texts;
    final secondary = firstIsImage ? texts : images;

    final result = <DecisionTemplate>[
      primary.first,
      secondary.first,
    ];

    final remPrimary = primary.sublist(1);
    final remSecondary = secondary.sublist(1);
    final totalRem = remPrimary.length + remSecondary.length;
    var pIdx = 0;
    var sIdx = 0;

    for (var step = 0; step < totalRem; step++) {
      if (pIdx >= remPrimary.length) {
        result.add(remSecondary[sIdx++]);
      } else if (sIdx >= remSecondary.length) {
        result.add(remPrimary[pIdx++]);
      } else {
        final nextSecondaryTarget =
            ((sIdx + 1) * totalRem) / (remSecondary.length + 1);
        if (step + 1 >= nextSecondaryTarget.round()) {
          result.add(remSecondary[sIdx++]);
        } else {
          result.add(remPrimary[pIdx++]);
        }
      }
    }

    result.addAll(others);
    return result;
  }

  @override
  State<TemplatesTabView> createState() => _TemplatesTabViewState();
}

class _TemplatesTabViewState extends State<TemplatesTabView> {
  final TextEditingController _searchController = TextEditingController();
  _TemplateFilter _activeFilter = _TemplateFilter.all;
  String _query = '';
  bool _quickStartDismissed = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<DecisionTemplate> get _filteredTemplates {
    final normalized = _query.trim().toLowerCase();
    final matching = widget.templates.where((t) {
      final isPreStored = DecisionRepository.isStarterTemplateId(t.id);
      switch (_activeFilter) {
        case _TemplateFilter.all:
          break;
        case _TemplateFilter.photo:
          if (t.mediaType != MediaType.image) return false;
          break;
        case _TemplateFilter.text:
          if (t.mediaType != MediaType.text) return false;
          break;
        case _TemplateFilter.mine:
          if (isPreStored) return false;
          break;
      }

      if (normalized.isEmpty) return true;
      if (t.name.toLowerCase().contains(normalized)) return true;
      if (t.description != null &&
          t.description!.toLowerCase().contains(normalized)) {
        return true;
      }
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

    return TemplatesTabView.sortTemplates(
      matching,
      runCountForTemplate: widget.runCountForTemplate,
    );
  }

  List<_QuickStartAction> _buildQuickStartActions() {
    final byId = <String, DecisionTemplate>{
      for (final t in widget.templates) t.id: t,
    };
    final picks = <_QuickStartAction>[];

    final faceScore = byId['starter_face_analysis'];
    if (faceScore != null) {
      picks.add(
        _QuickStartAction(
          label: 'Score a portrait',
          icon: Icons.face_retouching_natural_rounded,
          isPhoto: true,
          template: faceScore,
        ),
      );
    }

    final dmCheck = byId['starter_dm_tone_checker'];
    if (dmCheck != null) {
      picks.add(
        _QuickStartAction(
          label: 'Check a text',
          icon: Icons.chat_bubble_outline_rounded,
          isPhoto: false,
          template: dmCheck,
        ),
      );
    }

    final mealCritic = byId['starter_meal_critic'];
    if (mealCritic != null) {
      picks.add(
        _QuickStartAction(
          label: 'Rate a meal',
          icon: Icons.restaurant_rounded,
          isPhoto: true,
          template: mealCritic,
        ),
      );
    }

    return picks;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final filtered = _filteredTemplates;
    final quickStartActions =
        widget.showQuickStart && !_quickStartDismissed && _query.isEmpty
            ? _buildQuickStartActions()
            : const <_QuickStartAction>[];
    final showSearchAndFilters =
        widget.templates.length >= 4 || _query.isNotEmpty || _activeFilter != _TemplateFilter.all;

    return RefreshIndicator(
      onRefresh: widget.onRefresh,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          if (quickStartActions.isNotEmpty) ...[
            _QuickStartHeroCard(
              actions: quickStartActions,
              onSelect: widget.onSelectTemplate,
              onDismiss: () => setState(() => _quickStartDismissed = true),
            ),
            const SizedBox(height: 18),
          ],
          Row(
            children: [
              Text(
                'Templates',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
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
              FilledButton.tonalIcon(
                key: const Key('templates_create_button'),
                onPressed: widget.onCreateTemplate,
                style: FilledButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                ),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Create'),
              ),
              PopupMenuButton<String>(
                key: const Key('templates_more_menu'),
                tooltip: 'More options',
                icon: Icon(
                  Icons.more_vert_rounded,
                  color: colorScheme.onSurfaceVariant,
                ),
                onSelected: (value) {
                  if (value == 'import_json') {
                    widget.onImportJson();
                  }
                },
                itemBuilder: (_) => const <PopupMenuEntry<String>>[
                  PopupMenuItem<String>(
                    value: 'import_json',
                    child: ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.data_object_rounded, size: 20),
                      title: Text('Import from JSON'),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Tap any card to get an AI-scored recommendation.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          if (showSearchAndFilters) ...[
            const SizedBox(height: 14),
            TextField(
              controller: _searchController,
              onChanged: (value) => setState(() => _query = value),
              decoration: InputDecoration(
                hintText: 'Search templates...',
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
          ],
          const SizedBox(height: 16),
          if (widget.templates.isEmpty)
            _EmptyLibraryCard(
              icon: Icons.dashboard_customize_outlined,
              title: 'No templates yet',
              subtitle:
                  'Create your first decision template to start scoring choices.',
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

class _QuickStartAction {
  final String label;
  final IconData icon;
  final bool isPhoto;
  final DecisionTemplate template;

  const _QuickStartAction({
    required this.label,
    required this.icon,
    required this.isPhoto,
    required this.template,
  });
}

class _QuickStartHeroCard extends StatelessWidget {
  final List<_QuickStartAction> actions;
  final ValueChanged<DecisionTemplate> onSelect;
  final VoidCallback onDismiss;

  const _QuickStartHeroCard({
    required this.actions,
    required this.onSelect,
    required this.onDismiss,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      key: const Key('quick_start_hero_card'),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isDark
              ? <Color>[
                  colorScheme.primaryContainer.withValues(alpha: 0.55),
                  colorScheme.tertiaryContainer.withValues(alpha: 0.4),
                ]
              : <Color>[
                  colorScheme.primaryContainer.withValues(alpha: 0.72),
                  colorScheme.secondaryContainer.withValues(alpha: 0.65),
                ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Try your first decision',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: colorScheme.onPrimaryContainer,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Pick a quick starter below—no setup needed.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onPrimaryContainer
                            .withValues(alpha: 0.85),
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Dismiss quick start',
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                onPressed: onDismiss,
                icon: Icon(
                  Icons.close_rounded,
                  size: 18,
                  color: colorScheme.onPrimaryContainer.withValues(alpha: 0.7),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: actions.map((action) {
              return ActionChip(
                avatar: Icon(
                  action.icon,
                  size: 16,
                  color: action.isPhoto
                      ? colorScheme.tertiary
                      : colorScheme.primary,
                ),
                label: Text(action.label),
                backgroundColor: colorScheme.surface.withValues(alpha: 0.92),
                side: BorderSide.none,
                onPressed: () => onSelect(action.template),
              );
            }).toList(),
          ),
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

  String get _metaSubtitle {
    final media = template.mediaType == MediaType.image ? 'Photo' : 'Text';
    if (template.isMultiQuestion) {
      return '$media • ${template.questions.length} questions';
    }
    if (template.questionType == QuestionType.trueFalse) {
      return '$media • Yes / No';
    }
    return '$media • ${template.effectiveOptions.length} options';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isLight = theme.brightness == Brightness.light;
    final isPhoto = template.mediaType == MediaType.image;
    final iconBg = isPhoto
        ? colorScheme.tertiaryContainer
        : colorScheme.primaryContainer;
    final iconFg = isPhoto
        ? colorScheme.onTertiaryContainer
        : colorScheme.onPrimaryContainer;

    final String? statusBadge = !isPreStored && runCount == 0
        ? 'Newly created'
        : (runCount >= 2 ? 'Frequent' : null);

    return Material(
      color: isLight ? Colors.white : colorScheme.surfaceContainerLow,
      borderRadius: BorderRadius.circular(20),
      elevation: isLight ? 0.5 : 0,
      shadowColor: Colors.black.withValues(alpha: 0.08),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 15, 10, 15),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              if (template.sampleImageAssets.isNotEmpty)
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: iconBg,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: colorScheme.outlineVariant.withValues(alpha: 0.7),
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Image.asset(
                        template.sampleImageAssets.first,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => Center(
                          child: Icon(
                            Icons.photo_camera_outlined,
                            size: 21,
                            color: iconFg,
                          ),
                        ),
                      ),
                      if (template.sampleImageAssets.length > 1)
                        Positioned(
                          right: 3,
                          bottom: 3,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 4,
                              vertical: 1,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.65),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              '+${template.sampleImageAssets.length - 1}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 9,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                )
              else
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: iconBg,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  alignment: Alignment.center,
                  child: Icon(
                    isPhoto
                        ? Icons.photo_camera_outlined
                        : Icons.notes_rounded,
                    size: 21,
                    color: iconFg,
                  ),
                ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            template.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.2,
                            ),
                          ),
                        ),
                        if (statusBadge != null) ...[
                          const SizedBox(width: 8),
                          _MiniBadge(
                            label: statusBadge,
                            background: colorScheme.primaryContainer,
                            foreground: colorScheme.onPrimaryContainer,
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      template.description != null &&
                              template.description!.trim().isNotEmpty
                          ? template.description!.trim()
                          : (template.isMultiQuestion
                              ? 'Scores ${template.questions.length} criteria in one pass.'
                              : template.prompt),
                      maxLines: template.description != null &&
                              template.description!.trim().isNotEmpty
                          ? 2
                          : 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Text(
                          _metaSubtitle,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: colorScheme.onSurfaceVariant
                                .withValues(alpha: 0.85),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (runCount > 0) ...[
                          Text(
                            '  •  $runCount ${runCount == 1 ? 'run' : 'runs'}',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: colorScheme.primary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                tooltip: 'Template actions',
                icon: Icon(
                  Icons.more_vert_rounded,
                  size: 20,
                  color: colorScheme.onSurfaceVariant,
                ),
                onSelected: (value) {
                  switch (value) {
                    case 'edit':
                      onEdit();
                      break;
                    case 'compare':
                      onCompare?.call();
                      break;
                    case 'delete':
                      onDelete();
                      break;
                  }
                },
                itemBuilder: (_) => <PopupMenuEntry<String>>[
                  const PopupMenuItem<String>(
                    value: 'edit',
                    child: ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.edit_outlined, size: 19),
                      title: Text('Edit template'),
                    ),
                  ),
                  if (onCompare != null)
                    PopupMenuItem<String>(
                      value: 'compare',
                      child: ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading:
                            const Icon(Icons.compare_arrows_rounded, size: 19),
                        title: Text('Compare ($runCount runs)'),
                      ),
                    ),
                  PopupMenuItem<String>(
                    value: 'delete',
                    child: ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        Icons.delete_outline_rounded,
                        size: 19,
                        color: colorScheme.error,
                      ),
                      title: Text(
                        'Delete',
                        style: TextStyle(color: colorScheme.error),
                      ),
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
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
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
    final isLight = theme.brightness == Brightness.light;

    return Container(
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: isLight ? Colors.white : colorScheme.surfaceContainerLow,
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
            child: Icon(icon, size: 28, color: colorScheme.onPrimaryContainer),
          ),
          const SizedBox(height: 14),
          Text(
            title,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 18),
          FilledButton(
            onPressed: onAction,
            child: Text(actionLabel),
          ),
        ],
      ),
    );
  }
}
