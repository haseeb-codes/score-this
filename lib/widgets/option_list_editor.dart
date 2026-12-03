import 'package:flutter/material.dart';

import '../models/decision_template.dart';

class _EditableOptionItem {
  final String keyId;
  final TextEditingController controller;

  _EditableOptionItem({
    required this.keyId,
    required String initialText,
  }) : controller = TextEditingController(text: initialText);

  void dispose() => controller.dispose();
}

class OptionListEditor extends StatefulWidget {
  final List<String> initialOptions;
  final bool lockedToTrueFalse;
  final ValueChanged<List<String>> onChanged;

  const OptionListEditor({
    super.key,
    required this.initialOptions,
    required this.lockedToTrueFalse,
    required this.onChanged,
  });

  @override
  State<OptionListEditor> createState() => _OptionListEditorState();
}

class _OptionListEditorState extends State<OptionListEditor> {
  final List<_EditableOptionItem> _items = <_EditableOptionItem>[];
  int _nextKeySeed = 0;

  @override
  void initState() {
    super.initState();
    _seedItems(widget.initialOptions);
  }

  void _seedItems(List<String> source) {
    for (final item in _items) {
      item.dispose();
    }
    _items.clear();

    final normalized = source.isEmpty
        ? <String>['', '']
        : source.length < DecisionTemplate.minOptions
            ? <String>[...source, '']
            : source.take(DecisionTemplate.maxOptions).toList();

    for (final text in normalized) {
      _items.add(
        _EditableOptionItem(
          keyId: 'opt_item_${_nextKeySeed++}',
          initialText: text,
        ),
      );
    }
  }

  @override
  void dispose() {
    for (final item in _items) {
      item.dispose();
    }
    super.dispose();
  }

  void _emitOptions() {
    widget.onChanged(_items.map((e) => e.controller.text).toList());
  }

  void _addOption() {
    if (_items.length >= DecisionTemplate.maxOptions) return;
    setState(() {
      _items.add(
        _EditableOptionItem(
          keyId: 'opt_item_${_nextKeySeed++}',
          initialText: '',
        ),
      );
    });
    _emitOptions();
  }

  void _removeOption(int index) {
    if (_items.length <= DecisionTemplate.minOptions) return;
    setState(() {
      final removed = _items.removeAt(index);
      removed.dispose();
    });
    _emitOptions();
  }

  void _reorderOption(int oldIndex, int newIndex) {
    setState(() {
      var targetIndex = newIndex;
      if (targetIndex > oldIndex) {
        targetIndex -= 1;
      }
      final moved = _items.removeAt(oldIndex);
      _items.insert(targetIndex, moved);
    });
    _emitOptions();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    if (widget.lockedToTrueFalse) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: colorScheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: colorScheme.outlineVariant),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.lock_outline_rounded,
                  size: 16,
                  color: colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 6),
                Text(
                  'Locked to Yes / No',
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: DecisionTemplate.trueFalseOptions
                  .map(
                    (label) => Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(
                          right: label == 'Yes' ? 8 : 0,
                        ),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: colorScheme.surface,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: colorScheme.outlineVariant,
                            ),
                          ),
                          child: Text(
                            label,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ],
        ),
      );
    }

    final canAdd = _items.length < DecisionTemplate.maxOptions;
    final canRemove = _items.length > DecisionTemplate.minOptions;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ReorderableListView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          buildDefaultDragHandles: false,
          itemCount: _items.length,
          onReorder: _reorderOption,
          itemBuilder: (context, index) {
            final item = _items[index];
            return Padding(
              key: ValueKey<String>(item.keyId),
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  ReorderableDragStartListener(
                    index: index,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 8,
                      ),
                      child: Icon(
                        Icons.drag_indicator_rounded,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  Container(
                    width: 26,
                    height: 26,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: colorScheme.secondaryContainer,
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      '${index + 1}',
                      style: theme.textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: colorScheme.onSecondaryContainer,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextFormField(
                      controller: item.controller,
                      textInputAction: index < _items.length - 1
                          ? TextInputAction.next
                          : TextInputAction.done,
                      decoration: InputDecoration(
                        hintText: 'Option ${index + 1}',
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                      ),
                      onChanged: (_) => _emitOptions(),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Enter option ${index + 1}';
                        }
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: 4),
                  IconButton(
                    tooltip: canRemove
                        ? 'Remove option'
                        : 'Minimum ${DecisionTemplate.minOptions} options required',
                    onPressed: canRemove ? () => _removeOption(index) : null,
                    icon: const Icon(Icons.close_rounded, size: 20),
                  ),
                ],
              ),
            );
          },
        ),
        const SizedBox(height: 4),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              '${_items.length} / ${DecisionTemplate.maxOptions} choices (drag to reorder)',
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            TextButton.icon(
              onPressed: canAdd ? _addOption : null,
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Add Option'),
            ),
          ],
        ),
      ],
    );
  }
}
