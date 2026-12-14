import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../models/ai_model_config.dart';
import '../models/decision_outcome.dart';
import '../models/decision_template.dart';
import 'supabase_ai_proxy_service.dart';

class GeminiDecisionException implements Exception {
  final String message;
  final int? statusCode;
  final bool isTimeout;
  final bool isMissingApiKey;

  const GeminiDecisionException(
    this.message, {
    this.statusCode,
    this.isTimeout = false,
    this.isMissingApiKey = false,
  });

  @override
  String toString() => message;
}

class _EncodedQuestionMeta {
  final String apiKey;
  final DecisionQuestion question;
  final Map<String, String> choiceKeyToLabel;

  const _EncodedQuestionMeta({
    required this.apiKey,
    required this.question,
    required this.choiceKeyToLabel,
  });
}

class GeminiDecisionsService {
  static const String modelName = 'gemini-decision-1';
  static const String endpointUrl =
      'https://generativelanguage.googleapis.com/v1beta/decisions';
  static const String _openAiEndpointUrl =
      'https://api.openai.com/v1/chat/completions';
  static const String _anthropicEndpointUrl =
      'https://api.anthropic.com/v1/messages';
  static const String _envApiKey = String.fromEnvironment('GEMINI_API_KEY');

  final String? _explicitApiKey;
  final String? Function()? _apiKeyProvider;
  final AiProvider? _explicitProvider;
  final AiProvider Function()? _providerSelector;
  final String? _explicitModelName;
  final String? Function()? _modelNameProvider;
  final SupabaseAiProxyService? _aiProxyService;
  final http.Client _httpClient;
  final Duration timeout;

  GeminiDecisionsService({
    String? apiKey,
    String? Function()? apiKeyProvider,
    AiProvider? provider,
    AiProvider Function()? providerSelector,
    String? modelName,
    String? Function()? modelNameProvider,
    SupabaseAiProxyService? aiProxyService,
    http.Client? httpClient,
    this.timeout = const Duration(seconds: 25),
  })  : _explicitApiKey = apiKey?.trim(),
        _apiKeyProvider = apiKeyProvider,
        _explicitProvider = provider,
        _providerSelector = providerSelector,
        _explicitModelName = modelName?.trim(),
        _modelNameProvider = modelNameProvider,
        _aiProxyService = aiProxyService,
        _httpClient = httpClient ?? http.Client();

  AiProvider get activeProvider =>
      _explicitProvider ?? _providerSelector?.call() ?? AiProvider.gemini;

  String get activeModelName {
    if (_explicitModelName != null && _explicitModelName.isNotEmpty) {
      return _explicitModelName;
    }
    final provided = _modelNameProvider?.call()?.trim();
    if (provided != null && provided.isNotEmpty) {
      return provided;
    }
    return activeProvider.defaultDecisionModel;
  }

  bool get isUsingNativeDecisionsApi =>
      activeProvider == AiProvider.gemini &&
      activeModelName.startsWith('gemini-decision');

  String get activeEndpointUrl {
    if (isUsingNativeDecisionsApi) return endpointUrl;
    switch (activeProvider) {
      case AiProvider.gemini:
        return 'https://generativelanguage.googleapis.com/v1beta/models/$activeModelName:generateContent';
      case AiProvider.openai:
        return _openAiEndpointUrl;
      case AiProvider.anthropic:
        return _anthropicEndpointUrl;
    }
  }

  bool get hasBackendProxy => _aiProxyService?.isConfigured == true;

  /// Returns an explicitly injected or user-configured API key (highest
  /// priority, overriding the backend proxy).
  String _resolveUserOrExplicitApiKey() {
    if (_explicitApiKey != null) {
      return _explicitApiKey;
    }
    final provided = _apiKeyProvider?.call()?.trim();
    if (provided != null && provided.isNotEmpty) {
      return provided;
    }
    return '';
  }

  /// Whether this call should route through the Supabase `ai-proxy` Edge
  /// Function (no explicit/custom key set, and backend proxy is configured).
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

