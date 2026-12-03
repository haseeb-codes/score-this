import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../models/decision_outcome.dart';
import '../models/decision_template.dart';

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
  static const String _envApiKey = String.fromEnvironment('GEMINI_API_KEY');

  final String? _explicitApiKey;
  final String? Function()? _apiKeyProvider;
  final http.Client _httpClient;
  final Duration timeout;

  GeminiDecisionsService({
    String? apiKey,
    String? Function()? apiKeyProvider,
    http.Client? httpClient,
    this.timeout = const Duration(seconds: 25),
  })  : _explicitApiKey = apiKey?.trim(),
        _apiKeyProvider = apiKeyProvider,
        _httpClient = httpClient ?? http.Client();

  String _resolveApiKey() {
    if (_explicitApiKey != null) {
      return _explicitApiKey;
    }
    final provided = _apiKeyProvider?.call()?.trim();
    if (provided != null && provided.isNotEmpty) {
      return provided;
    }
    return _envApiKey.trim();
  }

  bool get hasEnvApiKey => _envApiKey.trim().isNotEmpty;

  bool get hasApiKey => _resolveApiKey().isNotEmpty;

  Future<DecisionOutcome> evaluate({
    required DecisionTemplate template,
    String? textInput,
    Uint8List? imageBytes,
  }) async {
    final resolvedApiKey = _resolveApiKey();
    if (resolvedApiKey.isEmpty) {
      throw const GeminiDecisionException(
        'Missing Gemini API key. Tap "Set API Key" to add your own key, or run with --dart-define=GEMINI_API_KEY=your_key.',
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
    );

    http.Response response;
    try {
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
      'model': modelName,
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
