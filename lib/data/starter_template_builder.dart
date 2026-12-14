import 'dart:convert';

import '../models/decision_template.dart';

/// Shared helper for constructing preloaded multi-question [DecisionTemplate]
/// instances from canonical Gemini Decisions-style JSON definitions.
class StarterTemplateBuilder {
  StarterTemplateBuilder._();

  static const Set<String> _defaultLowercaseWords = <String>{
    'of',
    'or',
    'vs',
    'and',
    'the',
    'for',
    'with',
    'to',
    'in',
    'on',
    'a',
    'an',
    'is',
    'at',
    'by',
    'from',
    'as',
  };

  static DecisionTemplate fromRawJson({
    required String id,
    required String name,
    required String description,
    List<String> sampleImageAssets = const <String>[],
    required MediaType mediaType,
    required String rawJson,
    required DateTime timestamp,
    Map<String, String> questionTitleOverrides = const <String, String>{},
    Map<String, String> choiceLabelOverrides = const <String, String>{},
  }) {
    final decoded = jsonDecode(rawJson) as Map<String, dynamic>;
    final rawQuestions = decoded['questions'] as Map<String, dynamic>;
    final questions = <DecisionQuestion>[];

    for (final entry in rawQuestions.entries) {
      final qId = entry.key;
      final spec = entry.value as Map<String, dynamic>;
      final type = QuestionType.fromStorageKey(spec['type'] as String?);
      final instructions = (spec['instructions'] as String).trim();
      final title = questionTitleOverrides[qId] ?? toTitleCase(qId);

      switch (type) {
        case QuestionType.trueFalse:
          questions.add(
            DecisionQuestion(
              id: qId,
              title: title,
              prompt: instructions,
              questionType: QuestionType.trueFalse,
              options: DecisionTemplate.trueFalseOptions,
            ),
          );
        case QuestionType.multipleChoice:
          final criteriaMap = spec['criteria'] as Map<String, dynamic>;
          final options = <String>[];
          final optionCriteria = <String, String>{};
          for (final critEntry in criteriaMap.entries) {
            final label =
                choiceLabelOverrides[critEntry.key] ?? toTitleCase(critEntry.key);
            final desc = critEntry.value.toString().trim();
            options.add(label);
            if (desc.isNotEmpty) {
              optionCriteria[label] = desc;
            }
          }
          questions.add(
            DecisionQuestion(
              id: qId,
              title: title,
              prompt: instructions,
              questionType: QuestionType.multipleChoice,
              options: options,
              optionCriteria: optionCriteria,
            ),
          );
        case QuestionType.score:
          final criteriaList = (spec['criteria'] as List<dynamic>)
              .map((e) => e.toString().trim())
              .toList();
          questions.add(
            DecisionQuestion(
              id: qId,
              title: title,
              prompt: instructions,
              questionType: QuestionType.score,
              options: criteriaList,
            ),
          );
      }
    }

    return DecisionTemplate(
      id: id,
      name: name,
      description: description,
      sampleImageAssets: sampleImageAssets,
      mediaType: mediaType,
      questions: questions,
      createdAt: timestamp,
      updatedAt: timestamp,
    );
  }

  static String toTitleCase(String snakeKey) {
    if (snakeKey == 'not_applicable') return 'Not Applicable';
    final parts = snakeKey.split('_').where((part) => part.isNotEmpty).toList();
    if (parts.isEmpty) return snakeKey;
    final words = <String>[];
    for (var i = 0; i < parts.length; i++) {
      final word = parts[i];
      if (i > 0 && _defaultLowercaseWords.contains(word.toLowerCase())) {
        words.add(word.toLowerCase());
      } else {
        words.add(word[0].toUpperCase() + word.substring(1));
      }
    }
    return words.join(' ');
  }
}