  Future<DecisionOutcome> evaluate({
    required DecisionTemplate template,
    String? textInput,
    Uint8List? imageBytes,
  }) async {
    final provider = activeProvider;
    final currentModel = activeModelName;
    final useBackendProxy = _shouldUseBackendProxy;
    final resolvedApiKey = useBackendProxy ? '' : _resolveApiKey();
    if (!useBackendProxy && resolvedApiKey.isEmpty) {
      final hint = provider == AiProvider.gemini
          ? 'Missing Gemini API key. Tap "Set API Key" to add your own key, or configure server keys in Supabase.'
          : 'Missing ${provider.displayLabel} API key for Decision ($currentModel). Tap "Set API Key" in Settings to add it.';
      throw GeminiDecisionException(
        hint,
        isMissingApiKey: true,
      );
    }

    if (!template.mediaType.isAvailable) {
      throw GeminiDecisionException(
        '${template.mediaType.displayLabel} mode is not available in v1.',
      );
    }

    final trimmedText = (textInput ?? '').trim();

    if (template.mediaType == MediaType.text && trimmedText.isEmpty) {
      throw const GeminiDecisionException(
        'Please enter some context before requesting a decision.',
      );
    }

    if (template.mediaType == MediaType.image &&
        (imageBytes == null || imageBytes.isEmpty)) {
      throw const GeminiDecisionException(
        'Please take or select a picture before requesting a decision.',
      );
    }

    final encodedMetas = <_EncodedQuestionMeta>[];
    final payload = _buildPayloadWithMeta(
      template: template,
      textInput: trimmedText,
      imageBytes: imageBytes,
      metasOut: encodedMetas,
      overrideModelName: currentModel,
    );

    if (!isUsingNativeDecisionsApi) {
      return _evaluateWithGenerativeModel(
        provider: provider,
        currentModel: currentModel,
        apiKey: resolvedApiKey,
        useBackendProxy: useBackendProxy,
        template: template,
        trimmedText: trimmedText,
        imageBytes: imageBytes,
        metas: encodedMetas,
      );
    }

    http.Response response;
    try {
      if (useBackendProxy) {
        response = await _aiProxyService!.invoke(
          provider: provider,
          operation: AiProxyOperation.decisions,
          model: currentModel,
          payload: payload,
          timeout: timeout,
        );
      } else {
        response = await _httpClient
            .post(
              Uri.parse(endpointUrl),
              headers: <String, String>{
                'Content-Type': 'application/json',
                'x-goog-api-key': resolvedApiKey,
              },
              body: jsonEncode(payload),
            )
            .timeout(timeout);
      }
    } on SupabaseAiProxyException catch (e) {
      throw GeminiDecisionException(
        e.message,
        statusCode: e.statusCode,
        isTimeout: e.isTimeout,
      );
    } on TimeoutException {
      throw const GeminiDecisionException(
        'The decision request timed out. Please check your connection and try again.',
        isTimeout: true,
      );
    } catch (e) {
      throw GeminiDecisionException(
        'Could not reach the Gemini Decisions API. Check your internet connection. ($e)',
      );
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      final serverMessage = _extractErrorMessage(response.body);
      throw GeminiDecisionException(
        serverMessage ??
            'Gemini Decisions API returned HTTP ${response.statusCode}.',
        statusCode: response.statusCode,
      );
    }

    Map<String, dynamic> decoded;
    try {
      decoded = jsonDecode(response.body) as Map<String, dynamic>;
    } catch (_) {
      throw const GeminiDecisionException(
        'Received an invalid response format from the Gemini Decisions API.',
      );
    }

    return _parseMultiResponse(
      decoded: decoded,
      template: template,
      metas: encodedMetas,
      inputSummary: _buildInputSummary(
        mediaType: template.mediaType,
        trimmedText: trimmedText,
      ),
      imageBase64: template.mediaType == MediaType.image &&
              imageBytes != null &&
              imageBytes.isNotEmpty
          ? base64Encode(imageBytes)
          : null,
    );
  }

