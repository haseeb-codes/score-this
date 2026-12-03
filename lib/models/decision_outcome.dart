import 'dart:convert';
import 'dart:typed_data';

import 'decision_template.dart';

class OptionScore {
  final String option;
  final double probability;

  const OptionScore({
    required this.option,
    required this.probability,
  });

  int get percentage => (probability.clamp(0.0, 1.0) * 100).round();

  Map<String, dynamic> toJson() => <String, dynamic>{
        'option': option,
        'probability': probability,
      };

  factory OptionScore.fromJson(Map<dynamic, dynamic> raw) {
    final json = Map<String, dynamic>.from(raw);
    return OptionScore(
      option: (json['option'] as String?) ?? '',
      probability: ((json['probability'] as num?)?.toDouble() ?? 0.0)
          .clamp(0.0, 1.0),
    );
  }
}

class QuestionOutcome {
  final String questionId;
  final String questionTitle;
  final String prompt;
  final QuestionType questionType;
  final Map<String, double> probabilities;
  final String winningChoice;
  final double winningProbability;
  final double? score;
  final double? confidence;

  QuestionOutcome({
    required this.questionId,
    required this.questionTitle,
    required this.prompt,
    required this.questionType,
    required Map<String, double> probabilities,
    required this.winningChoice,
    required this.winningProbability,
    this.score,
    this.confidence,
  }) : probabilities = Map<String, double>.unmodifiable(
          probabilities.map(
            (key, value) => MapEntry(key, value.clamp(0.0, 1.0)),
          ),
        );

  List<OptionScore> get rankedOptions {
    final list = probabilities.entries
        .map((e) => OptionScore(option: e.key, probability: e.value))
        .toList();
    list.sort((a, b) => b.probability.compareTo(a.probability));
    return list;
  }

  int get winningPercentage =>
      (winningProbability.clamp(0.0, 1.0) * 100).round();

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'questionId': questionId,
      'questionTitle': questionTitle,
      'prompt': prompt,
      'questionType': questionType.storageKey,
      'probabilities': probabilities,
      'winningChoice': winningChoice,
      'winningProbability': winningProbability,
      if (score != null) 'score': score,
      if (confidence != null) 'confidence': confidence,
    };
  }

  factory QuestionOutcome.fromJson(Map<dynamic, dynamic> raw) {
    final json = Map<String, dynamic>.from(raw);
    final rawProbs = json['probabilities'] as Map<dynamic, dynamic>? ?? {};
    final parsedProbs = <String, double>{};
    for (final entry in rawProbs.entries) {
      parsedProbs[entry.key.toString()] =
          ((entry.value as num?)?.toDouble() ?? 0.0).clamp(0.0, 1.0);
    }

    String winningChoice = (json['winningChoice'] as String?) ?? '';
    double winningProbability =
        ((json['winningProbability'] as num?)?.toDouble() ?? 0.0)
            .clamp(0.0, 1.0);

    if (winningChoice.isEmpty && parsedProbs.isNotEmpty) {
      final top = parsedProbs.entries.reduce(
        (a, b) => a.value >= b.value ? a : b,
      );
      winningChoice = top.key;
      winningProbability = top.value;
    }

    return QuestionOutcome(
      questionId: (json['questionId'] as String?) ?? 'decision',
      questionTitle: (json['questionTitle'] as String?) ?? 'Question',
      prompt: (json['prompt'] as String?) ?? '',
      questionType:
          QuestionType.fromStorageKey(json['questionType'] as String?),
      probabilities: parsedProbs,
      winningChoice: winningChoice,
      winningProbability: winningProbability,
      score: (json['score'] as num?)?.toDouble(),
      confidence: (json['confidence'] as num?)?.toDouble().clamp(0.0, 1.0),
    );
  }
}

class DecisionOutcome {
  final String id;
  final String templateId;
  final String templateName;
  final MediaType mediaType;
  final String? inputSummary;
  final String? imageBase64;
  final List<QuestionOutcome> questionOutcomes;
  final DateTime timestamp;

  late final Uint8List? imageBytes = _decodeImageBytes(imageBase64);

  DecisionOutcome({
    required this.id,
    required this.templateId,
    required this.templateName,
    required this.mediaType,
    List<QuestionOutcome>? questionOutcomes,
    String? prompt,
    QuestionType? questionType,
    Map<String, double>? probabilities,
    String? winningChoice,
    double? winningProbability,
    double? confidence,
    this.inputSummary,
    String? imageBase64,
    DateTime? timestamp,
  })  : imageBase64 = (imageBase64 != null && imageBase64.trim().isNotEmpty)
            ? imageBase64.trim()
            : null,
        questionOutcomes = List<QuestionOutcome>.unmodifiable(
          (questionOutcomes != null && questionOutcomes.isNotEmpty)
              ? questionOutcomes
              : <QuestionOutcome>[
                  QuestionOutcome(
                    questionId: 'decision',
                    questionTitle: templateName,
                    prompt: prompt ?? '',
                    questionType: questionType ?? QuestionType.trueFalse,
                    probabilities: probabilities ?? const <String, double>{},
                    winningChoice: winningChoice ?? '',
                    winningProbability: winningProbability ?? 0.0,
                    confidence: confidence,
                  ),
                ],
        ),
        timestamp = timestamp ?? DateTime.now();

