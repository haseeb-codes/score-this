import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../models/decision_outcome.dart';
import '../models/decision_template.dart';
import 'decision_repository.dart';

class LocalDecisionRepository implements DecisionRepository {
  static const String templatesBoxName = 'hmd_templates_v1';
  static const String historyBoxName = 'hmd_history_v1';
  static const String settingsBoxName = 'hmd_settings_v1';

  static const String _seededKey = 'starter_templates_seeded_v1';
  static const String _seededV2Key = 'starter_templates_seeded_v2';
  static const String _storageModeKey = 'preferred_storage_mode';
  static const String _customApiKeyKey = 'custom_gemini_api_key';
  static const String _themeModeKey = 'preferred_theme_mode';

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
    final alreadySeededV2 = _settingsBox!.get(_seededV2Key) == 'true';
    if (!alreadySeeded && _templatesBox!.isEmpty) {
      for (final template in DecisionRepository.buildStarterTemplates()) {
        await _templatesBox!.put(template.id, template.toRawJson());
      }
      await _settingsBox!.put(_seededKey, 'true');
      await _settingsBox!.put(_seededV2Key, 'true');
    } else if (!alreadySeededV2) {
      // Gently add new v0.2 pre-stored starter templates without overwriting
      // existing templates on upgraded installs.
      for (final template in DecisionRepository.buildStarterTemplates()) {
        if (!_templatesBox!.containsKey(template.id)) {
          await _templatesBox!.put(template.id, template.toRawJson());
        }
      }
      await _settingsBox!.put(_seededV2Key, 'true');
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

  /// Returns the user's locally saved Gemini API key, or null if not set.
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