  Future<DecisionOutcome> _evaluateWithGenerativeModel({
    required AiProvider provider,
    required String currentModel,
    required String apiKey,
    required bool useBackendProxy,
    required DecisionTemplate template,
    required String trimmedText,
    required Uint8List? imageBytes,
    required List<_EncodedQuestionMeta> metas,
  }) async {
    final scoringPrompt = _buildGenerativeScoringPrompt(
      template: template,
      trimmedText: trimmedText,
      metas: metas,
    );
    final hasImage = template.mediaType == MediaType.image &&
        imageBytes != null &&
        imageBytes.isNotEmpty;
    final mimeType = hasImage ? _detectImageMimeType(imageBytes) : null;
    final imageB64 = hasImage ? base64Encode(imageBytes) : null;

    final Uri uri;
    final Map<String, String> headers;
    final Map<String, dynamic> body;

    switch (provider) {
      case AiProvider.gemini:
        uri = Uri.parse(
          'https://generativelanguage.googleapis.com/v1beta/models/$currentModel:generateContent',
        );
        headers = <String, String>{
          'Content-Type': 'application/json',
          'x-goog-api-key': apiKey,
        };
        final parts = <Map<String, dynamic>>[
          if (hasImage)
            <String, dynamic>{
              'inline_data': <String, dynamic>{
                'mime_type': mimeType!,
                'data': imageB64!,
              },
            },
          <String, dynamic>{'text': scoringPrompt},
        ];
        body = <String, dynamic>{
          'contents': <Map<String, dynamic>>[
            <String, dynamic>{'role': 'user', 'parts': parts},
          ],
          'generationConfig': <String, dynamic>{
            'response_mime_type': 'application/json',
          },
        };
      case AiProvider.openai:
        uri = Uri.parse(_openAiEndpointUrl);
        headers = <String, String>{
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $apiKey',
        };
        final Object userContent;
        if (hasImage) {
          userContent = <Map<String, dynamic>>[
            <String, dynamic>{'type': 'text', 'text': scoringPrompt},
            <String, dynamic>{
              'type': 'image_url',
              'image_url': <String, dynamic>{
                'url': 'data:$mimeType;base64,$imageB64',
              },
            },
          ];
        } else {
          userContent = scoringPrompt;
        }
        body = <String, dynamic>{
          'model': currentModel,
          'response_format': <String, dynamic>{'type': 'json_object'},
          'messages': <Map<String, dynamic>>[
            <String, dynamic>{
              'role': 'system',
              'content':
                  'You are a calibrated decision-scoring assistant. Respond ONLY with valid JSON matching the requested schema.',
            },
            <String, dynamic>{
              'role': 'user',
              'content': userContent,
            },
          ],
        };
      case AiProvider.anthropic:
        uri = Uri.parse(_anthropicEndpointUrl);
        headers = <String, String>{
          'Content-Type': 'application/json',
          'x-api-key': apiKey,
          'anthropic-version': '2023-06-01',
        };
        final contentBlocks = <Map<String, dynamic>>[
          if (hasImage)
            <String, dynamic>{
              'type': 'image',
              'source': <String, dynamic>{
                'type': 'base64',
                'media_type': mimeType!,
                'data': imageB64!,
              },
            },
          <String, dynamic>{'type': 'text', 'text': scoringPrompt},
        ];
        body = <String, dynamic>{
          'model': currentModel,
          'max_tokens': 1024,
          'system':
              'You are a calibrated decision-scoring assistant. Respond ONLY with valid JSON matching the requested schema, with no extra prose.',
          'messages': <Map<String, dynamic>>[
            <String, dynamic>{
              'role': 'user',
              'content': contentBlocks,
            },
          ],
        };
    }

    http.Response response;
    try {
      if (useBackendProxy) {
        response = await _aiProxyService!.invoke(
          provider: provider,
          operation: AiProxyOperation.generateContent,
          model: currentModel,
          payload: body,
          timeout: timeout,
        );
      } else {
        response = await _httpClient
            .post(uri, headers: headers, body: jsonEncode(body))
            .timeout(timeout);
      }
    } on SupabaseAiProxyException catch (e) {
      throw GeminiDecisionException(
        e.message,
        statusCode: e.statusCode,
        isTimeout: e.isTimeout,
      );
    } on TimeoutException {
      throw GeminiDecisionException(
        'The decision request to ${provider.displayLabel} ($currentModel) timed out. Please try again.',
        isTimeout: true,
      );
    } catch (e) {
      throw GeminiDecisionException(
        'Could not reach ${provider.displayLabel} ($currentModel). Check your internet connection. ($e)',
      );
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      final serverMessage = _extractErrorMessage(response.body);
      throw GeminiDecisionException(
        serverMessage ??
            '${provider.displayLabel} returned HTTP ${response.statusCode}.',
        statusCode: response.statusCode,
      );
    }

    final rawText = _extractTextFromProviderResponse(provider, response.body);
    final decoded = _decodeJsonObjectFromText(rawText, provider: provider);

    return _parseMultiResponse(
      decoded: decoded,
      template: template,
      metas: metas,
      inputSummary: _buildInputSummary(
        mediaType: template.mediaType,
        trimmedText: trimmedText,
      ),
      imageBase64: hasImage ? imageB64 : null,
    );
  }

