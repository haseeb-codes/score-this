enum AiProvider {
  gemini,
  openai,
  anthropic;

  String get displayLabel {
    switch (this) {
      case AiProvider.gemini:
        return 'Google Gemini';
      case AiProvider.openai:
        return 'OpenAI';
      case AiProvider.anthropic:
        return 'Anthropic Claude';
    }
  }

  String get shortLabel {
    switch (this) {
      case AiProvider.gemini:
        return 'Gemini';
      case AiProvider.openai:
        return 'OpenAI';
      case AiProvider.anthropic:
        return 'Claude';
    }
  }

  String get apiKeyHint {
    switch (this) {
      case AiProvider.gemini:
        return 'AIza...';
      case AiProvider.openai:
        return 'sk-...';
      case AiProvider.anthropic:
        return 'sk-ant-...';
    }
  }

  String get defaultDecisionModel {
    switch (this) {
      case AiProvider.gemini:
        return 'gemini-decision-1';
      case AiProvider.openai:
        return 'gpt-4o-mini';
      case AiProvider.anthropic:
        return 'claude-sonnet-4-5';
    }
  }

  String get defaultChatModel {
    switch (this) {
      case AiProvider.gemini:
        return 'gemini-flash-latest';
      case AiProvider.openai:
        return 'gpt-4o-mini';
      case AiProvider.anthropic:
        return 'claude-sonnet-4-5';
    }
  }

  String get storageKey => name;

  static AiProvider fromStorageKey(String? value) {
    for (final provider in AiProvider.values) {
      if (provider.name == value) {
        return provider;
      }
    }
    return AiProvider.gemini;
  }
}

class AiModelPreset {
  final AiProvider provider;
  final String modelId;
  final String displayName;
  final String subtitle;

  const AiModelPreset({
    required this.provider,
    required this.modelId,
    required this.displayName,
    required this.subtitle,
  });
}

class AiModelCatalog {
  static const List<AiModelPreset> decisionPresets = <AiModelPreset>[
    AiModelPreset(
      provider: AiProvider.gemini,
      modelId: 'gemini-decision-1',
      displayName: 'gemini-decision-1',
      subtitle: 'Default • Calibrated Decisions API',
    ),
    AiModelPreset(
      provider: AiProvider.gemini,
      modelId: 'gemini-flash-latest',
      displayName: 'gemini-flash-latest',
      subtitle: 'Fast multimodal JSON scoring',
    ),
    AiModelPreset(
      provider: AiProvider.gemini,
      modelId: 'gemini-2.5-pro',
      displayName: 'gemini-2.5-pro',
      subtitle: 'Deep Gemini reasoning',
    ),
    AiModelPreset(
      provider: AiProvider.gemini,
      modelId: 'gemini-3-flash-preview',
      displayName: 'gemini-3-flash-preview',
      subtitle: 'Next-gen Gemini Flash preview',
    ),
    AiModelPreset(
      provider: AiProvider.openai,
      modelId: 'gpt-4o-mini',
      displayName: 'gpt-4o-mini',
      subtitle: 'Fast multimodal OpenAI',
    ),
    AiModelPreset(
      provider: AiProvider.openai,
      modelId: 'gpt-4o',
      displayName: 'gpt-4o',
      subtitle: 'Flagship multimodal OpenAI',
    ),
    AiModelPreset(
      provider: AiProvider.openai,
      modelId: 'gpt-4.1-mini',
      displayName: 'gpt-4.1-mini',
      subtitle: 'Balanced OpenAI reasoning',
    ),
    AiModelPreset(
      provider: AiProvider.anthropic,
      modelId: 'claude-sonnet-4-5',
      displayName: 'claude-sonnet-4-5',
      subtitle: 'Balanced multimodal Claude',
    ),
    AiModelPreset(
      provider: AiProvider.anthropic,
      modelId: 'claude-haiku-4-5',
      displayName: 'claude-haiku-4-5',
      subtitle: 'Fast multimodal Claude',
    ),
  ];

  static const List<AiModelPreset> chatPresets = <AiModelPreset>[
    AiModelPreset(
      provider: AiProvider.gemini,
      modelId: 'gemini-flash-latest',
      displayName: 'gemini-flash-latest',
      subtitle: 'Default • Fast multimodal chat',
    ),
    AiModelPreset(
      provider: AiProvider.gemini,
      modelId: 'gemini-2.5-pro',
      displayName: 'gemini-2.5-pro',
      subtitle: 'Deep Gemini reasoning',
    ),
    AiModelPreset(
      provider: AiProvider.gemini,
      modelId: 'gemini-3-flash-preview',
      displayName: 'gemini-3-flash-preview',
      subtitle: 'Next-gen Gemini Flash preview',
    ),
    AiModelPreset(
      provider: AiProvider.gemini,
      modelId: 'gemini-3.5-flash-lite',
      displayName: 'gemini-3.5-flash-lite',
      subtitle: 'Ultra-fast lightweight chat',
    ),
    AiModelPreset(
      provider: AiProvider.openai,
      modelId: 'gpt-4o-mini',
      displayName: 'gpt-4o-mini',
      subtitle: 'Fast multimodal OpenAI',
    ),
    AiModelPreset(
      provider: AiProvider.openai,
      modelId: 'gpt-4o',
      displayName: 'gpt-4o',
      subtitle: 'Flagship multimodal OpenAI',
    ),
    AiModelPreset(
      provider: AiProvider.openai,
      modelId: 'gpt-4.1-mini',
      displayName: 'gpt-4.1-mini',
      subtitle: 'Balanced OpenAI reasoning',
    ),
    AiModelPreset(
      provider: AiProvider.anthropic,
      modelId: 'claude-sonnet-4-5',
      displayName: 'claude-sonnet-4-5',
      subtitle: 'Balanced multimodal Claude',
    ),
    AiModelPreset(
      provider: AiProvider.anthropic,
      modelId: 'claude-haiku-4-5',
      displayName: 'claude-haiku-4-5',
      subtitle: 'Fast multimodal Claude',
    ),
  ];

  static List<AiModelPreset> decisionPresetsFor(AiProvider provider) {
    return decisionPresets.where((p) => p.provider == provider).toList();
  }

  static List<AiModelPreset> chatPresetsFor(AiProvider provider) {
    return chatPresets.where((p) => p.provider == provider).toList();
  }
}
