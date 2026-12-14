import 'dart:convert';

enum MediaType {
  text,
  image,
  audio,
  video;

  bool get isAvailable => this == MediaType.text || this == MediaType.image;

  String get displayLabel {
    switch (this) {
      case MediaType.text:
        return 'Text';
      case MediaType.image:
        return 'Picture';
      case MediaType.audio:
        return 'Audio';
      case MediaType.video:
        return 'Video';
    }
  }

  String get storageKey => name;

  static MediaType fromStorageKey(String? value) {
    for (final item in MediaType.values) {
      if (item.name == value) {
        return item;
      }
    }
    return MediaType.text;
  }
}

enum QuestionType {
  trueFalse,
  multipleChoice,
  score;

  String get displayLabel {
    switch (this) {
      case QuestionType.trueFalse:
        return 'True / False';
      case QuestionType.multipleChoice:
        return 'Multiple Options';
      case QuestionType.score:
        return 'Score Scale';
    }
  }

  String get shortLabel {
    switch (this) {
      case QuestionType.trueFalse:
        return 'True / False';
      case QuestionType.multipleChoice:
        return 'Choice';
      case QuestionType.score:
        return 'Score';
    }
  }

  String get storageKey {
    switch (this) {
      case QuestionType.trueFalse:
        return 'true_false';
      case QuestionType.multipleChoice:
        return 'multiple_choice';
      case QuestionType.score:
        return 'score';
    }
  }

  static QuestionType fromStorageKey(String? value) {
    switch (value) {
      case 'true_false':
      case 'trueFalse':
      case 'noul':
        return QuestionType.trueFalse;
      case 'multiple_choice':
      case 'multipleChoice':
      case 'choice':
        return QuestionType.multipleChoice;
      case 'score':
        return QuestionType.score;
      default:
        return QuestionType.trueFalse;
    }
  }
}

class DecisionQuestion {
  final String id;
  final String title;
  final String prompt;
  final QuestionType questionType;
  final List<String> options;
  final Map<String, String>? optionCriteria;
  final String? rubric;

  DecisionQuestion({
    required this.id,
    required this.title,
    required this.prompt,
    required this.questionType,
    required List<String> options,
    Map<String, String>? optionCriteria,
    this.rubric,
  })  : options = questionType == QuestionType.trueFalse
            ? List<String>.unmodifiable(DecisionTemplate.trueFalseOptions)
            : List<String>.unmodifiable(
                options.map((e) => e.trim()).where((e) => e.isNotEmpty),
              ),
        optionCriteria = optionCriteria == null || optionCriteria.isEmpty
            ? null
            : Map<String, String>.unmodifiable(optionCriteria);

  List<String> get effectiveOptions => questionType == QuestionType.trueFalse
      ? DecisionTemplate.trueFalseOptions
      : options;

  bool get isValid {
    if (prompt.trim().isEmpty) return false;
    final opts = effectiveOptions;
    if (opts.length < DecisionTemplate.minOptions ||
        opts.length > DecisionTemplate.maxOptions) {
      return false;
    }
    return opts.every((o) => o.trim().isNotEmpty);
  }

  DecisionQuestion copyWith({
    String? id,
    String? title,
    String? prompt,
    QuestionType? questionType,
    List<String>? options,
    Map<String, String>? optionCriteria,
    bool clearOptionCriteria = false,
    String? rubric,
    bool clearRubric = false,
  }) {
    final nextType = questionType ?? this.questionType;
    return DecisionQuestion(
      id: id ?? this.id,
      title: title ?? this.title,
      prompt: prompt ?? this.prompt,
      questionType: nextType,
      options: nextType == QuestionType.trueFalse
          ? DecisionTemplate.trueFalseOptions
          : (options ?? this.options),
      optionCriteria:
          clearOptionCriteria ? null : (optionCriteria ?? this.optionCriteria),
      rubric: clearRubric ? null : (rubric ?? this.rubric),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'title': title,
      'prompt': prompt,
      'questionType': questionType.storageKey,
      'options': effectiveOptions,
      if (optionCriteria != null && optionCriteria!.isNotEmpty)
        'optionCriteria': optionCriteria,
      if (rubric != null && rubric!.trim().isNotEmpty) 'rubric': rubric,
    };
  }

