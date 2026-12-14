import 'dart:convert';

import '../models/decision_template.dart';

class TemplateJsonFormatException implements Exception {
  final String message;

  const TemplateJsonFormatException(this.message);

  @override
  String toString() => message;
}

class TemplateJsonCodec {
  static const String sampleSingleTemplateJson = '''{
  "name": "Quick Meal Pick",
  "prompt": "Which meal should I choose right now?",
  "mediaType": "text",
  "questionType": "multiple_choice",
  "options": [
    "Cook pasta at home",
    "Order sushi",
    "Make a quick salad",
    "Grab a sandwich"
  ],
  "rubric": "Low cost, under 20 minutes, balanced energy"
}''';

  static const String sampleGeminiDecisionsJson = '''{
  "model": "gemini-decision-1",
  "input": "Evaluate the uploaded portrait image.",
  "questions": {
    "has_face": {
      "type": "noul",
      "instructions": "Does the input contain a clearly visible human face?"
    },
    "expression": {
      "type": "choice",
      "instructions": "If a face is visible, choose the closest facial expression. Otherwise choose not_applicable.",
      "criteria": {
        "smiling": "Mouth is clearly upturned into a smile.",
        "neutral": "Expression is calm or unsmiling.",
        "not_applicable": "No human face is visible."
      }
    },
    "visibility_quality": {
      "type": "score",
      "instructions": "Rate how clearly the face is lit, unoccluded, and in focus.",
      "criteria": [
        "Poor or occluded",
        "Moderate clarity",
        "Sharp and well-lit"
      ]
    }
  }
}''';

  static String encodeTemplate(DecisionTemplate template) {
    if (!template.isMultiQuestion) {
      final q = template.primaryQuestion;
      final map = <String, dynamic>{
        'name': template.name,
        if (template.description != null &&
            template.description!.trim().isNotEmpty)
          'description': template.description!.trim(),
        'prompt': q.prompt,
        'mediaType': template.mediaType.storageKey,
        'questionType': q.questionType.storageKey,
        'options': q.effectiveOptions,
        if (q.rubric != null && q.rubric!.trim().isNotEmpty)
          'rubric': q.rubric!.trim(),
      };
      return const JsonEncoder.withIndent('  ').convert(map);
    }

    final questionsMap = <String, dynamic>{};
    for (var i = 0; i < template.questions.length; i++) {
      final q = template.questions[i];
      final key = q.id.trim().isNotEmpty ? q.id.trim() : 'question_${i + 1}';
      switch (q.questionType) {
        case QuestionType.trueFalse:
          questionsMap[key] = <String, dynamic>{
            'title': q.title,
            'type': 'noul',
            'instructions': q.prompt,
            if (q.rubric != null && q.rubric!.trim().isNotEmpty)
              'rubric': q.rubric!.trim(),
          };
        case QuestionType.multipleChoice:
          final criteriaMap = <String, String>{};
          for (final opt in q.effectiveOptions) {
            criteriaMap[opt] = q.optionCriteria?[opt] ?? opt;
          }
          questionsMap[key] = <String, dynamic>{
            'title': q.title,
            'type': 'choice',
            'instructions': q.prompt,
            if (q.optionCriteria != null && q.optionCriteria!.isNotEmpty)
              'criteria': criteriaMap
            else
              'options': q.effectiveOptions,
            if (q.rubric != null && q.rubric!.trim().isNotEmpty)
              'rubric': q.rubric!.trim(),
          };
        case QuestionType.score:
          questionsMap[key] = <String, dynamic>{
            'title': q.title,
            'type': 'score',
            'instructions': q.prompt,
            'criteria': q.effectiveOptions,
            if (q.rubric != null && q.rubric!.trim().isNotEmpty)
              'rubric': q.rubric!.trim(),
          };
      }
    }

    final map = <String, dynamic>{
      'name': template.name,
      if (template.description != null &&
          template.description!.trim().isNotEmpty)
        'description': template.description!.trim(),
      'mediaType': template.mediaType.storageKey,
      'model': 'gemini-decision-1',
      'questions': questionsMap,
    };
    return const JsonEncoder.withIndent('  ').convert(map);
  }