  String _buildGenerativeScoringPrompt({
    required DecisionTemplate template,
    required String trimmedText,
    required List<_EncodedQuestionMeta> metas,
  }) {
    final buffer = StringBuffer();
    buffer.writeln(
      'Evaluate the input for every question below and return ONLY a JSON object with a top-level "answers" map.',
    );
    if (trimmedText.isNotEmpty) {
      buffer.writeln();
      buffer.writeln('User input / note:');
      buffer.writeln(trimmedText);
    }
    buffer.writeln();
    buffer.writeln('Questions to score (use these exact keys inside "answers"):');
    for (final meta in metas) {
      final q = meta.question;
      buffer.writeln('- Key: "${meta.apiKey}"');
      buffer.writeln('  Prompt: ${q.prompt.trim()}');
      if (q.rubric != null && q.rubric!.trim().isNotEmpty) {
        buffer.writeln('  Priority criteria: ${q.rubric!.trim()}');
      }
      switch (q.questionType) {
        case QuestionType.trueFalse:
          buffer.writeln(
            '  Required JSON value: {"type": "noul", "noul": <number 0.0..1.0 probability of Yes>, "confidence": <number 0.0..1.0>}',
          );
        case QuestionType.multipleChoice:
          final keysList = meta.choiceKeyToLabel.entries
              .map((e) => '"${e.key}": "${e.value}"')
              .join(', ');
          buffer.writeln('  Options (key: label): {$keysList}');
          buffer.writeln(
            '  Required JSON value: {"type": "choice", "choice": "<best option key>", "probabilities": {<each option key>: <probability 0.0..1.0 summing to 1.0>}, "confidence": <number 0.0..1.0>}',
          );
        case QuestionType.score:
          final opts = q.effectiveOptions;
          final indexed = List<String>.generate(
            opts.length,
            (i) => '"${i + 1}": "${opts[i]}"',
          ).join(', ');
          buffer.writeln('  Scale levels (1..${opts.length}): {$indexed}');
          buffer.writeln(
            '  Required JSON value: {"type": "score", "score": <expected numeric score 1..${opts.length}>, "probabilities": {"1": <prob>, ..., "${opts.length}": <prob> (sum to 1.0)}, "confidence": <number 0.0..1.0>}',
          );
      }
    }
    buffer.writeln();
    buffer.write('Return strictly valid JSON only.');
    return buffer.toString();
  }

  String _extractTextFromProviderResponse(
    AiProvider provider,
    String responseBody,
  ) {
    Map<String, dynamic> decoded;
    try {
      decoded = jsonDecode(responseBody) as Map<String, dynamic>;
    } catch (_) {
      throw GeminiDecisionException(
        'Received an invalid response format from ${provider.displayLabel}.',
      );
    }

    switch (provider) {
      case AiProvider.gemini:
        final candidates = decoded['candidates'];
        if (candidates is List && candidates.isNotEmpty) {
          final content = (candidates.first as Map<String, dynamic>)['content'];
          if (content is Map<String, dynamic> && content['parts'] is List) {
            final parts = content['parts'] as List<dynamic>;
            final text = parts
                .whereType<Map<String, dynamic>>()
                .where((p) => p['thought'] != true && p['text'] is String)
                .map((p) => p['text'] as String)
                .join('\n')
                .trim();
            if (text.isNotEmpty) return text;
          }
        }
      case AiProvider.openai:
        final choices = decoded['choices'];
        if (choices is List && choices.isNotEmpty) {
          final msg = (choices.first as Map<String, dynamic>)['message'];
          if (msg is Map<String, dynamic> && msg['content'] is String) {
            final text = (msg['content'] as String).trim();
            if (text.isNotEmpty) return text;
          }
        }
      case AiProvider.anthropic:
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
    }

    throw GeminiDecisionException(
      '${provider.displayLabel} did not return any scoring output.',
    );
  }

