import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../models/ai_model_config.dart';
import '../models/decision_outcome.dart';
import 'supabase_ai_proxy_service.dart';

enum GeminiChatRole {
  user,
  model;

  String get apiRole => this == GeminiChatRole.user ? 'user' : 'model';
}

class GeminiChatMessage {
  final String id;
  final GeminiChatRole role;
  final String text;
  final bool includesDecisionContext;
  final bool includesImage;
  final DateTime timestamp;

  GeminiChatMessage({
    required this.id,
    required this.role,
    required this.text,
    this.includesDecisionContext = false,
    this.includesImage = false,
    DateTime? timestamp,
  }) : timestamp = timestamp ?? DateTime.now();
}

class GeminiChatException implements Exception {
  final String message;
  final int? statusCode;
  final bool isTimeout;
  final bool isMissingApiKey;

  const GeminiChatException(
    this.message, {
    this.statusCode,
    this.isTimeout = false,
    this.isMissingApiKey = false,
  });

  @override
  String toString() => message;
}

class GeminiChatService {
  static const String defaultModelName = 'gemini-flash-latest';
  static const String _openAiEndpointUrl =
      'https://api.openai.com/v1/chat/completions';
  static const String _anthropicEndpointUrl =
      'https://api.anthropic.com/v1/messages';
  static const String _envApiKey = String.fromEnvironment('GEMINI_API_KEY');
  static const String _envChatModel =
      String.fromEnvironment('GEMINI_CHAT_MODEL');

  final String? _explicitApiKey;
  final String? Function()? _apiKeyProvider;
  final String? Function()? _fallbackApiKeyProvider;
  final AiProvider Function()? _fallbackProviderSelector;
  final AiProvider? _explicitProvider;
  final AiProvider Function()? _providerSelector;
  final String? _explicitModelName;
  final String? Function()? _modelNameProvider;
  final SupabaseAiProxyService? _aiProxyService;
  final http.Client _httpClient;
  final Duration timeout;

  GeminiChatService({
    String? apiKey,
    String? Function()? apiKeyProvider,
    String? Function()? fallbackApiKeyProvider,
    AiProvider Function()? fallbackProviderSelector,
    AiProvider? provider,
    AiProvider Function()? providerSelector,
    String? modelName,
    String? Function()? modelNameProvider,
    SupabaseAiProxyService? aiProxyService,
    http.Client? httpClient,
    this.timeout = const Duration(seconds: 35),
  })  : _explicitApiKey = apiKey?.trim(),
        _apiKeyProvider = apiKeyProvider,
        _fallbackApiKeyProvider = fallbackApiKeyProvider,
        _fallbackProviderSelector = fallbackProviderSelector,
        _explicitProvider = provider,
        _providerSelector = providerSelector,
        _explicitModelName = modelName?.trim(),
        _modelNameProvider = modelNameProvider,
        _aiProxyService = aiProxyService,
        _httpClient = httpClient ?? http.Client();

  AiProvider get activeProvider =>
      _explicitProvider ?? _providerSelector?.call() ?? AiProvider.gemini;

  String get modelName {
    if (_explicitModelName != null && _explicitModelName.isNotEmpty) {
      return _explicitModelName;
    }
    final provided = _modelNameProvider?.call()?.trim();
    if (provided != null && provided.isNotEmpty) {
      return provided;
    }
    if (activeProvider == AiProvider.gemini) {
      final envModel = _envChatModel.trim();
      if (envModel.isNotEmpty) {
        return envModel;
      }
      return defaultModelName;
    }
    return activeProvider.defaultChatModel;
  }

  String get endpointUrl {
    switch (activeProvider) {
      case AiProvider.gemini:
        return 'https://generativelanguage.googleapis.com/v1beta/models/$modelName:generateContent';
      case AiProvider.openai:
        return _openAiEndpointUrl;
      case AiProvider.anthropic:
        return _anthropicEndpointUrl;
    }
  }

  bool get hasBackendProxy => _aiProxyService?.isConfigured == true;

