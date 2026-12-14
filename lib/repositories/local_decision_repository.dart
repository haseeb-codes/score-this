import 'dart:math';

import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../models/ai_model_config.dart';
import '../models/decision_outcome.dart';
import '../models/decision_template.dart';
import 'decision_repository.dart';

class LocalDecisionRepository implements DecisionRepository {
  static const String templatesBoxName = 'hmd_templates_v1';
  static const String historyBoxName = 'hmd_history_v1';
  static const String settingsBoxName = 'hmd_settings_v1';

  static const String _seededKey = 'starter_templates_seeded_v1';
  static const String _latestStarterSeedKey = 'starter_templates_seeded_v23';
  static const String _storageModeKey = 'preferred_storage_mode';
  static const String _customApiKeyKey = 'custom_gemini_api_key';
  static const String _customChatApiKeyKey = 'custom_chat_api_key';
  static const String _decisionProviderKey = 'preferred_decision_provider';
  static const String _decisionModelKey = 'preferred_decision_model';
  static const String _chatProviderKey = 'preferred_chat_provider';
  static const String _chatModelKey = 'preferred_chat_model';
  static const String _themeModeKey = 'preferred_theme_mode';
  static const String _deviceInstallationIdKey = 'device_installation_id';

  Box<String>? _templatesBox;
  Box<String>? _historyBox;
  Box<String>? _settingsBox;

  LocalDecisionRepository({
    Box<String>? templatesBox,
    Box<String>? historyBox,
    Box<String>? settingsBox,
  })  : _templatesBox = templatesBox,
        _historyBox = historyBox,
        _settingsBox = settingsBox;

  @override
  String get storageLabel => 'Local Storage';

  Future<void> init() async {
    _templatesBox ??= await Hive.openBox<String>(templatesBoxName);
    _historyBox ??= await Hive.openBox<String>(historyBoxName);
    _settingsBox ??= await Hive.openBox<String>(settingsBoxName);

    final alreadySeeded = _settingsBox!.get(_seededKey) == 'true';
    final alreadySeededLatest =
        _settingsBox!.get(_latestStarterSeedKey) == 'true';
    if (!alreadySeeded && _templatesBox!.isEmpty) {
      for (final template in DecisionRepository.buildStarterTemplates()) {
        await _templatesBox!.put(template.id, template.toRawJson());
      }
      await _settingsBox!.put(_seededKey, 'true');
      await _settingsBox!.put(_latestStarterSeedKey, 'true');
    } else if (!alreadySeededLatest) {
      // Remove legacy retired starter templates while preserving any custom
      // user-created templates.
      for (final legacyId in DecisionRepository.legacyRemovedStarterIds) {
        if (_templatesBox!.containsKey(legacyId)) {
          await _templatesBox!.delete(legacyId);
        }
      }

      // Gently add newly preloaded starter templates (and any newly added
      // questions on existing multi-question starter templates) without
      // overwriting existing user edits on upgraded installs.
      for (final template in DecisionRepository.buildStarterTemplates()) {
        final existingRaw = _templatesBox!.get(template.id);
        if (existingRaw == null) {
          await _templatesBox!.put(template.id, template.toRawJson());
        } else if (template.isMultiQuestion) {
          try {
            final existing = DecisionTemplate.fromRawJson(existingRaw);
            final existingQIds = existing.questions.map((q) => q.id).toSet();
            final missingQuestions = template.questions
                .where((q) => !existingQIds.contains(q.id))
                .toList();
            final needsSampleImages = existing.sampleImageAssets.isEmpty &&
                template.sampleImageAssets.isNotEmpty;
            final needsDescription = (existing.description == null ||
                    existing.description!.trim().isEmpty) &&
                template.description != null;
            if (missingQuestions.isNotEmpty ||
                needsSampleImages ||
                needsDescription) {
              final merged = existing.copyWith(
                questions: missingQuestions.isNotEmpty
                    ? <DecisionQuestion>[
                        ...existing.questions,
                        ...missingQuestions,
                      ]
                    : existing.questions,
                description: existing.description ?? template.description,
                sampleImageAssets: needsSampleImages
                    ? template.sampleImageAssets
                    : existing.sampleImageAssets,
              );
              await _templatesBox!.put(template.id, merged.toRawJson());
            }
          } catch (_) {
            // Keep existing entry untouched if parsing fails.
          }
        }
      }
      await _settingsBox!.put(_latestStarterSeedKey, 'true');
    }
  }

  Box<String> get _requireTemplatesBox {
    final box = _templatesBox;
    if (box == null || !box.isOpen) {
      throw StateError('LocalDecisionRepository has not been initialized.');
    }
    return box;
  }

  Box<String> get _requireHistoryBox {
    final box = _historyBox;
    if (box == null || !box.isOpen) {
      throw StateError('LocalDecisionRepository has not been initialized.');
    }
    return box;
  }

  Box<String> get _requireSettingsBox {
    final box = _settingsBox;
    if (box == null || !box.isOpen) {
      throw StateError('LocalDecisionRepository has not been initialized.');
    }
    return box;
  }

  StorageMode getSavedStorageMode() {
    final raw = _settingsBox?.get(_storageModeKey);
    return StorageMode.fromStorageKey(raw);
  }

  Future<void> setSavedStorageMode(StorageMode mode) async {
    await _requireSettingsBox.put(_storageModeKey, mode.storageKey);
  }

  /// Returns the user's saved app theme mode, defaulting to [ThemeMode.light].
  ThemeMode getSavedThemeMode() {
    final raw = _settingsBox?.get(_themeModeKey);
    if (raw == 'dark') return ThemeMode.dark;
    return ThemeMode.light;
  }