  static Uint8List? _decodeImageBytes(String? encoded) {
    if (encoded == null || encoded.isEmpty) return null;
    try {
      final bytes = base64Decode(encoded);
      return bytes.isEmpty ? null : bytes;
    } catch (_) {
      return null;
    }
  }

  bool get hasImage => imageBytes != null && imageBytes!.isNotEmpty;

  DecisionOutcome copyWith({
    String? imageBase64,
    bool clearImage = false,
  }) {
    return DecisionOutcome(
      id: id,
      templateId: templateId,
      templateName: templateName,
      mediaType: mediaType,
      inputSummary: inputSummary,
      imageBase64: clearImage ? null : (imageBase64 ?? this.imageBase64),
      questionOutcomes: questionOutcomes,
      timestamp: timestamp,
    );
  }

  QuestionOutcome get primaryOutcome => questionOutcomes.first;

  bool get isMultiQuestion => questionOutcomes.length > 1;

  String get prompt => primaryOutcome.prompt;

  QuestionType get questionType => primaryOutcome.questionType;

  Map<String, double> get probabilities => primaryOutcome.probabilities;

  String get winningChoice => primaryOutcome.winningChoice;

  double get winningProbability => primaryOutcome.winningProbability;

  double? get confidence => primaryOutcome.confidence;

  List<OptionScore> get rankedOptions => primaryOutcome.rankedOptions;

  int get winningPercentage => primaryOutcome.winningPercentage;

  String get headlineSummary {
    if (!isMultiQuestion) {
      return winningChoice;
    }
    return questionOutcomes
        .map((q) => '${q.questionTitle}: ${q.winningChoice}')
        .join(' • ');
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'templateId': templateId,
      'templateName': templateName,
      'mediaType': mediaType.storageKey,
      'inputSummary': inputSummary,
      if (imageBase64 != null && imageBase64!.isNotEmpty)
        'imageBase64': imageBase64,
      // Legacy top-level compatibility fields mirrored from primary outcome
      'prompt': prompt,
      'questionType': questionType.storageKey,
      'probabilities': probabilities,
      'winningChoice': winningChoice,
      'winningProbability': winningProbability,
      'confidence': confidence,
      // Full multi-question outcomes
      'questionOutcomes': questionOutcomes.map((q) => q.toJson()).toList(),
      'timestamp': timestamp.toIso8601String(),
    };
  }

  factory DecisionOutcome.fromJson(Map<dynamic, dynamic> raw) {
    final json = Map<String, dynamic>.from(raw);

    List<QuestionOutcome>? parsedOutcomes;
    final rawList = json['questionOutcomes'];
    if (rawList is List && rawList.isNotEmpty) {
      parsedOutcomes = <QuestionOutcome>[];
      for (final item in rawList) {
        if (item is Map) {
          parsedOutcomes.add(QuestionOutcome.fromJson(item));
        }
      }
    }

    if (parsedOutcomes == null || parsedOutcomes.isEmpty) {
      final rawProbs = json['probabilities'] as Map<dynamic, dynamic>? ?? {};
      final parsedProbs = <String, double>{};
      for (final entry in rawProbs.entries) {
        parsedProbs[entry.key.toString()] =
            ((entry.value as num?)?.toDouble() ?? 0.0).clamp(0.0, 1.0);
      }

      String winningChoice = (json['winningChoice'] as String?) ?? '';
      double winningProbability =
          ((json['winningProbability'] as num?)?.toDouble() ?? 0.0)
              .clamp(0.0, 1.0);

      if (winningChoice.isEmpty && parsedProbs.isNotEmpty) {
        final top = parsedProbs.entries.reduce(
          (a, b) => a.value >= b.value ? a : b,
        );
        winningChoice = top.key;
        winningProbability = top.value;
      }

      parsedOutcomes = <QuestionOutcome>[
        QuestionOutcome(
          questionId: 'decision',
          questionTitle: (json['templateName'] as String?) ?? 'Question',
          prompt: (json['prompt'] as String?) ?? '',
          questionType:
              QuestionType.fromStorageKey(json['questionType'] as String?),
          probabilities: parsedProbs,
          winningChoice: winningChoice,
          winningProbability: winningProbability,
          confidence:
              (json['confidence'] as num?)?.toDouble().clamp(0.0, 1.0),
        ),
      ];
    }

    return DecisionOutcome(
      id: (json['id'] as String?) ?? '',
      templateId: (json['templateId'] as String?) ?? '',
      templateName: (json['templateName'] as String?) ?? '',
      mediaType: MediaType.fromStorageKey(json['mediaType'] as String?),
      inputSummary: json['inputSummary'] as String?,
      imageBase64: json['imageBase64'] as String?,
      questionOutcomes: parsedOutcomes,
      timestamp: DateTime.tryParse(json['timestamp'] as String? ?? '') ??
          DateTime.now(),
    );
  }

  String toRawJson() => jsonEncode(toJson());

  factory DecisionOutcome.fromRawJson(String source) {
    return DecisionOutcome.fromJson(
      jsonDecode(source) as Map<String, dynamic>,
    );
  }
}