  Map<String, dynamic> _decodeJsonObjectFromText(
    String rawText, {
    required AiProvider provider,
  }) {
    var candidate = rawText.trim();
    final fenceMatch =
        RegExp(r'```(?:json)?\s*([\s\S]*?)\s*```').firstMatch(candidate);
    if (fenceMatch != null) {
      candidate = fenceMatch.group(1)!.trim();
    }
    final firstBrace = candidate.indexOf('{');
    final lastBrace = candidate.lastIndexOf('}');
    if (firstBrace >= 0 && lastBrace > firstBrace) {
      candidate = candidate.substring(firstBrace, lastBrace + 1);
    }

    try {
      final parsed = jsonDecode(candidate);
      if (parsed is Map<String, dynamic>) {
        return parsed;
      }
    } catch (_) {
      // Fall through to error.
    }
    throw GeminiDecisionException(
      'Could not parse JSON decision probabilities from ${provider.displayLabel}.',
    );
  }

  Map<String, dynamic> buildRequestPayload({
    required DecisionTemplate template,
    required String textInput,
    Uint8List? imageBytes,
  }) {
    return _buildPayloadWithMeta(
      template: template,
      textInput: textInput,
      imageBytes: imageBytes,
      metasOut: <_EncodedQuestionMeta>[],
    );
  }

  Map<String, dynamic> _buildPayloadWithMeta({
    required DecisionTemplate template,
    required String textInput,
    Uint8List? imageBytes,
    required List<_EncodedQuestionMeta> metasOut,
    String? overrideModelName,
  }) {
    final Object inputPayload;
    if (template.mediaType == MediaType.image) {
      final bytes = imageBytes!;
      final mimeType = _detectImageMimeType(bytes);
      final blocks = <Map<String, dynamic>>[
        <String, dynamic>{
          'type': 'image',
          'data': base64Encode(bytes),
          'mime_type': mimeType,
        },
      ];
      if (textInput.isNotEmpty) {
        blocks.add(<String, dynamic>{
          'type': 'text',
          'text': textInput,
        });
      }
      inputPayload = blocks;
    } else {
      inputPayload = textInput;
    }

    final questionsMap = <String, dynamic>{};
    final usedKeys = <String>{};

    for (var i = 0; i < template.questions.length; i++) {
      final question = template.questions[i];
      final apiKey = _uniqueQuestionKey(
        rawId: question.id,
        fallbackIndex: i,
        singleQuestion: template.questions.length == 1,
        usedKeys: usedKeys,
      );
      usedKeys.add(apiKey);

      final instructionsBuffer = StringBuffer(question.prompt.trim());
      final rubric = question.rubric?.trim();
      if (rubric != null && rubric.isNotEmpty) {
        instructionsBuffer.write('\nPriority criteria: $rubric');
      }
      final instructions = instructionsBuffer.toString();

      final choiceKeyToLabel = <String, String>{};
      final Map<String, dynamic> questionSpec;

      switch (question.questionType) {
        case QuestionType.trueFalse:
          questionSpec = <String, dynamic>{
            'type': 'noul',
            'instructions': instructions,
          };
        case QuestionType.multipleChoice:
          final criteria = <String, String>{};
          final options = question.effectiveOptions;
          for (var j = 0; j < options.length; j++) {
            final label = options[j];
            final optKey = _makeCriteriaKey(j, label);
            choiceKeyToLabel[optKey] = label;
            final customDesc = question.optionCriteria?[label]?.trim();
            criteria[optKey] = (customDesc != null && customDesc.isNotEmpty)
                ? customDesc
                : 'Select "$label" if it is the best choice for this situation.';
          }
          questionSpec = <String, dynamic>{
            'type': 'choice',
            'instructions': instructions,
            'criteria': criteria,
          };
        case QuestionType.score:
          questionSpec = <String, dynamic>{
            'type': 'score',
            'instructions': instructions,
            'criteria': question.effectiveOptions,
          };
      }

      questionsMap[apiKey] = questionSpec;
      metasOut.add(
        _EncodedQuestionMeta(
          apiKey: apiKey,
          question: question,
          choiceKeyToLabel: choiceKeyToLabel,
        ),
      );
    }

    return <String, dynamic>{
      'model': overrideModelName ?? activeModelName,
      'input': inputPayload,
      'questions': questionsMap,
    };
  }