  Future<void> setSavedThemeMode(ThemeMode mode) async {
    final value = mode == ThemeMode.dark ? 'dark' : 'light';
    await _requireSettingsBox.put(_themeModeKey, value);
  }

  /// Returns the user's locally saved Decision API key, or null if not set.
  /// Stored on-device only and never synced to Firebase.
  String? getCustomApiKey() {
    final raw = _settingsBox?.get(_customApiKeyKey)?.trim();
    if (raw == null || raw.isEmpty) return null;
    return raw;
  }

  Future<void> setCustomApiKey(String? apiKey) async {
    final trimmed = apiKey?.trim() ?? '';
    if (trimmed.isEmpty) {
      await _requireSettingsBox.delete(_customApiKeyKey);
    } else {
      await _requireSettingsBox.put(_customApiKeyKey, trimmed);
    }
  }

  /// Returns the user's locally saved Chat Discussion API key, or null if not set.
  /// Stored on-device only and never synced to Firebase.
  String? getCustomChatApiKey() {
    final raw = _settingsBox?.get(_customChatApiKeyKey)?.trim();
    if (raw == null || raw.isEmpty) return null;
    return raw;
  }

  Future<void> setCustomChatApiKey(String? apiKey) async {
    final trimmed = apiKey?.trim() ?? '';
    if (trimmed.isEmpty) {
      await _requireSettingsBox.delete(_customChatApiKeyKey);
    } else {
      await _requireSettingsBox.put(_customChatApiKeyKey, trimmed);
    }
  }

  AiProvider getDecisionProvider() {
    return AiProvider.fromStorageKey(_settingsBox?.get(_decisionProviderKey));
  }

  Future<void> setDecisionProvider(AiProvider provider) async {
    await _requireSettingsBox.put(_decisionProviderKey, provider.storageKey);
  }

  String? getDecisionModel() {
    final raw = _settingsBox?.get(_decisionModelKey)?.trim();
    if (raw == null || raw.isEmpty) return null;
    return raw;
  }

  Future<void> setDecisionModel(String? modelId) async {
    final trimmed = modelId?.trim() ?? '';
    if (trimmed.isEmpty) {
      await _requireSettingsBox.delete(_decisionModelKey);
    } else {
      await _requireSettingsBox.put(_decisionModelKey, trimmed);
    }
  }

  AiProvider getChatProvider() {
    return AiProvider.fromStorageKey(_settingsBox?.get(_chatProviderKey));
  }

  Future<void> setChatProvider(AiProvider provider) async {
    await _requireSettingsBox.put(_chatProviderKey, provider.storageKey);
  }

  String? getChatModel() {
    final raw = _settingsBox?.get(_chatModelKey)?.trim();
    if (raw == null || raw.isEmpty) return null;
    return raw;
  }

  Future<void> setChatModel(String? modelId) async {
    final trimmed = modelId?.trim() ?? '';
    if (trimmed.isEmpty) {
      await _requireSettingsBox.delete(_chatModelKey);
    } else {
      await _requireSettingsBox.put(_chatModelKey, trimmed);
    }
  }

  /// Returns a stable, high-entropy 32-char device installation ID persisted
  /// locally in Hive for Supabase `user_devices` and `claim_device_history`.
  Future<String> getOrCreateDeviceInstallationId() async {
    final existing = _settingsBox?.get(_deviceInstallationIdKey)?.trim();
    if (existing != null && existing.length >= 16) {
      return existing;
    }
    final generated = _generateDeviceInstallationId();
    if (_settingsBox != null && _settingsBox!.isOpen) {
      await _settingsBox!.put(_deviceInstallationIdKey, generated);
    }
    return generated;
  }

  static String _generateDeviceInstallationId() {
    final random = Random.secure();
    final buffer = StringBuffer('dev_');
    for (var i = 0; i < 28; i++) {
      buffer.write(random.nextInt(16).toRadixString(16));
    }
    return buffer.toString();
  }

  @override
  Future<List<DecisionTemplate>> getTemplates() async {
    final box = _requireTemplatesBox;
    final items = <DecisionTemplate>[];
    for (final raw in box.values) {
      try {
        items.add(DecisionTemplate.fromRawJson(raw));
      } catch (_) {
        // Ignore corrupted entries gracefully.
      }
    }
    items.sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return items;
  }

  @override
  Future<void> saveTemplate(DecisionTemplate template) async {
    await _requireTemplatesBox.put(template.id, template.toRawJson());
  }

  @override
  Future<void> deleteTemplate(String templateId) async {
    await _requireTemplatesBox.delete(templateId);
  }

  @override
  Future<List<DecisionOutcome>> getHistory({int limit = 50}) async {
    final box = _requireHistoryBox;
    final items = <DecisionOutcome>[];
    for (final raw in box.values) {
      try {
        items.add(DecisionOutcome.fromRawJson(raw));
      } catch (_) {
        // Ignore corrupted entries gracefully.
      }
    }
    items.sort((a, b) => b.timestamp.compareTo(a.timestamp));
    if (items.length > limit) {
      return items.sublist(0, limit);
    }
    return items;
  }

  @override
  Future<void> saveOutcome(DecisionOutcome outcome) async {
    await _requireHistoryBox.put(outcome.id, outcome.toRawJson());
  }

  @override
  Future<void> deleteOutcome(String outcomeId) async {
    await _requireHistoryBox.delete(outcomeId);
  }

  @override
  Future<void> clearHistory() async {
    await _requireHistoryBox.clear();
  }
}