  String _resolveUserOrExplicitApiKey() {
    if (_explicitApiKey != null) {
      return _explicitApiKey;
    }
    final provided = _apiKeyProvider?.call()?.trim();
    if (provided != null && provided.isNotEmpty) {
      return provided;
    }
    final fallbackProvider =
        _fallbackProviderSelector?.call() ?? AiProvider.gemini;
    if (activeProvider == fallbackProvider) {
      final fallbackKey = _fallbackApiKeyProvider?.call()?.trim();
      if (fallbackKey != null && fallbackKey.isNotEmpty) {
        return fallbackKey;
      }
    }
    return '';
  }

  bool get _shouldUseBackendProxy =>
      _resolveUserOrExplicitApiKey().isEmpty && hasBackendProxy;

  String _resolveApiKey() {
    final userOrExplicit = _resolveUserOrExplicitApiKey();
    if (userOrExplicit.isNotEmpty) {
      return userOrExplicit;
    }
    if (activeProvider == AiProvider.gemini) {
      return _envApiKey.trim();
    }
    return '';
  }

  bool get hasEnvApiKey => _envApiKey.trim().isNotEmpty;

  bool get hasApiKey => _resolveApiKey().isNotEmpty || hasBackendProxy;

  /// Builds a concise, natural starter message asking Gemini to briefly explain
  /// why the decision model returned these exact probabilities/scores for a
  /// single question.
  String buildInitialPrompt(
    DecisionOutcome outcome, {
    QuestionOutcome? question,
    bool hasImage = false,
  }) {
    final target = question ?? outcome.primaryOutcome;
    final subject = hasImage ? 'this picture' : 'this input';
    final ranked = target.rankedOptions;
    final questionText = target.prompt.trim().isNotEmpty
        ? target.prompt.trim()
        : target.questionTitle;

    if (ranked.length >= 2) {
      final first = ranked[0];
      final second = ranked[1];
      final isCloseSplit = (first.percentage - second.percentage).abs() <= 20;
      final splitSummary =
          '${first.option}: ${first.percentage}% vs ${second.option}: ${second.percentage}%';

      if (isCloseSplit) {
        return 'Briefly explain why the model gave a close split ($splitSummary) '
            'for "$questionText" based on $subject.';
      }

      return 'Briefly explain why the model gave $splitSummary for '
          '"$questionText" based on $subject.';
    }

    return 'Briefly explain why the model chose ${target.winningChoice} '
        '(${target.winningPercentage}%) for "$questionText" based on $subject.';
  }

  /// Generates contextual quick-reply suggestions for continuing the discussion
  /// on an individual question.
  List<String> buildSuggestedFollowUps(
    DecisionOutcome outcome, {
    QuestionOutcome? question,
    bool hasImage = false,
  }) {
    final target = question ?? outcome.primaryOutcome;
    final suggestions = <String>[];

    if (target.rankedOptions.length >= 2) {
      final first = target.rankedOptions[0];
      final second = target.rankedOptions[1];
      final isCloseSplit = (first.percentage - second.percentage).abs() <= 20;
      if (isCloseSplit) {
        suggestions.add('What made this result so close?');
      }
      suggestions.add('What would tip it toward ${second.option}?');
    }

    if (hasImage) {
      suggestions.add('Which visual cues mattered most?');
    } else {
      suggestions.add('Which details in my input mattered most?');
    }

    suggestions.add('What is your own brief take?');
    return suggestions;
  }

  /// Formats structured context for a single individual question sent alongside
  /// the first chat turn.
  String buildDecisionContext(
    DecisionOutcome outcome, {
    QuestionOutcome? question,
    bool hasImage = false,
  }) {
    final target = question ?? outcome.primaryOutcome;
    final buffer = StringBuffer();
    buffer.writeln('=== ScoreThis Question Decision Context ===');
    buffer.writeln('Template: ${outcome.templateName}');
    buffer.writeln('Input Mode: ${outcome.mediaType.displayLabel}');
    buffer.writeln('Image Attached: ${hasImage ? 'Yes' : 'No'}');

    if (outcome.inputSummary != null &&
        outcome.inputSummary!.trim().isNotEmpty) {
      buffer.writeln('User Input / Note: ${outcome.inputSummary!.trim()}');
    }

    buffer.writeln();
    _appendQuestionOutcome(buffer, target);
    buffer.write('=== End Decision Context ===');
    return buffer.toString();
  }

