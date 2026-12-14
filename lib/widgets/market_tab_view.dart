import 'package:flutter/material.dart';

import '../data/market_catalog.dart';
import '../models/decision_template.dart';

class MarketTabView extends StatefulWidget {
  final Set<String> savedTemplateIds;
  final ValueChanged<MarketTemplateItem> onSaveTemplate;
  final ValueChanged<MarketTemplateItem> onTryTemplate;

  const MarketTabView({
    super.key,
    required this.savedTemplateIds,
    required this.onSaveTemplate,
    required this.onTryTemplate,
  });

  @override
  State<MarketTabView> createState() => _MarketTabViewState();
}

class _MarketTabViewState extends State<MarketTabView> {
  final TextEditingController _searchController = TextEditingController();
  String _selectedCategory = 'All';
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<MarketTemplateItem> get _filteredItems {
    final normalized = _query.trim().toLowerCase();
    return MarketCatalog.sampleItems.where((item) {
      if (_selectedCategory != 'All' && item.category != _selectedCategory) {
        return false;
      }
      if (normalized.isEmpty) return true;
      return item.template.name.toLowerCase().contains(normalized) ||
          item.description.toLowerCase().contains(normalized) ||
          item.authorName.toLowerCase().contains(normalized) ||
          item.authorHandle.toLowerCase().contains(normalized) ||
          item.tags.any((tag) => tag.toLowerCase().contains(normalized));
    }).toList();
  }

  String _formatCount(int count) {
    if (count >= 1000) {
      return '${(count / 1000).toStringAsFixed(1)}k';
    }
    return '$count';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final items = _filteredItems;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
      children: [
        Row(
          children: [
            Text(
              'Template Market',
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: colorScheme.tertiaryContainer,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                'Preview',
                style: theme.textTheme.labelSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: colorScheme.onTertiaryContainer,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          'Discover ready-made templates. Try any right away or save them to your library.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _searchController,
          onChanged: (value) => setState(() => _query = value),
          decoration: InputDecoration(
            hintText: 'Search community templates or creators...',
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
            itemCount: MarketCatalog.categories.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              final category = MarketCatalog.categories[index];
              final isSelected = _selectedCategory == category;
              return FilterChip(
                label: Text(category),
                selected: isSelected,
                onSelected: (_) => setState(() => _selectedCategory = category),
                visualDensity: VisualDensity.compact,
                showCheckmark: false,
              );
            },
          ),
        ),
        const SizedBox(height: 14),
        if (items.isEmpty)
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: colorScheme.surfaceContainerLow,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: colorScheme.outlineVariant),
            ),
            child: Column(
              children: [
                Icon(
                  Icons.search_off_rounded,
                  size: 36,
                  color: colorScheme.onSurfaceVariant,
                ),
                const SizedBox(height: 8),
                Text(
                  'No community templates found',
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
                      _selectedCategory = 'All';
                    });
                  },
                  child: const Text('Reset Filters'),
                ),
              ],
            ),
          )
        else
          ...items.map((item) {
            final isSaved =
                widget.savedTemplateIds.contains(item.savedTemplateId);
            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _MarketTemplateCard(
                item: item,
                isSaved: isSaved,
                usesText: _formatCount(item.usesCount),
                likesText: _formatCount(item.likesCount),
                onSave: () => widget.onSaveTemplate(item),
                onTry: () => widget.onTryTemplate(item),
              ),
            );
          }),
      ],
    );
  }
}

class _MarketTemplateCard extends StatelessWidget {
  final MarketTemplateItem item;
  final bool isSaved;
  final String usesText;
  final String likesText;
  final VoidCallback onSave;
  final VoidCallback onTry;

  const _MarketTemplateCard({
    required this.item,
    required this.isSaved,
    required this.usesText,
    required this.likesText,
    required this.onSave,
    required this.onTry,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final template = item.template;

    final isLight = theme.brightness == Brightness.light;
    final isPhoto = template.mediaType == MediaType.image;

    return Material(
      color: isLight ? Colors.white : colorScheme.surfaceContainerLow,
      borderRadius: BorderRadius.circular(20),
      elevation: isLight ? 0.5 : 0,
      shadowColor: Colors.black.withValues(alpha: 0.08),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 17,
                  backgroundColor: isPhoto
                      ? colorScheme.tertiaryContainer
                      : colorScheme.primaryContainer,
                  child: Text(
                    item.authorName.isNotEmpty
                        ? item.authorName[0].toUpperCase()
                        : '?',
                    style: theme.textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: isPhoto
                          ? colorScheme.onTertiaryContainer
                          : colorScheme.onPrimaryContainer,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.authorName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        item.authorHandle,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.7),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    item.category,
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Icon(
                  isPhoto
                      ? Icons.photo_camera_outlined
                      : Icons.notes_rounded,
                  size: 17,
                  color: isPhoto ? colorScheme.tertiary : colorScheme.primary,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    template.name,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.2,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 5),
            Text(
              item.description,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                ...item.tags.take(3).map(
                  (tag) => Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                    decoration: BoxDecoration(
                      color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.55),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      tag,
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                  decoration: BoxDecoration(
                    color: colorScheme.primaryContainer.withValues(alpha: 0.65),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    template.isMultiQuestion
                        ? '${template.questions.length} questions'
                        : '${template.effectiveOptions.length} options',
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: colorScheme.onPrimaryContainer,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Icon(
                  Icons.play_arrow_rounded,
                  size: 16,
                  color: colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 2),
                Text(
                  '$usesText runs',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(width: 12),
                Icon(
                  Icons.favorite_border_rounded,
                  size: 15,
                  color: colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 3),
                Text(
                  likesText,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const Spacer(),
                OutlinedButton.icon(
                  onPressed: isSaved ? null : onSave,
                  style: OutlinedButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                  ),
                  icon: Icon(
                    isSaved
                        ? Icons.check_rounded
                        : Icons.bookmark_add_outlined,
                    size: 16,
                  ),
                  label: Text(isSaved ? 'Saved' : 'Save'),
                ),
                const SizedBox(width: 8),
                FilledButton.tonalIcon(
                  onPressed: onTry,
                  style: FilledButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                  ),
                  icon: const Icon(Icons.auto_awesome_rounded, size: 16),
                  label: const Text('Try'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
