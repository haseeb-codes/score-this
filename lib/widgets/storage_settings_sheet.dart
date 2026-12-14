import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/ai_model_config.dart';
import '../repositories/decision_repository.dart';
import '../repositories/firebase_decision_repository.dart';
import '../services/supabase_auth_service.dart';

enum _AiConfigTab { decision, chat }

class StorageSettingsSheet extends StatefulWidget {
  final bool isFullScreen;
  final StorageMode currentMode;
  final FirebaseStatus firebaseStatus;
  final Future<String?> Function(StorageMode targetMode) onSwitchMode;
  final String? initialCustomApiKey;
  final bool hasEnvApiKey;
  final bool hasBackendProxy;
  final Future<void> Function(String? apiKey) onSaveApiKey;
  final AiProvider initialDecisionProvider;
  final String? initialDecisionModel;
  final Future<void> Function(AiProvider provider, String? modelId)?
      onSaveDecisionModel;
  final AiProvider initialChatProvider;
  final String? initialChatModel;
  final Future<void> Function(AiProvider provider, String? modelId)?
      onSaveChatModel;
  final String? initialChatApiKey;
  final Future<void> Function(String? apiKey)? onSaveChatApiKey;
  final String? supabaseSyncStatus;
  final bool hasSupabaseSyncError;
  final Future<String> Function()? onSyncSupabaseNow;
  final ThemeMode currentThemeMode;
  final Future<void> Function(ThemeMode mode)? onThemeModeChanged;
  final SupabaseAuthUser? signedInUser;
  final Future<void> Function()? onSignInWithGoogle;
  final Future<void> Function()? onSignOut;

  const StorageSettingsSheet({
    super.key,
    this.isFullScreen = false,
    required this.currentMode,
    required this.firebaseStatus,
    required this.onSwitchMode,
    required this.onSaveApiKey,
    this.initialCustomApiKey,
    this.hasEnvApiKey = false,
    this.hasBackendProxy = false,
    this.initialDecisionProvider = AiProvider.gemini,
    this.initialDecisionModel,
    this.onSaveDecisionModel,
    this.initialChatProvider = AiProvider.gemini,
    this.initialChatModel,
    this.onSaveChatModel,
    this.initialChatApiKey,
    this.onSaveChatApiKey,
    this.supabaseSyncStatus,
    this.hasSupabaseSyncError = false,
    this.onSyncSupabaseNow,
    this.currentThemeMode = ThemeMode.light,
    this.onThemeModeChanged,
    this.signedInUser,
    this.onSignInWithGoogle,
    this.onSignOut,
  });

  @override
  State<StorageSettingsSheet> createState() => _StorageSettingsSheetState();
}

class _StorageSettingsSheetState extends State<StorageSettingsSheet> {
  static const String _customModelValue = '__custom__';

  late StorageMode _selectedMode;
  late ThemeMode _selectedThemeMode;
  late final TextEditingController _apiKeyController;
  late final TextEditingController _chatApiKeyController;
  late final TextEditingController _decisionCustomModelController;
  late final TextEditingController _chatCustomModelController;

  _AiConfigTab _activeAiTab = _AiConfigTab.decision;

  late AiProvider _decisionProvider;
  late String _decisionModel;
  late bool _decisionUsesCustomModel;

  late AiProvider _chatProvider;
  late String _chatModel;
  late bool _chatUsesCustomModel;

  bool _isSwitching = false;
  bool _isSavingKey = false;
  bool _isSavingChatKey = false;
  bool _isSavingModel = false;
  bool _isSyncingSupabase = false;
  bool _isSigningIn = false;
  bool _isSigningOut = false;
  bool _obscureApiKey = true;
  bool _obscureChatApiKey = true;

  String? _savedCustomKey;
  String? _savedChatApiKey;
  String? _apiKeyFeedback;
  String? _chatApiKeyFeedback;
  String? _modelFeedback;
  String? _supabaseStatusText;
  bool _supabaseHasError = false;
  String? _errorMessage;