  /// Parses raw JSON text into one or more [DecisionTemplate] objects.
  ///
  /// Supported shapes:
  /// 1. Gemini Decisions API multi-question payload (`{"model": ..., "questions": {...}}`)
  ///    -> returns ONE multi-question [DecisionTemplate] containing all questions!
  /// 2. Template object with `"questions": [...]` or `"questions": {...}`
  ///    -> returns ONE multi-question [DecisionTemplate].
  /// 3. Single template object: `{"name": ..., "prompt": ..., "options": [...]}`
  /// 4. Array of templates `[{...}, {...}]` or wrapper `{"templates": [...]}`
  static List<DecisionTemplate> parseTemplates(String rawJson) {
    final trimmed = rawJson.trim();
    if (trimmed.isEmpty) {
      throw const TemplateJsonFormatException(
        'Paste JSON text or load a .json file first.',
      );
    }

    dynamic decoded;
    try {
      decoded = jsonDecode(trimmed);
    } on FormatException catch (e) {
      throw TemplateJsonFormatException('Invalid JSON syntax: ${e.message}');
    }

    final baseTimestamp = DateTime.now();

    if (decoded is List) {
      if (decoded.isEmpty) {
        throw const TemplateJsonFormatException(
          'The JSON array is empty. Include at least one template or question object.',
        );
      }
      return _parseTemplateList(decoded, baseTimestamp);
    }

    if (decoded is Map) {
      final root = Map<String, dynamic>.from(decoded);

      if (root['templates'] is List) {
        final list = root['templates'] as List<dynamic>;
        if (list.isEmpty) {
          throw const TemplateJsonFormatException(
            '"templates" array is empty.',
          );
        }
        return _parseTemplateList(
          list,
          baseTimestamp,
          defaultMediaType: _inferMediaTypeFromRoot(root),
        );
      }

      return <DecisionTemplate>[
        _parseTemplateObject(root, index: 0, baseTime: baseTimestamp),
      ];
    }

    throw const TemplateJsonFormatException(
      'JSON root must be an object {...} or an array of objects [...].',
    );
  }

  static List<DecisionTemplate> _parseTemplateList(
    List<dynamic> list,
    DateTime baseTimestamp, {
    MediaType? defaultMediaType,
  }) {
    final results = <DecisionTemplate>[];
    for (var i = 0; i < list.length; i++) {
      final item = list[i];
      if (item is! Map) {
        throw TemplateJsonFormatException(
          'Entry ${i + 1} must be a JSON object.',
        );
      }
      results.add(
        _parseTemplateObject(
          Map<String, dynamic>.from(item),
          index: i,
          baseTime: baseTimestamp,
          fallbackMediaType: defaultMediaType,
        ),
      );
    }
    return results;
  }

  static DecisionTemplate _parseTemplateObject(
    Map<String, dynamic> root, {
    required int index,
    required DateTime baseTime,
    MediaType? fallbackMediaType,
  }) {
    final mediaType = _inferMediaTypeFromRoot(
      root,
      fallback: fallbackMediaType ?? MediaType.text,
    );

    final rawQuestions = root['questions'];
    final parsedQuestions = <DecisionQuestion>[];

    if (rawQuestions is Map) {
      if (rawQuestions.isEmpty) {
        throw const TemplateJsonFormatException(
          '"questions" object is empty.',
        );
      }
      var qIndex = 0;
      for (final entry in rawQuestions.entries) {
        if (entry.value is! Map) {
          throw TemplateJsonFormatException(
            'Question "${entry.key}" must be a JSON object.',
          );
        }
        final qMap = Map<String, dynamic>.from(entry.value as Map);
        parsedQuestions.add(
          _parseQuestionObject(
            qMap,
            fallbackId: entry.key.toString(),
            fallbackTitle: _humanizeKey(entry.key.toString()),
            index: qIndex,
          ),
        );
        qIndex++;
      }
    } else if (rawQuestions is List) {
      if (rawQuestions.isEmpty) {
        throw const TemplateJsonFormatException(
          '"questions" array is empty.',
        );
      }
      for (var qIndex = 0; qIndex < rawQuestions.length; qIndex++) {
        final item = rawQuestions[qIndex];
        if (item is! Map) {
          throw TemplateJsonFormatException(
            'Question #${qIndex + 1} in "questions" must be a JSON object.',
          );
        }
        parsedQuestions.add(
          _parseQuestionObject(
            Map<String, dynamic>.from(item),
            fallbackId: 'q_${qIndex + 1}',
            fallbackTitle: 'Question ${qIndex + 1}',
            index: qIndex,
          ),
        );
      }
    } else {
      // Single-question template object
      parsedQuestions.add(
        _parseQuestionObject(
          root,
          fallbackId: 'decision',
          fallbackTitle: _firstNonEmptyString(root, const ['name', 'title']) ??
              'Question 1',
          index: 0,
        ),
      );
    }

    final explicitName = _firstNonEmptyString(root, const ['name', 'title']);
    final inputHint = root['input'] is String
        ? (root['input'] as String).trim()
        : null;
    final String templateName;
    if (explicitName != null) {
      templateName = explicitName;
    } else if (inputHint != null && inputHint.isNotEmpty) {
      final clean = inputHint.replaceAll(RegExp(r'[.\s]+$'), '');
      templateName = clean.length > 36 ? '${clean.substring(0, 33)}...' : clean;
    } else if (parsedQuestions.length > 1) {
      templateName = '${parsedQuestions.first.title} (+${parsedQuestions.length - 1})';
    } else {
      final firstPrompt = parsedQuestions.first.prompt;
      templateName = firstPrompt.length > 36
          ? '${firstPrompt.substring(0, 33)}...'
          : firstPrompt;
    }

    final description = _firstNonEmptyString(root, const ['description', 'subtitle']);
    final createdAt = baseTime.add(Duration(milliseconds: index));
    return DecisionTemplate(
      id: 'tpl_${createdAt.microsecondsSinceEpoch}_$index',
      name: templateName,
      description: description,
      mediaType: mediaType,
      questions: parsedQuestions,
      createdAt: createdAt,
      updatedAt: createdAt,
    );
  }

