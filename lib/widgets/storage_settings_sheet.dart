import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../repositories/decision_repository.dart';
import '../repositories/firebase_decision_repository.dart';

class StorageSettingsSheet extends StatefulWidget {
  final StorageMode currentMode;
  final FirebaseStatus firebaseStatus;
  final Future<String?> Function(StorageMode targetMode) onSwitchMode;
  final String? initialCustomApiKey;
  final bool hasEnvApiKey;
  final Future<void> Function(String? apiKey) onSaveApiKey;
  final ThemeMode currentThemeMode;
  final Future<void> Function(ThemeMode mode)? onThemeModeChanged;

  const StorageSettingsSheet({
    super.key,
    required this.currentMode,
    required this.firebaseStatus,
    required this.onSwitchMode,
    required this.onSaveApiKey,
    this.initialCustomApiKey,
    this.hasEnvApiKey = false,
    this.currentThemeMode = ThemeMode.light,
    this.onThemeModeChanged,
  });

  @override
  State<StorageSettingsSheet> createState() => _StorageSettingsSheetState();
}

class _StorageSettingsSheetState extends State<StorageSettingsSheet> {
  late StorageMode _selectedMode;
  late ThemeMode _selectedThemeMode;
  late final TextEditingController _apiKeyController;

  bool _isSwitching = false;
  bool _isSavingKey = false;
  bool _obscureApiKey = true;
  String? _savedCustomKey;
  String? _apiKeyFeedback;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _selectedMode = widget.currentMode;
    _selectedThemeMode = widget.currentThemeMode == ThemeMode.dark
        ? ThemeMode.dark
        : ThemeMode.light;
    _savedCustomKey = widget.initialCustomApiKey?.trim().isEmpty == true
        ? null
        : widget.initialCustomApiKey?.trim();
    _apiKeyController = TextEditingController(text: _savedCustomKey ?? '');
  }

  @override
  void dispose() {
    _apiKeyController.dispose();
    super.dispose();
  }

  Future<void> _selectMode(StorageMode mode) async {
    if (_isSwitching || mode == _selectedMode) return;
    setState(() {
      _isSwitching = true;
      _errorMessage = null;
    });

    final error = await widget.onSwitchMode(mode);
    if (!mounted) return;

    setState(() {
      _isSwitching = false;
      if (error == null) {
        _selectedMode = mode;
      } else {
        _errorMessage = error;
      }
    });
  }

  Future<void> _pasteApiKey() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text?.trim();
    if (!mounted || text == null || text.isEmpty) return;
    setState(() {
      _apiKeyController.text = text;
      _apiKeyFeedback = null;
    });
  }

  Future<void> _saveApiKey() async {
    if (_isSavingKey) return;
    final trimmed = _apiKeyController.text.trim();
    setState(() {
      _isSavingKey = true;
      _apiKeyFeedback = null;
    });

    await widget.onSaveApiKey(trimmed.isEmpty ? null : trimmed);
    if (!mounted) return;

    setState(() {
      _isSavingKey = false;
      _savedCustomKey = trimmed.isEmpty ? null : trimmed;
      _apiKeyFeedback = trimmed.isEmpty
          ? (widget.hasEnvApiKey
              ? 'Custom key removed. Reverted to build (.env) key.'
              : 'Custom API key removed.')
          : 'API key saved locally on this device.';
    });
  }

  Future<void> _clearApiKey() async {
    _apiKeyController.clear();
    await _saveApiKey();
  }

  String get _apiKeyBadgeLabel {
    if (_savedCustomKey != null && _savedCustomKey!.isNotEmpty) {
      return 'Custom Key';
    }
    if (widget.hasEnvApiKey) {
      return 'Build Key (.env)';
    }
    return 'Key Required';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final hasAnyKey = (_savedCustomKey != null && _savedCustomKey!.isNotEmpty) ||
        widget.hasEnvApiKey;

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.9,
        ),
        child: Padding(
          padding: EdgeInsets.fromLTRB(20, 12, 20, 20 + bottomInset),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(
                      color: colorScheme.outlineVariant,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                // --- Appearance (Light / Dark Mode) Section ---
                if (widget.onThemeModeChanged != null) ...[
                  Row(
                    children: [
                      Icon(
                        _selectedThemeMode == ThemeMode.dark
                            ? Icons.dark_mode_rounded
                            : Icons.light_mode_rounded,
                        color: colorScheme.primary,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Appearance',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<ThemeMode>(
                      segments: const [
                        ButtonSegment<ThemeMode>(
                          value: ThemeMode.light,
                          label: Text('Light'),
                          icon: Icon(Icons.light_mode_outlined),
                        ),
                        ButtonSegment<ThemeMode>(
                          value: ThemeMode.dark,
                          label: Text('Dark'),
                          icon: Icon(Icons.dark_mode_outlined),
                        ),
                      ],
                      selected: <ThemeMode>{_selectedThemeMode},
                      onSelectionChanged: (selection) async {
                        final next = selection.first;
                        if (next == _selectedThemeMode) return;
                        setState(() => _selectedThemeMode = next);
                        await widget.onThemeModeChanged?.call(next);
                      },
                    ),
                  ),
                  const SizedBox(height: 18),
                  const Divider(height: 1),
                  const SizedBox(height: 18),
                ],
                // --- Gemini API Key Section ---
                Row(
                  children: [
                    Icon(Icons.key_rounded, color: colorScheme.primary),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Gemini API Key',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: hasAnyKey
                            ? colorScheme.primaryContainer
                            : colorScheme.errorContainer,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        _apiKeyBadgeLabel,
                        style: theme.textTheme.labelSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: hasAnyKey
                              ? colorScheme.onPrimaryContainer
                              : colorScheme.onErrorContainer,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'Use your own Google AI Studio key for gemini-decision-1. Saved locally on this device only (never synced to Firebase).',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _apiKeyController,
                  obscureText: _obscureApiKey,
                  autocorrect: false,
                  enableSuggestions: false,
                  decoration: InputDecoration(
                    hintText: 'AIza...',
                    isDense: true,
                    suffixIcon: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: 'Paste key',
                          onPressed: _pasteApiKey,
                          icon: const Icon(Icons.content_paste_rounded,
                              size: 18),
                        ),
                        IconButton(
                          tooltip: _obscureApiKey ? 'Show key' : 'Hide key',
                          onPressed: () =>
                              setState(() => _obscureApiKey = !_obscureApiKey),
                          icon: Icon(
                            _obscureApiKey
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                            size: 18,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    if (_savedCustomKey != null)
                      TextButton.icon(
                        onPressed: _isSavingKey ? null : _clearApiKey,
                        icon: const Icon(Icons.delete_outline_rounded, size: 16),
                        label: const Text('Remove'),
                      ),
                    const Spacer(),
                    FilledButton.tonalIcon(
                      onPressed: _isSavingKey ? null : _saveApiKey,
                      icon: _isSavingKey
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.save_rounded, size: 16),
                      label: const Text('Save Key'),
                    ),
                  ],
                ),
                if (_apiKeyFeedback != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    _apiKeyFeedback!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
                const Divider(height: 28),
                // --- Storage Preference Section ---
                Row(
                  children: [
                    Icon(Icons.storage_rounded, color: colorScheme.primary),
                    const SizedBox(width: 10),
                    Text(
                      'Storage Preference',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: _selectedMode == StorageMode.firebase
                            ? colorScheme.primaryContainer
                            : colorScheme.secondaryContainer,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        _selectedMode.badgeLabel,
                        style: theme.textTheme.labelSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: _selectedMode == StorageMode.firebase
                              ? colorScheme.onPrimaryContainer
                              : colorScheme.onSecondaryContainer,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'Choose where your decision templates and history are saved. Local Storage works completely offline by default.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 12),
                _StorageOptionTile(
                  title: 'Local Storage (Default)',
                  subtitle:
                      'Saved directly on this device using Hive. Fast, private, and works without an account.',
                  icon: Icons.smartphone_rounded,
                  selected: _selectedMode == StorageMode.local,
                  busy: _isSwitching && _selectedMode != StorageMode.local,
                  onTap: () => _selectMode(StorageMode.local),
                ),
                const SizedBox(height: 10),
                _StorageOptionTile(
                  title: 'Firebase Cloud Sync',
                  subtitle: widget.firebaseStatus.isConfigured
                      ? (widget.firebaseStatus.statusMessage ??
                          'Sync templates and decision history across devices with Cloud Firestore.')
                      : 'Sync templates and history via Cloud Firestore. Requires android/app/google-services.json.',
                  icon: Icons.cloud_sync_rounded,
                  selected: _selectedMode == StorageMode.firebase,
                  busy: _isSwitching && _selectedMode != StorageMode.firebase,
                  trailingBadge: widget.firebaseStatus.isConfigured
                      ? 'Ready'
                      : 'Setup needed',
                  onTap: () => _selectMode(StorageMode.firebase),
                ),
                if (_errorMessage != null) ...[
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: colorScheme.errorContainer,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.info_outline_rounded,
                          size: 18,
                          color: colorScheme.onErrorContainer,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _errorMessage!,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colorScheme.onErrorContainer,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.tonal(
                    onPressed: (_isSwitching || _isSavingKey)
                        ? null
                        : () => Navigator.pop(context),
                    child: const Text('Done'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StorageOptionTile extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final bool selected;
  final bool busy;
  final String? trailingBadge;
  final VoidCallback onTap;

  const _StorageOptionTile({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.selected,
    required this.busy,
    required this.onTap,
    this.trailingBadge,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Material(
      color: selected
          ? colorScheme.primaryContainer.withValues(alpha: 0.55)
          : colorScheme.surfaceContainerLow,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: busy ? null : onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color:
                  selected ? colorScheme.primary : colorScheme.outlineVariant,
              width: selected ? 1.8 : 1,
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: selected
                      ? colorScheme.primary
                      : colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  icon,
                  size: 20,
                  color: selected
                      ? colorScheme.onPrimary
                      : colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            title,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        if (trailingBadge != null)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: colorScheme.surface,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: colorScheme.outlineVariant,
                              ),
                            ),
                            child: Text(
                              trailingBadge!,
                              style: theme.textTheme.labelSmall?.copyWith(
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (busy)
                const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              else
                Icon(
                  selected
                      ? Icons.radio_button_checked_rounded
                      : Icons.radio_button_off_rounded,
                  color: selected
                      ? colorScheme.primary
                      : colorScheme.onSurfaceVariant,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