  void _appendQuestionOutcome(
    StringBuffer buffer,
    QuestionOutcome q, {
    String? prefix,
  }) {
    final header = prefix != null ? '$prefix: ${q.questionTitle}' : q.questionTitle;
    buffer.writeln(header);
    if (q.prompt.trim().isNotEmpty) {
      buffer.writeln('Question Prompt: ${q.prompt.trim()}');
    }
    buffer.writeln('Question Type: ${q.questionType.displayLabel}');
    buffer.writeln(
      'Top Choice: ${q.winningChoice} (${q.winningPercentage}%)',
    );
    if (q.score != null) {
      buffer.writeln('Expected Score: ${q.score!.toStringAsFixed(2)}');
    }
    if (q.confidence != null) {
      buffer.writeln('Model Confidence: ${(q.confidence! * 100).round()}%');
    }

    final ranked = q.rankedOptions;
    if (ranked.isNotEmpty) {
      buffer.writeln('Calibrated Probabilities:');
      for (final opt in ranked) {
        buffer.writeln('  - ${opt.option}: ${opt.percentage}%');
      }
    }
    buffer.writeln();
  }

  String _buildSystemInstructionText(AiProvider provider) {
    return 'You are ${provider.displayLabel} helping a user inspect and discuss a single '
        'question result from ScoreThis.\n'
        'The user is sharing that specific question, its calibrated '
        'probabilities/scores, and any accompanying image or text input.\n'
        '- Keep every response brief, direct, and to the point: use '
        '2–4 short sentences or 2–3 concise bullet points unless the '
        'user explicitly asks for a longer breakdown. Avoid filler, '
        'repetition, or lengthy preambles.\n'
        '- Focus strictly on the shared question and explain the most '
        'likely visual cues (if an image is attached) or input details '
        'behind the percentages (especially close splits like 55% vs 45%).\n'
        '- Be transparent that you are interpreting the calibrated '
        'scores from the shared evidence rather than inspecting '
        'hidden internal model weights.';
  }

  Map<String, dynamic> buildRequestPayload({
    required DecisionOutcome outcome,
    QuestionOutcome? question,
    required List<GeminiChatMessage> messages,
    Uint8List? imageBytes,
  }) {
    final provider = activeProvider;
    final hasImage = imageBytes != null && imageBytes.isNotEmpty;
    final decisionContext = buildDecisionContext(
      outcome,
      question: question,
      hasImage: hasImage,
    );
    final systemText = _buildSystemInstructionText(provider);

    switch (provider) {
      case AiProvider.gemini:
        final contents = <Map<String, dynamic>>[];
        var attachedInitialContext = false;

        for (final message in messages) {
          final parts = <Map<String, dynamic>>[];

          if (!attachedInitialContext && message.role == GeminiChatRole.user) {
            attachedInitialContext = true;
            if (hasImage) {
              parts.add(<String, dynamic>{
                'inline_data': <String, dynamic>{
                  'mime_type': detectImageMimeType(imageBytes),
                  'data': base64Encode(imageBytes),
                },
              });
            }
            parts.add(<String, dynamic>{
              'text':
                  '$decisionContext\n\nUser question:\n${message.text.trim()}',
            });
          } else {
            parts.add(<String, dynamic>{
              'text': message.text.trim(),
            });
          }

          contents.add(<String, dynamic>{
            'role': message.role.apiRole,
            'parts': parts,
          });
        }

        return <String, dynamic>{
          'system_instruction': <String, dynamic>{
            'parts': <Map<String, dynamic>>[
              <String, dynamic>{'text': systemText},
            ],
          },
          'contents': contents,
        };

      case AiProvider.openai:
        final openAiMessages = <Map<String, dynamic>>[
          <String, dynamic>{'role': 'system', 'content': systemText},
        ];
        var attachedInitialContext = false;

        for (final message in messages) {
          final role =
              message.role == GeminiChatRole.user ? 'user' : 'assistant';
          if (!attachedInitialContext && message.role == GeminiChatRole.user) {
            attachedInitialContext = true;
            final combinedText =
                '$decisionContext\n\nUser question:\n${message.text.trim()}';
            if (hasImage) {
              final mime = detectImageMimeType(imageBytes);
              openAiMessages.add(<String, dynamic>{
                'role': role,
                'content': <Map<String, dynamic>>[
                  <String, dynamic>{'type': 'text', 'text': combinedText},
                  <String, dynamic>{
                    'type': 'image_url',
                    'image_url': <String, dynamic>{
                      'url': 'data:$mime;base64,${base64Encode(imageBytes)}',
                    },
                  },
                ],
              });
            } else {
              openAiMessages.add(<String, dynamic>{
                'role': role,
                'content': combinedText,
              });
            }
          } else {
            openAiMessages.add(<String, dynamic>{
              'role': role,
              'content': message.text.trim(),
            });
          }
        }

        return <String, dynamic>{
          'model': modelName,
          'messages': openAiMessages,
        };

      case AiProvider.anthropic:
        final anthropicMessages = <Map<String, dynamic>>[];
        var attachedInitialContext = false;

        for (final message in messages) {
          final role =
              message.role == GeminiChatRole.user ? 'user' : 'assistant';
          if (!attachedInitialContext && message.role == GeminiChatRole.user) {
            attachedInitialContext = true;
            final combinedText =
                '$decisionContext\n\nUser question:\n${message.text.trim()}';
            final blocks = <Map<String, dynamic>>[
              if (hasImage)
                <String, dynamic>{
                  'type': 'image',
                  'source': <String, dynamic>{
                    'type': 'base64',
                    'media_type': detectImageMimeType(imageBytes),
                    'data': base64Encode(imageBytes),
                  },
                },
              <String, dynamic>{'type': 'text', 'text': combinedText},
            ];
            anthropicMessages.add(<String, dynamic>{
              'role': role,
              'content': blocks,
            });
          } else {
            anthropicMessages.add(<String, dynamic>{
              'role': role,
              'content': message.text.trim(),
            });
          }
        }

        return <String, dynamic>{
          'model': modelName,
          'max_tokens': 1024,
          'system': systemText,
          'messages': anthropicMessages,
        };
    }
  }