  factory DecisionQuestion.fromJson(
    Map<dynamic, dynamic> raw, {
    int fallbackIndex = 0,
  }) {
    final json = Map<String, dynamic>.from(raw);
    final qType = QuestionType.fromStorageKey(json['questionType'] as String?);
    final rawOptions = (json['options'] as List<dynamic>? ?? const <dynamic>[])
        .map((e) => e.toString())
        .toList();
    final rawCriteria = json['optionCriteria'] as Map<dynamic, dynamic>?;
    final parsedCriteria = rawCriteria?.map(
      (key, value) => MapEntry(key.toString(), value.toString()),
    );

    final prompt = (json['prompt'] as String?) ?? '';
    final title = (json['title'] as String?)?.trim().isNotEmpty == true
        ? (json['title'] as String).trim()
        : 'Question ${fallbackIndex + 1}';

    return DecisionQuestion(
      id: (json['id'] as String?)?.trim().isNotEmpty == true
          ? (json['id'] as String).trim()
          : 'q_${fallbackIndex + 1}',
      title: title,
      prompt: prompt,
      questionType: qType,
      options: qType == QuestionType.trueFalse
          ? DecisionTemplate.trueFalseOptions
          : rawOptions,
      optionCriteria: parsedCriteria,
      rubric: (json['rubric'] as String?)?.trim().isEmpty == true
          ? null
          : json['rubric'] as String?,
    );
  }
}

class DecisionTemplate {
  static const int minOptions = 2;
  static const int maxOptions = 100;
  static const List<String> trueFalseOptions = <String>['Yes', 'No'];

  final String id;
  final String name;
  final String? description;
  final List<String> sampleImageAssets;
  final MediaType mediaType;
  final List<DecisionQuestion> questions;
  final DateTime createdAt;
  final DateTime updatedAt;

  DecisionTemplate({
    required this.id,
    required this.name,
    String? description,
    List<String> sampleImageAssets = const <String>[],
    required this.mediaType,
    List<DecisionQuestion>? questions,
    String? prompt,
    QuestionType? questionType,
    List<String>? options,
    String? rubric,
    DateTime? createdAt,
    DateTime? updatedAt,
  })  : description =
            description?.trim().isEmpty == true ? null : description?.trim(),
        sampleImageAssets = List<String>.unmodifiable(
          sampleImageAssets.map((e) => e.trim()).where((e) => e.isNotEmpty),
        ),
        questions = List<DecisionQuestion>.unmodifiable(
          (questions != null && questions.isNotEmpty)
              ? questions
              : <DecisionQuestion>[
                  DecisionQuestion(
                    id: 'decision',
                    title: name.trim().isNotEmpty ? name.trim() : 'Question 1',
                    prompt: prompt ?? '',
                    questionType: questionType ?? QuestionType.trueFalse,
                    options: options ?? trueFalseOptions,
                    rubric: rubric,
                  ),
                ],
        ),
        createdAt = createdAt ?? DateTime.now(),
        updatedAt = updatedAt ?? DateTime.now();

  /// Convenience getters pointing to the primary (first) question so
  /// single-question consumers remain concise and backwards-compatible.
  DecisionQuestion get primaryQuestion => questions.first;

  String get prompt => primaryQuestion.prompt;

  QuestionType get questionType => primaryQuestion.questionType;

  List<String> get options => primaryQuestion.options;

  List<String> get effectiveOptions => primaryQuestion.effectiveOptions;

  String? get rubric => primaryQuestion.rubric;

  bool get isMultiQuestion => questions.length > 1;

  bool get isValid {
    if (name.trim().isEmpty) return false;
    if (!mediaType.isAvailable) return false;
    if (questions.isEmpty) return false;
    return questions.every((q) => q.isValid);
  }