  DecisionOutcome _parseMultiResponse({
    required Map<String, dynamic> decoded,
    required DecisionTemplate template,
    required List<_EncodedQuestionMeta> metas,
    String? inputSummary,
    String? imageBase64,
  }) {
    final answers = decoded['answers'];
    if (answers is! Map<String, dynamic> || answers.isEmpty) {
      throw const GeminiDecisionException(
        'Gemini Decisions API response did not include any decision answers.',
      );
    }

    final questionOutcomes = <QuestionOutcome>[];
    for (final meta in metas) {
      final rawAnswer = answers[meta.apiKey];
      if (rawAnswer is! Map<String, dynamic>) {
        throw GeminiDecisionException(
          'Gemini Decisions API response is missing an answer for "${meta.question.title}".',
        );
      }

      questionOutcomes.add(
        _parseSingleQuestionAnswer(
          answer: rawAnswer,
          meta: meta,
        ),
      );
    }

    return DecisionOutcome(
      id: 'dec_${DateTime.now().microsecondsSinceEpoch}',
      templateId: template.id,
      templateName: template.name,
      mediaType: template.mediaType,
      inputSummary: inputSummary,
      imageBase64: imageBase64,
      questionOutcomes: questionOutcomes,
    );
  }

  QuestionOutcome _parseSingleQuestionAnswer({
    required Map<String, dynamic> answer,
    required _EncodedQuestionMeta meta,
  }) {
    final question = meta.question;
    final confidence =
        (answer['confidence'] as num?)?.toDouble().clamp(0.0, 1.0);

    if (question.questionType == QuestionType.trueFalse) {
      final rawNoul = answer['noul'];
      if (rawNoul is! num) {
        throw GeminiDecisionException(
          'Gemini Decisions API response is missing the calibrated True/False probability for "${question.title}".',
        );
      }
      final yesProb = rawNoul.toDouble().clamp(0.0, 1.0);
      final noProb = (1.0 - yesProb).clamp(0.0, 1.0);
      final winningChoice = yesProb >= noProb ? 'Yes' : 'No';
      final winningProb = yesProb >= noProb ? yesProb : noProb;

      return QuestionOutcome(
        questionId: question.id,
        questionTitle: question.title,
        prompt: question.prompt,
        questionType: question.questionType,
        probabilities: <String, double>{
          'Yes': yesProb,
          'No': noProb,
        },
        winningChoice: winningChoice,
        winningProbability: winningProb,
        confidence: confidence,
      );
    }

    final rawProbs = answer['probabilities'];
    if (rawProbs is! Map<String, dynamic> || rawProbs.isEmpty) {
      throw GeminiDecisionException(
        'Gemini Decisions API response is missing option probabilities for "${question.title}".',
      );
    }

    final options = question.effectiveOptions;
    final mappedProbs = <String, double>{
      for (final opt in options) opt: 0.0,
    };

    if (question.questionType == QuestionType.score) {
      final numericKeys = rawProbs.keys
          .map((k) => int.tryParse(k.trim()))
          .whereType<int>()
          .toList();
      final isOneBased = numericKeys.length == rawProbs.length &&
          numericKeys.isNotEmpty &&
          numericKeys.every((n) => n >= 1 && n <= options.length);
      final isZeroBased = numericKeys.length == rawProbs.length &&
          numericKeys.isNotEmpty &&
          numericKeys.every((n) => n >= 0 && n < options.length);

      for (final entry in rawProbs.entries) {
        final prob = (entry.value as num?)?.toDouble().clamp(0.0, 1.0) ?? 0.0;
        final rawKey = entry.key.trim();
        if (mappedProbs.containsKey(rawKey)) {
          mappedProbs[rawKey] = prob;
        } else {
          final parsedInt = int.tryParse(rawKey);
          if (parsedInt != null && isOneBased) {
            mappedProbs[options[parsedInt - 1]] = prob;
          } else if (parsedInt != null && isZeroBased) {
            mappedProbs[options[parsedInt]] = prob;
          } else {
            mappedProbs[rawKey] = prob;
          }
        }
      }

      final sorted = mappedProbs.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value));
      final expectedScore = (answer['score'] as num?)?.toDouble();