  static DecisionQuestion _parseQuestionObject(
    Map<String, dynamic> map, {
    required String fallbackId,
    required String fallbackTitle,
    required int index,
  }) {
    final prompt = _firstNonEmptyString(map, const [
      'prompt',
      'question',
      'instructions',
    ]);
    if (prompt == null) {
      throw TemplateJsonFormatException(
        'Question #${index + 1} ("$fallbackTitle") is missing a "prompt" (or "question" / "instructions") field.',
      );
    }

    final title = _firstNonEmptyString(map, const ['title', 'name']) ??
        fallbackTitle;
    final id = _firstNonEmptyString(map, const ['id', 'key']) ?? fallbackId;

    final parsedOptionsResult = _parseOptionsAndCriteria(map);
    final parsedOptions = parsedOptionsResult.options;

    final rawQuestionType = _firstNonEmptyString(
      map,
      const ['questionType', 'question_type', 'format', 'type'],
    );
    final questionType = _parseQuestionType(
      rawQuestionType,
      parsedOptions: parsedOptions,
    );

    List<String> finalOptions;
    if (questionType == QuestionType.trueFalse) {
      finalOptions = DecisionTemplate.trueFalseOptions;
    } else {
      finalOptions = parsedOptions;
      if (finalOptions.length < DecisionTemplate.minOptions ||
          finalOptions.length > DecisionTemplate.maxOptions) {
        throw TemplateJsonFormatException(
          'Question "$title" requires between ${DecisionTemplate.minOptions} and ${DecisionTemplate.maxOptions} options (found ${finalOptions.length}).',
        );
      }
      final uniqueLower = finalOptions.map((e) => e.toLowerCase()).toSet();
      if (uniqueLower.length != finalOptions.length) {
        throw TemplateJsonFormatException(
          'Question "$title" contains duplicate options. Each option must be unique.',
        );
      }
    }

    final explicitRubric = _firstNonEmptyString(map, const [
      'rubric',
      'priorityCriteria',
      'priority_criteria',
      'criteriaText',
      'notes',
    ]);

    return DecisionQuestion(
      id: id,
      title: title,
      prompt: prompt,
      questionType: questionType,
      options: finalOptions,
      optionCriteria: parsedOptionsResult.optionCriteria,
      rubric: explicitRubric ?? parsedOptionsResult.derivedRubric,
    );
  }

  static MediaType _inferMediaTypeFromRoot(
    Map<String, dynamic> root, {
    MediaType fallback = MediaType.text,
  }) {
    final explicit = _firstNonEmptyString(
      root,
      const ['mediaType', 'media_type', 'media'],
    );
    if (explicit != null) {
      return _parseMediaType(explicit);
    }

    final input = root['input'];
    if (input is List) {
      for (final block in input) {
        if (block is Map &&
            (block['type']?.toString().toLowerCase() == 'image')) {
          return MediaType.image;
        }
      }
    } else if (input is String) {
      final lower = input.toLowerCase();
      if (lower.contains('image') ||
          lower.contains('photo') ||
          lower.contains('picture') ||
          lower.contains('portrait')) {
        return MediaType.image;
      }
    }
    return fallback;
  }