  DecisionTemplate copyWith({
    String? id,
    String? name,
    String? description,
    bool clearDescription = false,
    List<String>? sampleImageAssets,
    String? prompt,
    MediaType? mediaType,
    QuestionType? questionType,
    List<String>? options,
    String? rubric,
    bool clearRubric = false,
    List<DecisionQuestion>? questions,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    List<DecisionQuestion> nextQuestions;
    if (questions != null) {
      nextQuestions = questions;
    } else if (prompt != null ||
        questionType != null ||
        options != null ||
        rubric != null ||
        clearRubric) {
      nextQuestions = <DecisionQuestion>[
        primaryQuestion.copyWith(
          prompt: prompt,
          questionType: questionType,
          options: options,
          rubric: rubric,
          clearRubric: clearRubric,
        ),
        ...this.questions.skip(1),
      ];
    } else {
      nextQuestions = this.questions;
    }

    return DecisionTemplate(
      id: id ?? this.id,
      name: name ?? this.name,
      description:
          clearDescription ? null : (description ?? this.description),
      sampleImageAssets: sampleImageAssets ?? this.sampleImageAssets,
      mediaType: mediaType ?? this.mediaType,
      questions: nextQuestions,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'name': name,
      if (description != null && description!.trim().isNotEmpty)
        'description': description,
      if (sampleImageAssets.isNotEmpty) 'sampleImageAssets': sampleImageAssets,
      'mediaType': mediaType.storageKey,
      // Top-level legacy compatibility fields (mirrored from primary question)
      'prompt': prompt,
      'questionType': questionType.storageKey,
      'options': effectiveOptions,
      'rubric': rubric,
      // Full multi-question schema
      'questions': questions.map((q) => q.toJson()).toList(),
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
    };
  }

  factory DecisionTemplate.fromJson(Map<dynamic, dynamic> raw) {
    final json = Map<String, dynamic>.from(raw);
    final mediaType = MediaType.fromStorageKey(json['mediaType'] as String?);
    final name = (json['name'] as String?) ?? '';

    List<DecisionQuestion>? parsedQuestions;
    final rawQuestions = json['questions'];
    if (rawQuestions is List && rawQuestions.isNotEmpty) {
      parsedQuestions = <DecisionQuestion>[];
      for (var i = 0; i < rawQuestions.length; i++) {
        final item = rawQuestions[i];
        if (item is Map) {
          parsedQuestions.add(
            DecisionQuestion.fromJson(item, fallbackIndex: i),
          );
        }
      }
    }

    if (parsedQuestions == null || parsedQuestions.isEmpty) {
      final qType =
          QuestionType.fromStorageKey(json['questionType'] as String?);
      final rawOptions =
          (json['options'] as List<dynamic>? ?? const <dynamic>[])
              .map((e) => e.toString())
              .toList();
      parsedQuestions = <DecisionQuestion>[
        DecisionQuestion(
          id: 'decision',
          title: name.trim().isNotEmpty ? name.trim() : 'Question 1',
          prompt: (json['prompt'] as String?) ?? '',
          questionType: qType,
          options: qType == QuestionType.trueFalse
              ? trueFalseOptions
              : rawOptions,
          rubric: (json['rubric'] as String?)?.trim().isEmpty == true
              ? null
              : json['rubric'] as String?,
        ),
      ];
    }

    final rawSampleImages =
        (json['sampleImageAssets'] as List<dynamic>? ?? const <dynamic>[])
            .map((e) => e.toString())
            .toList();

    return DecisionTemplate(
      id: (json['id'] as String?) ?? '',
      name: name,
      description: (json['description'] as String?)?.trim().isEmpty == true
          ? null
          : json['description'] as String?,
      sampleImageAssets: rawSampleImages,
      mediaType: mediaType,
      questions: parsedQuestions,
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
          DateTime.now(),
      updatedAt: DateTime.tryParse(json['updatedAt'] as String? ?? '') ??
          DateTime.now(),
    );
  }

  String toRawJson() => jsonEncode(toJson());

  factory DecisionTemplate.fromRawJson(String source) {
    return DecisionTemplate.fromJson(
      jsonDecode(source) as Map<String, dynamic>,
    );
  }
}