  Future<String> sendMessage({
    required DecisionOutcome outcome,
    QuestionOutcome? question,
    required List<GeminiChatMessage> messages,
    Uint8List? imageBytes,
  }) async {
    final provider = activeProvider;
    final useBackendProxy = _shouldUseBackendProxy;
    final resolvedApiKey = useBackendProxy ? '' : _resolveApiKey();
    if (!useBackendProxy && resolvedApiKey.isEmpty) {
      final hint = provider == AiProvider.gemini
          ? 'Missing Gemini API key. Tap "Set API Key" to add your own key, or configure server keys in Supabase.'
          : 'Missing ${provider.displayLabel} API key for Chat Discussion ($modelName). Tap "Set API Key" to add it.';
      throw GeminiChatException(
        hint,
        isMissingApiKey: true,
      );
    }

    if (messages.isEmpty || messages.last.role != GeminiChatRole.user) {
      throw const GeminiChatException(
        'Please enter a message before starting the chat.',
      );
    }

    final payload = buildRequestPayload(
      outcome: outcome,
      question: question,
      messages: messages,
      imageBytes: imageBytes,
    );

    final Map<String, String> headers;
    switch (provider) {
      case AiProvider.gemini:
        headers = <String, String>{
          'Content-Type': 'application/json',
          'x-goog-api-key': resolvedApiKey,
        };
      case AiProvider.openai:
        headers = <String, String>{
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $resolvedApiKey',
        };
      case AiProvider.anthropic:
        headers = <String, String>{
          'Content-Type': 'application/json',
          'x-api-key': resolvedApiKey,
          'anthropic-version': '2023-06-01',
        };
    }

    http.Response response;
    try {
      if (useBackendProxy) {
        response = await _aiProxyService!.invoke(
          provider: provider,
          operation: AiProxyOperation.chat,
          model: modelName,
          payload: payload,
          timeout: timeout,
        );
      } else {
        response = await _httpClient
            .post(
              Uri.parse(endpointUrl),
              headers: headers,
              body: jsonEncode(payload),
            )
            .timeout(timeout);
      }
    } on SupabaseAiProxyException catch (e) {
      throw GeminiChatException(
        e.message,
        statusCode: e.statusCode,
        isTimeout: e.isTimeout,
      );
    } on TimeoutException {
      throw GeminiChatException(
        '${provider.shortLabel} took too long to respond. Please check your connection and try again.',
        isTimeout: true,
      );
    } catch (e) {
      throw GeminiChatException(
        'Could not reach ${provider.displayLabel}. Check your internet connection. ($e)',
      );
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      final serverMessage = _extractErrorMessage(response.body);
      throw GeminiChatException(
        serverMessage ??
            '${provider.displayLabel} API returned HTTP ${response.statusCode}.',
        statusCode: response.statusCode,
      );
    }

    Map<String, dynamic> decoded;
    try {
      decoded = jsonDecode(response.body) as Map<String, dynamic>;
    } catch (_) {
      throw GeminiChatException(
        'Received an invalid response format from ${provider.displayLabel}.',
      );
    }

    return _extractReplyText(decoded, provider: provider);
  }