  static MediaType _parseMediaType(String? raw) {
    if (raw == null || raw.trim().isEmpty) {
      return MediaType.text;
    }
    switch (raw.trim().toLowerCase()) {
      case 'text':
        return MediaType.text;
      case 'image':
      case 'picture':
      case 'photo':
        return MediaType.image;
      case 'audio':
      case 'video':
        throw TemplateJsonFormatException(
          '"$raw" media mode is not available in v1. Use "text" or "image".',
        );
      default:
        throw TemplateJsonFormatException(
          'Unsupported mediaType "$raw". Use "text" or "image".',
        );
    }
  }

  static QuestionType _parseQuestionType(
    String? raw, {
    required List<String> parsedOptions,
  }) {
    if (raw != null && raw.trim().isNotEmpty) {
      switch (raw.trim().toLowerCase()) {
        case 'true_false':
        case 'truefalse':
        case 'true/false':
        case 'boolean':
        case 'yes_no':
        case 'yesno':
        case 'noul':
          return QuestionType.trueFalse;
        case 'multiple_choice':
        case 'multiplechoice':
        case 'multiple_options':
        case 'multiple':
        case 'choice':
          return QuestionType.multipleChoice;
        case 'score':
        case 'score_scale':
        case 'rating':
          return QuestionType.score;
        default:
          throw TemplateJsonFormatException(
            'Unsupported questionType "$raw". Use "true_false", "multiple_choice", "score", "noul", or "choice".',
          );
      }
    }

    if (parsedOptions.isEmpty) {
      return QuestionType.trueFalse;
    }

    final lower = parsedOptions.map((e) => e.toLowerCase()).toList();
    if (lower.length == 2 &&
        ((lower[0] == 'yes' && lower[1] == 'no') ||
            (lower[0] == 'true' && lower[1] == 'false'))) {
      return QuestionType.trueFalse;
    }
    return QuestionType.multipleChoice;
  }

  static _ParsedOptions _parseOptionsAndCriteria(Map<String, dynamic> map) {
    final rawList = map['options'] ?? map['choices'];
    if (rawList is List) {
      return _ParsedOptions(
        options: rawList
            .map((e) => e.toString().trim())
            .where((e) => e.isNotEmpty)
            .toList(),
      );
    }

    final rawCriteria = map['criteria'] ?? map['legend'];
    if (rawCriteria is List) {
      return _ParsedOptions(
        options: rawCriteria
            .map((e) => e.toString().trim())
            .where((e) => e.isNotEmpty)
            .toList(),
      );
    }

    if (rawCriteria is Map) {
      final options = <String>[];
      final optionCriteria = <String, String>{};
      final rubricParts = <String>[];
      for (final entry in rawCriteria.entries) {
        final label = _humanizeKey(entry.key.toString());
        final description = entry.value?.toString().trim() ?? '';
        options.add(label);
        if (description.isNotEmpty) {
          optionCriteria[label] = description;
          rubricParts.add('$label: $description');
        }
      }
      return _ParsedOptions(
        options: options,
        optionCriteria: optionCriteria.isEmpty ? null : optionCriteria,
        derivedRubric: rubricParts.isEmpty ? null : rubricParts.join(' '),
      );
    }

    return const _ParsedOptions(options: <String>[]);
  }

  static String? _firstNonEmptyString(
    Map<String, dynamic> map,
    List<String> keys,
  ) {
    for (final key in keys) {
      final value = map[key];
      if (value is String && value.trim().isNotEmpty) {
        return value.trim();
      }
    }
    return null;
  }

  static String _humanizeKey(String raw) {
    final cleaned = raw.replaceAll(RegExp(r'[_-]+'), ' ').trim();
    if (cleaned.isEmpty) return raw;
    return cleaned[0].toUpperCase() + cleaned.substring(1);
  }
}

class _ParsedOptions {
  final List<String> options;
  final Map<String, String>? optionCriteria;
  final String? derivedRubric;

  const _ParsedOptions({
    required this.options,
    this.optionCriteria,
    this.derivedRubric,
  });
}
