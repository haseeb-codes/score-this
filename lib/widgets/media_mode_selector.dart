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

  static const List<MediaType> _activeTypes = <MediaType>[
    MediaType.text,
    MediaType.image,
  ];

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

  String _labelFor(MediaType type) {
    switch (type) {
      case MediaType.text:
        return 'Text';
      case MediaType.image:
        return 'Photo';
      case MediaType.audio:
        return 'Audio';
      case MediaType.video:
        return 'Video';
    }
  }

  String _subtitleFor(MediaType type) {
    switch (type) {
      case MediaType.text:
        return 'Describe a situation';
      case MediaType.image:
        return 'Snap or upload photos';
      case MediaType.audio:
      case MediaType.video:
        return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isLight = theme.brightness == Brightness.light;
    final effectiveSelected =
        _activeTypes.contains(selected) ? selected : MediaType.text;

    if (compact) {
      return SizedBox(
        width: double.infinity,
        child: SegmentedButton<MediaType>(
          segments: _activeTypes
              .map(
                (type) => ButtonSegment<MediaType>(
                  value: type,
                  label: Text(_labelFor(type)),
                  icon: Icon(_iconFor(type), size: 18),
                ),
              )
              .toList(),
          selected: <MediaType>{effectiveSelected},
          showSelectedIcon: false,
          onSelectionChanged: onChanged == null
              ? null
              : (selection) {
                  if (selection.isNotEmpty) {
                    onChanged!(selection.first);
                  }
                },
        ),
      );
    }

    return Row(
      children: _activeTypes.asMap().entries.map((entry) {
        final index = entry.key;
        final type = entry.value;
        final isSelected = effectiveSelected == type;
        final isPhoto = type == MediaType.image;
        final accentBg = isPhoto
            ? colorScheme.tertiaryContainer
            : colorScheme.primaryContainer;
        final accentFg = isPhoto
            ? colorScheme.onTertiaryContainer
            : colorScheme.onPrimaryContainer;
        final accentBorder = isPhoto ? colorScheme.tertiary : colorScheme.primary;

        return Expanded(
          child: Padding(
            padding: EdgeInsets.only(right: index == 0 ? 10 : 0),
            child: Material(
              color: isSelected
                  ? accentBg.withValues(alpha: isLight ? 0.65 : 0.45)
                  : (isLight ? Colors.white : colorScheme.surfaceContainerLow),
              borderRadius: BorderRadius.circular(18),
              child: InkWell(
                onTap: onChanged == null ? null : () => onChanged!(type),
                borderRadius: BorderRadius.circular(18),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: isSelected
                          ? accentBorder
                          : colorScheme.outlineVariant.withValues(alpha: 0.45),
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
                          Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? accentBorder
                                  : accentBg.withValues(alpha: 0.7),
                              borderRadius: BorderRadius.circular(11),
                            ),
                            alignment: Alignment.center,
                            child: Icon(
                              _iconFor(type),
                              size: 19,
                              color: isSelected
                                  ? (isPhoto
                                      ? colorScheme.onTertiary
                                      : colorScheme.onPrimary)
                                  : accentFg,
                            ),
                          ),
                          if (isSelected)
                            Icon(
                              Icons.check_circle_rounded,
                              size: 20,
                              color: accentBorder,
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        _labelFor(type),
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: isSelected ? accentFg : colorScheme.onSurface,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _subtitleFor(type),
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
            ),
          ),
        );
      }).toList(),
    );
  }
}