  String _extractReplyText(
    Map<String, dynamic> decoded, {
    required AiProvider provider,
  }) {
    if (provider == AiProvider.openai) {
      final choices = decoded['choices'];
      if (choices is List && choices.isNotEmpty) {
        final msg = (choices.first as Map<String, dynamic>)['message'];
        if (msg is Map<String, dynamic> && msg['content'] is String) {
          final text = (msg['content'] as String).trim();
          if (text.isNotEmpty) return text;
        }
      }
      throw const GeminiChatException(
        'OpenAI returned an empty reply. Please try asking again.',
      );
    }

    if (provider == AiProvider.anthropic) {
      final content = decoded['content'];
      if (content is List) {
        final text = content
            .whereType<Map<String, dynamic>>()
            .where((b) => b['type'] == 'text' && b['text'] is String)
            .map((b) => b['text'] as String)
            .join('\n')
            .trim();
        if (text.isNotEmpty) return text;
      }
      throw const GeminiChatException(
        'Anthropic Claude returned an empty reply. Please try asking again.',
      );
    }

    final candidates = decoded['candidates'];
    if (candidates is! List || candidates.isEmpty) {
      final promptFeedback = decoded['promptFeedback'];
      if (promptFeedback is Map<String, dynamic>) {
        final blockReason = promptFeedback['blockReason'] as String?;
        if (blockReason != null && blockReason.isNotEmpty) {
          throw GeminiChatException(
            'Gemini could not answer this prompt (reason: $blockReason).',
          );
        }
      }
      throw const GeminiChatException(
        'Google Gemini did not return a response. Please try again.',
      );
    }

    final firstCandidate = candidates.first;
    if (firstCandidate is! Map<String, dynamic>) {
      throw const GeminiChatException(
        'Google Gemini returned an unexpected candidate format.',
      );
    }

    final content = firstCandidate['content'];
    if (content is Map<String, dynamic>) {
      final parts = content['parts'];
      if (parts is List) {
        final textSegments = <String>[];
        for (final part in parts) {
          if (part is Map<String, dynamic>) {
            // Skip internal reasoning/thought blocks if present.
            if (part['thought'] == true) continue;
            final text = part['text'];
            if (text is String && text.trim().isNotEmpty) {
              textSegments.add(text);
            }
          }
        }
        final combined = textSegments.join('\n').trim();
        if (combined.isNotEmpty) {
          return combined;
        }
      }
    }

    final finishReason = firstCandidate['finishReason'] as String?;
    if (finishReason != null &&
        finishReason.isNotEmpty &&
        finishReason != 'STOP') {
      throw GeminiChatException(
        'Gemini stopped early before generating a reply ($finishReason).',
      );
    }

    throw const GeminiChatException(
      'Google Gemini returned an empty reply. Please try asking again.',
    );
  }

  static String detectImageMimeType(Uint8List bytes) {
    if (bytes.length >= 4 &&
        bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47) {
      return 'image/png';
    }
    if (bytes.length >= 12 &&
        bytes[0] == 0x52 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46 &&
        bytes[3] == 0x46 &&
        bytes[8] == 0x57 &&
        bytes[9] == 0x45 &&
        bytes[10] == 0x42 &&
        bytes[11] == 0x50) {
      return 'image/webp';
    }
    return 'image/jpeg';
  }

  String? _extractErrorMessage(String body) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) {
        final error = decoded['error'];
        if (error is Map<String, dynamic> && error['message'] is String) {
          return error['message'] as String;
        }
        if (decoded['message'] is String) {
          return decoded['message'] as String;
        }
      }
    } catch (_) {
      // Ignore parse error and fall back to status code message.
    }
    return null;
  }
}