  bool get _supportsModelAndChatSettings =>
      widget.onSaveDecisionModel != null ||
      widget.onSaveChatModel != null ||
      widget.onSaveChatApiKey != null;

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
    _savedChatApiKey = widget.initialChatApiKey?.trim().isEmpty == true
        ? null
        : widget.initialChatApiKey?.trim();

    _apiKeyController = TextEditingController(text: _savedCustomKey ?? '');
    _chatApiKeyController = TextEditingController(text: _savedChatApiKey ?? '');

    _decisionProvider = widget.initialDecisionProvider;
    final initialDecisionModelTrimmed = widget.initialDecisionModel?.trim();
    _decisionModel = (initialDecisionModelTrimmed != null &&
            initialDecisionModelTrimmed.isNotEmpty)
        ? initialDecisionModelTrimmed
        : _decisionProvider.defaultDecisionModel;
    final decisionPresetIds = AiModelCatalog.decisionPresetsFor(_decisionProvider)
        .map((p) => p.modelId)
        .toSet();
    _decisionUsesCustomModel = !decisionPresetIds.contains(_decisionModel);
    _decisionCustomModelController = TextEditingController(
      text: _decisionUsesCustomModel ? _decisionModel : '',
    );

    _chatProvider = widget.initialChatProvider;
    final initialChatModelTrimmed = widget.initialChatModel?.trim();
    _chatModel =
        (initialChatModelTrimmed != null && initialChatModelTrimmed.isNotEmpty)
            ? initialChatModelTrimmed
            : _chatProvider.defaultChatModel;
    final chatPresetIds = AiModelCatalog.chatPresetsFor(_chatProvider)
        .map((p) => p.modelId)
        .toSet();
    _chatUsesCustomModel = !chatPresetIds.contains(_chatModel);
    _chatCustomModelController = TextEditingController(
      text: _chatUsesCustomModel ? _chatModel : '',
    );
    _supabaseStatusText = widget.supabaseSyncStatus;
    _supabaseHasError = widget.hasSupabaseSyncError;
  }

  @override
  void dispose() {
    _apiKeyController.dispose();
    _chatApiKeyController.dispose();
    _decisionCustomModelController.dispose();
    _chatCustomModelController.dispose();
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

  Future<void> _pasteInto(
    TextEditingController controller, {
    required VoidCallback clearFeedback,
  }) async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text?.trim();
    if (!mounted || text == null || text.isEmpty) return;
    setState(() {
      controller.text = text;
      clearFeedback();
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
          ? (_decisionProvider == AiProvider.gemini && widget.hasEnvApiKey
              ? 'Custom key removed. Reverted to build (.env) key.'
              : 'Custom API key removed.')
          : 'API key saved locally on this device.';
    });
  }

  Future<void> _clearApiKey() async {
    _apiKeyController.clear();
    await _saveApiKey();
  }

  Future<void> _saveChatApiKey() async {
    if (_isSavingChatKey || widget.onSaveChatApiKey == null) return;
    final trimmed = _chatApiKeyController.text.trim();
    setState(() {
      _isSavingChatKey = true;
      _chatApiKeyFeedback = null;
    });

    await widget.onSaveChatApiKey!(trimmed.isEmpty ? null : trimmed);
    if (!mounted) return;

    setState(() {
      _isSavingChatKey = false;
      _savedChatApiKey = trimmed.isEmpty ? null : trimmed;
      if (trimmed.isNotEmpty) {
        _chatApiKeyFeedback = 'Chat API key saved locally on this device.';
      } else if (_chatProvider == _decisionProvider &&
          (_savedCustomKey != null && _savedCustomKey!.isNotEmpty)) {
        _chatApiKeyFeedback =
            'Chat key removed. Will reuse your Decision API key.';
      } else if (_chatProvider == AiProvider.gemini && widget.hasEnvApiKey) {
        _chatApiKeyFeedback =
            'Chat key removed. Reverted to build (.env) key.';
      } else {
        _chatApiKeyFeedback = 'Chat API key removed.';
      }
    });
  }

  Future<void> _clearChatApiKey() async {
    _chatApiKeyController.clear();
    await _saveChatApiKey();
  }

  Future<void> _selectDecisionProvider(AiProvider provider) async {
    if (_isSavingModel || provider == _decisionProvider) return;
    final defaultModel = provider.defaultDecisionModel;
    setState(() {
      _isSavingModel = true;
      _decisionProvider = provider;
      _decisionModel = defaultModel;
      _decisionUsesCustomModel = false;
      _decisionCustomModelController.clear();
      _modelFeedback = null;
    });
    await widget.onSaveDecisionModel?.call(provider, defaultModel);
    if (!mounted) return;
    setState(() {
      _isSavingModel = false;
      _modelFeedback =
          'Decision switched to ${provider.shortLabel} ($defaultModel).';
    });
  }

  Future<void> _selectDecisionModelPreset(String? selected) async {
    if (selected == null || _isSavingModel) return;
    if (selected == _customModelValue) {
      setState(() {
        _decisionUsesCustomModel = true;
        _decisionCustomModelController.text = _decisionModel;
        _modelFeedback = null;
      });
      return;
    }
    setState(() {
      _isSavingModel = true;
      _decisionUsesCustomModel = false;
      _decisionModel = selected;
      _modelFeedback = null;
    });
    await widget.onSaveDecisionModel?.call(_decisionProvider, selected);
    if (!mounted) return;
    setState(() {
      _isSavingModel = false;
      _modelFeedback = 'Decision model set to $selected.';
    });
  }

  Future<void> _applyDecisionCustomModel() async {
    final trimmed = _decisionCustomModelController.text.trim();
    if (trimmed.isEmpty || _isSavingModel) return;
    setState(() {
      _isSavingModel = true;
      _decisionModel = trimmed;
      _modelFeedback = null;
    });
    await widget.onSaveDecisionModel?.call(_decisionProvider, trimmed);
    if (!mounted) return;
    setState(() {
      _isSavingModel = false;
      _modelFeedback = 'Decision model set to $trimmed.';
    });
  }

  Future<void> _selectChatProvider(AiProvider provider) async {
    if (_isSavingModel || provider == _chatProvider) return;
    final defaultModel = provider.defaultChatModel;
    setState(() {
      _isSavingModel = true;
      _chatProvider = provider;
      _chatModel = defaultModel;
      _chatUsesCustomModel = false;
      _chatCustomModelController.clear();
      _modelFeedback = null;
    });
    await widget.onSaveChatModel?.call(provider, defaultModel);
    if (!mounted) return;
    setState(() {
      _isSavingModel = false;
      _modelFeedback =
          'Chat switched to ${provider.shortLabel} ($defaultModel).';
    });
  }

  Future<void> _selectChatModelPreset(String? selected) async {
    if (selected == null || _isSavingModel) return;
    if (selected == _customModelValue) {
      setState(() {
        _chatUsesCustomModel = true;
        _chatCustomModelController.text = _chatModel;
        _modelFeedback = null;
      });
      return;
    }
    setState(() {
      _isSavingModel = true;
      _chatUsesCustomModel = false;
      _chatModel = selected;
      _modelFeedback = null;
    });
    await widget.onSaveChatModel?.call(_chatProvider, selected);
    if (!mounted) return;
    setState(() {
      _isSavingModel = false;
      _modelFeedback = 'Chat model set to $selected.';
    });
  }

  Future<void> _applyChatCustomModel() async {
    final trimmed = _chatCustomModelController.text.trim();
    if (trimmed.isEmpty || _isSavingModel) return;
    setState(() {
      _isSavingModel = true;
      _chatModel = trimmed;
      _modelFeedback = null;
    });
    await widget.onSaveChatModel?.call(_chatProvider, trimmed);
    if (!mounted) return;
    setState(() {
      _isSavingModel = false;
      _modelFeedback = 'Chat model set to $trimmed.';
    });
  }

  Future<void> _handleSignInWithGoogle() async {
    if (_isSigningIn || widget.onSignInWithGoogle == null) return;
    setState(() {
      _isSigningIn = true;
      _errorMessage = null;
    });
    try {
      await widget.onSignInWithGoogle!();
      if (!mounted) return;
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSigningIn = false;
        _errorMessage = 'Could not sign in with Google: $e';
      });
    }
  }

  Future<void> _handleSignOut() async {
    if (_isSigningOut || widget.onSignOut == null) return;
    setState(() {
      _isSigningOut = true;
      _errorMessage = null;
    });
    try {
      await widget.onSignOut!();
      if (!mounted) return;
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSigningOut = false;
        _errorMessage = 'Could not sign out: $e';
      });
    }
  }

  Future<void> _handleSyncSupabaseNow() async {
    if (_isSyncingSupabase || widget.onSyncSupabaseNow == null) return;
    setState(() {
      _isSyncingSupabase = true;
      _supabaseHasError = false;
    });
    try {
      final resultText = await widget.onSyncSupabaseNow!();
      if (!mounted) return;
      final lower = resultText.toLowerCase();
      setState(() {
        _isSyncingSupabase = false;
        _supabaseStatusText = resultText;
        _supabaseHasError = lower.contains('failed') ||
            lower.contains('error') ||
            lower.contains('sign in with google') ||
            lower.contains('not initialized');
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSyncingSupabase = false;
        _supabaseStatusText = 'Supabase sync failed: $e';
        _supabaseHasError = true;
      });
    }
  }

  bool get _decisionHasKey {
    if (_savedCustomKey != null && _savedCustomKey!.isNotEmpty) return true;
    if (widget.hasBackendProxy) return true;
    return _decisionProvider == AiProvider.gemini && widget.hasEnvApiKey;
  }

  String get _decisionApiKeyBadgeLabel {
    if (_savedCustomKey != null && _savedCustomKey!.isNotEmpty) {
      return 'Custom Key';
    }
    if (widget.hasBackendProxy) {
      return 'Server Managed';
    }
    if (_decisionProvider == AiProvider.gemini && widget.hasEnvApiKey) {
      return 'Build Key (.env)';
    }
    return 'Key Required';
  }

  bool get _chatHasKey {
    if (_savedChatApiKey != null && _savedChatApiKey!.isNotEmpty) return true;
    if (_chatProvider == _decisionProvider &&
        _savedCustomKey != null &&
        _savedCustomKey!.isNotEmpty) {
      return true;
    }
    if (widget.hasBackendProxy) return true;
    return _chatProvider == AiProvider.gemini && widget.hasEnvApiKey;
  }

  String get _chatApiKeyBadgeLabel {
    if (_savedChatApiKey != null && _savedChatApiKey!.isNotEmpty) {
      return 'Custom Key';
    }
    if (_chatProvider == _decisionProvider &&
        _savedCustomKey != null &&
        _savedCustomKey!.isNotEmpty) {
      return 'Using Decision Key';
    }
    if (widget.hasBackendProxy) {
      return 'Server Managed';
    }
    if (_chatProvider == AiProvider.gemini && widget.hasEnvApiKey) {
      return 'Build Key (.env)';
    }
    return 'Key Required';
  }

  Widget _buildLegacyApiKeySection(ThemeData theme, ColorScheme colorScheme) {
    final hasAnyKey = _decisionHasKey;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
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
            _StatusBadge(
              label: _decisionApiKeyBadgeLabel,
              isPositive: hasAnyKey,
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          'Use your own Google AI Studio key for gemini-decision-1 & Gemini chat discussions. Saved locally on this device only (never synced to Firebase).',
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
                  onPressed: () => _pasteInto(
                    _apiKeyController,
                    clearFeedback: () => _apiKeyFeedback = null,
                  ),
                  icon: const Icon(Icons.content_paste_rounded, size: 18),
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
      ],
    );
  }

  Widget _buildAiModelsAndKeysSection(
    ThemeData theme,
    ColorScheme colorScheme,
  ) {
    final isDecisionTab = _activeAiTab == _AiConfigTab.decision;
    final activeProvider = isDecisionTab ? _decisionProvider : _chatProvider;
    final activeModel = isDecisionTab ? _decisionModel : _chatModel;
    final usesCustomModel =
        isDecisionTab ? _decisionUsesCustomModel : _chatUsesCustomModel;
    final presets = isDecisionTab
        ? AiModelCatalog.decisionPresetsFor(activeProvider)
        : AiModelCatalog.chatPresetsFor(activeProvider);
    final dropdownValue = usesCustomModel
        ? _customModelValue
        : (presets.any((p) => p.modelId == activeModel)
            ? activeModel
            : _customModelValue);

    final customModelController = isDecisionTab
        ? _decisionCustomModelController
        : _chatCustomModelController;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.auto_awesome_rounded, color: colorScheme.primary),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'AI Models & API Keys',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            _StatusBadge(
              label: _decisionApiKeyBadgeLabel,
              isPositive: _decisionHasKey,
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          widget.hasBackendProxy && _savedCustomKey == null
              ? 'Managed securely via the Supabase backend (no API key required). Optional: add your own ${_decisionProvider.shortLabel} key below to override.'
              : 'Add your ${_decisionProvider.shortLabel} API key to start scoring decisions. Stored privately on this device.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          key: const Key('settings_decision_api_key_input'),
          controller: _apiKeyController,
          obscureText: _obscureApiKey,
          autocorrect: false,
          enableSuggestions: false,
          decoration: InputDecoration(
            labelText: '${_decisionProvider.shortLabel} API Key',
            hintText: _decisionProvider.apiKeyHint,
            isDense: true,
            suffixIcon: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: 'Paste key',
                  onPressed: () => _pasteInto(
                    _apiKeyController,
                    clearFeedback: () => _apiKeyFeedback = null,
                  ),
                  icon: const Icon(Icons.content_paste_rounded, size: 18),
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
                key: const Key('settings_decision_remove_key'),
                onPressed: _isSavingKey ? null : _clearApiKey,
                icon: const Icon(Icons.delete_outline_rounded, size: 16),
                label: const Text('Remove'),
              ),
            const Spacer(),
            FilledButton.tonalIcon(
              key: const Key('settings_decision_save_key'),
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
        const SizedBox(height: 12),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(
            color: colorScheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Wrap(
            spacing: 12,
            runSpacing: 4,
            children: [
              Text(
                'Decision: $_decisionModel',
                style: theme.textTheme.labelSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: colorScheme.onSurface,
                ),
              ),
              Text(
                'Chat: $_chatModel',
                style: theme.textTheme.labelSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: colorScheme.primary,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Theme(
          data: theme.copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            key: const Key('settings_advanced_ai_toggle'),
            tilePadding: EdgeInsets.zero,
            childrenPadding: const EdgeInsets.only(top: 8),
            title: Text(
              'Advanced AI Settings',
              style: theme.textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            subtitle: Text(
              'Switch providers, pick models, or set a separate Chat key',
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            children: [
              SizedBox(
                width: double.infinity,
                child: SegmentedButton<_AiConfigTab>(
                  segments: const [
                    ButtonSegment<_AiConfigTab>(
                      value: _AiConfigTab.decision,
                      label: Text('Decision'),
                      icon: Icon(Icons.analytics_outlined, size: 17),
                    ),
                    ButtonSegment<_AiConfigTab>(
                      value: _AiConfigTab.chat,
                      label: Text('Chat Discussion'),
                      icon: Icon(Icons.forum_outlined, size: 17),
                    ),
                  ],
                  selected: <_AiConfigTab>{_activeAiTab},
                  showSelectedIcon: false,
                  onSelectionChanged: (selection) {
                    setState(() {
                      _activeAiTab = selection.first;
                      _modelFeedback = null;
                    });
                  },
                ),
              ),
              const SizedBox(height: 14),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  isDecisionTab ? 'Decision Provider' : 'Chat Provider',
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerLeft,
                child: Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: AiProvider.values.map((provider) {
                    final selected = provider == activeProvider;
                    return ChoiceChip(
                      key: Key(
                        'settings_${isDecisionTab ? 'decision' : 'chat'}_provider_${provider.name}',
                      ),
                      label: Text(provider.shortLabel),
                      selected: selected,
                      onSelected: _isSavingModel
                          ? null
                          : (_) {
                              if (isDecisionTab) {
                                _selectDecisionProvider(provider);
                              } else {
                                _selectChatProvider(provider);
                              }
                            },
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  isDecisionTab ? 'Decision Model' : 'Chat Model',
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              DropdownButtonFormField<String>(
                key: ValueKey<String>(
                  '${isDecisionTab ? 'decision' : 'chat'}_model_${activeProvider.name}_$dropdownValue',
                ),
                initialValue: dropdownValue,
                isExpanded: true,
                decoration: const InputDecoration(
                  isDense: true,
                  contentPadding:
                      EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                ),
                items: [
                  ...presets.map(
                    (preset) => DropdownMenuItem<String>(
                      value: preset.modelId,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            preset.displayName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            preset.subtitle,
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
                  const DropdownMenuItem<String>(
                    value: _customModelValue,
                    child: Text('Custom model ID...'),
                  ),
                ],
                selectedItemBuilder: (context) => [
                  ...presets.map(
                    (preset) => Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        preset.displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: Text('Custom model ID...'),
                  ),
                ],
                onChanged: _isSavingModel
                    ? null
                    : (value) {
                        if (isDecisionTab) {
                          _selectDecisionModelPreset(value);
                        } else {
                          _selectChatModelPreset(value);
                        }
                      },
              ),
              if (usesCustomModel) ...[
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        key: Key(
                          'settings_${isDecisionTab ? 'decision' : 'chat'}_custom_model_input',
                        ),
                        controller: customModelController,
                        autocorrect: false,
                        enableSuggestions: false,
                        decoration: InputDecoration(
                          hintText: activeProvider == AiProvider.gemini
                              ? 'e.g. gemini-2.5-flash'
                              : activeProvider == AiProvider.openai
                                  ? 'e.g. gpt-4.1'
                                  : 'e.g. claude-opus-4-1',
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton.tonal(
                      key: Key(
                        'settings_${isDecisionTab ? 'decision' : 'chat'}_apply_custom_model',
                      ),
                      onPressed: _isSavingModel
                          ? null
                          : (isDecisionTab
                              ? _applyDecisionCustomModel
                              : _applyChatCustomModel),
                      child: const Text('Apply'),
                    ),
                  ],
                ),
              ],
              if (_modelFeedback != null) ...[
                const SizedBox(height: 6),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    _modelFeedback!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
              if (!isDecisionTab) ...[
                const SizedBox(height: 16),
                Row(
                  children: [
                    Icon(Icons.key_rounded,
                        size: 18, color: colorScheme.primary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '${_chatProvider.shortLabel} API Key (Chat)',
                        style: theme.textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    _StatusBadge(
                      label: _chatApiKeyBadgeLabel,
                      isPositive: _chatHasKey,
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    _chatProvider == _decisionProvider
                        ? 'Leave blank to reuse your main API key, or save a separate key for Chat.'
                        : 'Required when Chat uses ${_chatProvider.displayLabel}. Stored locally on this device only.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  key: const Key('settings_chat_api_key_input'),
                  controller: _chatApiKeyController,
                  obscureText: _obscureChatApiKey,
                  autocorrect: false,
                  enableSuggestions: false,
                  decoration: InputDecoration(
                    hintText: _chatProvider.apiKeyHint,
                    isDense: true,
                    suffixIcon: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: 'Paste key',
                          onPressed: () => _pasteInto(
                            _chatApiKeyController,
                            clearFeedback: () => _chatApiKeyFeedback = null,
                          ),
                          icon:
                              const Icon(Icons.content_paste_rounded, size: 18),
                        ),
                        IconButton(
                          tooltip:
                              _obscureChatApiKey ? 'Show key' : 'Hide key',
                          onPressed: () => setState(
                            () => _obscureChatApiKey = !_obscureChatApiKey,
                          ),
                          icon: Icon(
                            _obscureChatApiKey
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
                    if (_savedChatApiKey != null)
                      TextButton.icon(
                        key: const Key('settings_chat_remove_key'),
                        onPressed:
                            _isSavingChatKey ? null : _clearChatApiKey,
                        icon:
                            const Icon(Icons.delete_outline_rounded, size: 16),
                        label: const Text('Remove'),
                      ),
                    const Spacer(),
                    FilledButton.tonalIcon(
                      key: const Key('settings_chat_save_key'),
                      onPressed: _isSavingChatKey ? null : _saveChatApiKey,
                      icon: _isSavingChatKey
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.save_rounded, size: 16),
                      label: const Text('Save Chat Key'),
                    ),
                  ],
                ),
                if (_chatApiKeyFeedback != null) ...[
                  const SizedBox(height: 6),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      _chatApiKeyFeedback!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildCard({
    required ThemeData theme,
    required ColorScheme colorScheme,
    required Widget child,
  }) {
    final isLight = theme.brightness == Brightness.light;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isLight ? Colors.white : colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(20),
      ),
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    final hasAccountSection =
        (widget.signedInUser != null && widget.onSignOut != null) ||
            widget.onSignInWithGoogle != null;
    final hasAppearanceSection = widget.onThemeModeChanged != null;

    final content = SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        16,
        widget.isFullScreen ? 8 : 12,
        16,
        24 + bottomInset,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!widget.isFullScreen)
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
          if (hasAccountSection || hasAppearanceSection) ...[
            _buildCard(
              theme: theme,
              colorScheme: colorScheme,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (widget.signedInUser != null &&
                      widget.onSignOut != null) ...[
                    Row(
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: colorScheme.primaryContainer,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          alignment: Alignment.center,
                          child: Icon(
                            Icons.verified_user_outlined,
                            size: 20,
                            color: colorScheme.onPrimaryContainer,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Account',
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                widget.signedInUser!.displayLabel,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: colorScheme.onSurfaceVariant,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton.icon(
                          key: const Key('settings_sign_out_button'),
                          onPressed: _isSigningOut ? null : _handleSignOut,
                          icon: _isSigningOut
                              ? const SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.logout_rounded, size: 16),
                          label: const Text('Sign Out'),
                        ),
                      ],
                    ),
                  ] else if (widget.onSignInWithGoogle != null) ...[
                    Row(
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: colorScheme.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          alignment: Alignment.center,
                          child: Icon(
                            Icons.account_circle_outlined,
                            size: 21,
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Account',
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                'Sign in to sync across devices',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        FilledButton.tonalIcon(
                          key: const Key('settings_sign_in_button'),
                          onPressed:
                              _isSigningIn ? null : _handleSignInWithGoogle,
                          icon: _isSigningIn
                              ? const SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.login_rounded, size: 16),
                          label: const Text('Sign In'),
                        ),
                      ],
                    ),
                  ],
                  if (hasAccountSection && hasAppearanceSection) ...[
                    const SizedBox(height: 16),
                    const Divider(height: 1),
                    const SizedBox(height: 16),
                  ],
                  if (hasAppearanceSection) ...[
                    Row(
                      children: [
                        Icon(
                          _selectedThemeMode == ThemeMode.dark
                              ? Icons.dark_mode_rounded
                              : Icons.light_mode_rounded,
                          size: 20,
                          color: colorScheme.primary,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Appearance',
                            style: theme.textTheme.titleSmall?.copyWith(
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
                            icon: Icon(Icons.light_mode_outlined, size: 18),
                          ),
                          ButtonSegment<ThemeMode>(
                            value: ThemeMode.dark,
                            label: Text('Dark'),
                            icon: Icon(Icons.dark_mode_outlined, size: 18),
                          ),
                        ],
                        selected: <ThemeMode>{_selectedThemeMode},
                        showSelectedIcon: false,
                        onSelectionChanged: (selection) async {
                          final next = selection.first;
                          if (next == _selectedThemeMode) return;
                          setState(() => _selectedThemeMode = next);
                          await widget.onThemeModeChanged?.call(next);
                        },
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 14),
          ],
          _buildCard(
            theme: theme,
            colorScheme: colorScheme,
            child: _supportsModelAndChatSettings
                ? _buildAiModelsAndKeysSection(theme, colorScheme)
                : _buildLegacyApiKeySection(theme, colorScheme),
          ),
          const SizedBox(height: 14),
          _buildCard(
            theme: theme,
            colorScheme: colorScheme,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      _selectedMode == StorageMode.firebase
                          ? Icons.cloud_done_outlined
                          : Icons.smartphone_rounded,
                      color: colorScheme.primary,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Data & Cloud Sync',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            _selectedMode == StorageMode.firebase
                                ? 'Synced to cloud storage'
                                : 'Saved privately on this device',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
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
                        _selectedMode == StorageMode.firebase
                            ? 'Cloud'
                            : 'On Device',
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
                const SizedBox(height: 6),
                Theme(
                  data: theme.copyWith(dividerColor: Colors.transparent),
                  child: ExpansionTile(
                    key: const Key('settings_storage_options_toggle'),
                    tilePadding: EdgeInsets.zero,
                    childrenPadding: const EdgeInsets.only(top: 8),
                    title: Text(
                      'Storage & Sync Options',
                      style: theme.textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    subtitle: Text(
                      'Switch between on-device storage and cloud sync',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    children: [
                      _StorageOptionTile(
                        title: 'Local Storage (Default)',
                        subtitle:
                            'Saved directly on this device. Fast, private, and works offline.',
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
                                'Sync templates and decision history across devices.')
                            : 'Sync templates and history via Cloud Firestore. Requires Firebase setup.',
                        icon: Icons.cloud_sync_rounded,
                        selected: _selectedMode == StorageMode.firebase,
                        busy:
                            _isSwitching && _selectedMode != StorageMode.firebase,
                        trailingBadge: widget.firebaseStatus.isConfigured
                            ? 'Ready'
                            : 'Setup needed',
                        onTap: () => _selectMode(StorageMode.firebase),
                      ),
                      if (_supabaseStatusText != null) ...[
                        const SizedBox(height: 12),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: _supabaseHasError
                                ? colorScheme.errorContainer
                                    .withValues(alpha: 0.7)
                                : colorScheme.surfaceContainerLow,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Icon(
                                _supabaseHasError
                                    ? Icons.cloud_off_rounded
                                    : Icons.cloud_upload_outlined,
                                size: 18,
                                color: _supabaseHasError
                                    ? colorScheme.onErrorContainer
                                    : colorScheme.primary,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Cloud Backup',
                                      style:
                                          theme.textTheme.labelMedium?.copyWith(
                                        fontWeight: FontWeight.w700,
                                        color: _supabaseHasError
                                            ? colorScheme.onErrorContainer
                                            : colorScheme.onSurface,
                                      ),
                                    ),
                                    Text(
                                      _supabaseStatusText!,
                                      style:
                                          theme.textTheme.bodySmall?.copyWith(
                                        color: _supabaseHasError
                                            ? colorScheme.onErrorContainer
                                            : colorScheme.onSurfaceVariant,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (widget.onSyncSupabaseNow != null) ...[
                                const SizedBox(width: 8),
                                FilledButton.tonal(
                                  onPressed: _isSyncingSupabase
                                      ? null
                                      : _handleSyncSupabaseNow,
                                  style: FilledButton.styleFrom(
                                    visualDensity: VisualDensity.compact,
                                  ),
                                  child: _isSyncingSupabase
                                      ? const SizedBox(
                                          width: 14,
                                          height: 14,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                          ),
                                        )
                                      : const Text('Sync Now'),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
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
              ],
            ),
          ),
          if (!widget.isFullScreen) ...[
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton.tonal(
                onPressed: (_isSwitching ||
                        _isSavingKey ||
                        _isSavingChatKey ||
                        _isSavingModel)
                    ? null
                    : () => Navigator.pop(context),
                child: const Text('Done'),
              ),
            ),
          ],
        ],
      ),
    );

    if (widget.isFullScreen) {
      return SafeArea(child: content);
    }

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.9,
        ),
        child: content,
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  final String label;
  final bool isPositive;

  const _StatusBadge({
    required this.label,
    required this.isPositive,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: isPositive
            ? colorScheme.primaryContainer
            : colorScheme.errorContainer,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: theme.textTheme.labelSmall?.copyWith(
          fontWeight: FontWeight.w700,
          color: isPositive
              ? colorScheme.onPrimaryContainer
              : colorScheme.onErrorContainer,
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