      return QuestionOutcome(
        questionId: question.id,
        questionTitle: question.title,
        prompt: question.prompt,
        questionType: question.questionType,
        probabilities: mappedProbs,
        winningChoice: sorted.first.key,
        winningProbability: sorted.first.value,
        score: expectedScore,
        confidence: confidence,
      );
    }

    // Multiple Choice (`choice`)
    for (final entry in rawProbs.entries) {
      final prob = (entry.value as num?)?.toDouble().clamp(0.0, 1.0) ?? 0.0;
      final label = meta.choiceKeyToLabel[entry.key] ?? entry.key;
      mappedProbs[label] = prob;
    }

    final sortedEntries = mappedProbs.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    final rawChoiceKey = answer['choice'] as String?;
    String winningChoice = sortedEntries.first.key;
    double winningProb = sortedEntries.first.value;

    if (rawChoiceKey != null) {
      final mappedChoice =
          meta.choiceKeyToLabel[rawChoiceKey] ?? rawChoiceKey;
      final matchedProb = mappedProbs[mappedChoice];
      if (matchedProb != null && matchedProb >= winningProb - 1e-6) {
        winningChoice = mappedChoice;
        winningProb = matchedProb;
      }
    }

    return QuestionOutcome(
      questionId: question.id,
      questionTitle: question.title,
      prompt: question.prompt,
      questionType: question.questionType,
      probabilities: mappedProbs,
      winningChoice: winningChoice,
      winningProbability: winningProb,
      confidence: confidence,
    );
  }

  String _uniqueQuestionKey({
    required String rawId,
    required int fallbackIndex,
    required bool singleQuestion,
    required Set<String> usedKeys,
  }) {
    if (singleQuestion && rawId == 'decision') {
      return 'decision';
    }
    var candidate = rawId
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9_]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    if (candidate.isEmpty) {
      candidate = singleQuestion ? 'decision' : 'q_${fallbackIndex + 1}';
    }
    if (!usedKeys.contains(candidate)) {
      return candidate;
    }
    var suffix = 2;
    while (usedKeys.contains('${candidate}_$suffix')) {
      suffix++;
    }
    return '${candidate}_$suffix';
  }

  String _detectImageMimeType(Uint8List bytes) {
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

  String _makeCriteriaKey(int index, String label) {
    final slug = label
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    final trimmedSlug = slug.length > 24 ? slug.substring(0, 24) : slug;
    return trimmedSlug.isEmpty
        ? 'opt_${index + 1}'
        : 'opt_${index + 1}_$trimmedSlug';
  }

  String? _buildInputSummary({
    required MediaType mediaType,
    required String trimmedText,
  }) {
    if (mediaType == MediaType.image) {
      if (trimmedText.isEmpty) return 'Photo attached';
      return trimmedText.length > 120
          ? 'Photo + "${trimmedText.substring(0, 117)}..."'
          : 'Photo + "$trimmedText"';
    }
    if (trimmedText.isEmpty) return null;
    return trimmedText.length > 140
        ? '${trimmedText.substring(0, 137)}...'
        : trimmedText;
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
