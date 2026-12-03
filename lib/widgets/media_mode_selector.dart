import 'package:flutter/material.dart';

import '../models/decision_template.dart';

class MediaModeSelector extends StatelessWidget {
  final MediaType selected;
  final ValueChanged<MediaType>? onChanged;
  final bool compact;

  const MediaModeSelector({
    super.key,
    required this.selected,
    required this.onChanged,
    this.compact = false,
  });

  IconData _iconFor(MediaType type) {
    switch (type) {
      case MediaType.text:
        return Icons.notes_rounded;
      case MediaType.image:
        return Icons.photo_camera_outlined;
      case MediaType.audio:
        return Icons.mic_none_rounded;
      case MediaType.video:
        return Icons.videocam_outlined;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    if (compact) {
      return SizedBox(
        height: 46,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: MediaType.values.length,
          separatorBuilder: (_, _) => const SizedBox(width: 8),
          itemBuilder: (context, index) {
            final type = MediaType.values[index];
            final isAvailable = type.isAvailable;
            final isSelected = isAvailable && selected == type;

            final chip = Material(
              color: isSelected
                  ? colorScheme.primaryContainer
                  : colorScheme.surfaceContainerLowest,
              borderRadius: BorderRadius.circular(14),
              child: InkWell(
                onTap: isAvailable && onChanged != null
                    ? () => onChanged!(type)
                    : null,
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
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
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        _iconFor(type),
                        size: 18,
                        color: isSelected
                            ? colorScheme.onPrimaryContainer
                            : colorScheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        type.displayLabel,
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: isSelected
                              ? colorScheme.onPrimaryContainer
                              : colorScheme.onSurface,
                          fontWeight:
                              isSelected ? FontWeight.w600 : FontWeight.w500,
                        ),
                      ),
                      if (!isAvailable) ...[
                        const SizedBox(width: 6),
                        _NotAvailableBadge(colorScheme: colorScheme),
                      ],
                    ],
                  ),
                ),
              ),
            );

            if (!isAvailable) {
              return IgnorePointer(
                child: Opacity(
                  opacity: 0.45,
                  child: chip,
                ),
              );
            }
            return chip;
          },
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final itemWidth = (constraints.maxWidth - 10) / 2;
        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: MediaType.values.map((type) {
            final isAvailable = type.isAvailable;
            final isSelected = isAvailable && selected == type;

            final card = SizedBox(
              width: itemWidth,
              child: Material(
                color: isSelected
                    ? colorScheme.primaryContainer
                    : colorScheme.surfaceContainerLowest,
                borderRadius: BorderRadius.circular(16),
                child: InkWell(
                  onTap: isAvailable && onChanged != null
                      ? () => onChanged!(type)
                      : null,
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: isSelected
                            ? colorScheme.primary
                            : colorScheme.outlineVariant,
                        width: isSelected ? 1.8 : 1,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Icon(
                              _iconFor(type),
                              size: 22,
                              color: isSelected
                                  ? colorScheme.onPrimaryContainer
                                  : colorScheme.onSurfaceVariant,
                            ),
                            if (isSelected)
                              Icon(
                                Icons.check_circle_rounded,
                                size: 18,
                                color: colorScheme.primary,
                              )
                            else if (!isAvailable)
                              _NotAvailableBadge(colorScheme: colorScheme),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          type.displayLabel,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w600,
                            color: isSelected
                                ? colorScheme.onPrimaryContainer
                                : colorScheme.onSurface,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );

            if (!isAvailable) {
              return IgnorePointer(
                child: Opacity(
                  opacity: 0.45,
                  child: card,
                ),
              );
            }
            return card;
          }).toList(),
        );
      },
    );
  }
}

class _NotAvailableBadge extends StatelessWidget {
  final ColorScheme colorScheme;

  const _NotAvailableBadge({required this.colorScheme});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: Text(
        'Not available',
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: colorScheme.onSurfaceVariant,
            ),
      ),
    );
  }
}
