import '../models/decision_outcome.dart';
import '../models/decision_template.dart';

enum StorageMode {
  local,
  firebase;

  String get badgeLabel =>
      this == StorageMode.local ? 'Local Storage' : 'Firebase Sync';

  String get storageKey => name;

  static StorageMode fromStorageKey(String? value) {
    if (value == StorageMode.firebase.name) {
      return StorageMode.firebase;
    }
    return StorageMode.local;
  }
}

abstract class DecisionRepository {
  String get storageLabel;

  Future<List<DecisionTemplate>> getTemplates();

  Future<void> saveTemplate(DecisionTemplate template);

  Future<void> deleteTemplate(String templateId);

  Future<List<DecisionOutcome>> getHistory({int limit = 50});

  Future<void> saveOutcome(DecisionOutcome outcome);

  Future<void> deleteOutcome(String outcomeId);

  Future<void> clearHistory();

  static List<DecisionTemplate> buildStarterTemplates() {
    final now = DateTime.now();
    return <DecisionTemplate>[
      DecisionTemplate(
        id: 'starter_daily_priority',
        name: 'Daily Priority Check',
        prompt: 'Should I do this task right now?',
        mediaType: MediaType.text,
        questionType: QuestionType.trueFalse,
        options: DecisionTemplate.trueFalseOptions,
        rubric: 'Prioritize urgent, high-impact tasks that fit current energy.',
        createdAt: now.subtract(const Duration(minutes: 3)),
        updatedAt: now.subtract(const Duration(minutes: 3)),
      ),
      DecisionTemplate(
        id: 'starter_what_next',
        name: 'What to Eat / Do Next',
        prompt: 'Pick the best option for right now',
        mediaType: MediaType.text,
        questionType: QuestionType.multipleChoice,
        options: const <String>[
          'Cook something quick',
          'Order delivery',
          'Take a short walk',
          'Rest & recharge',
        ],
        rubric: 'Low effort, practical right now, and matches mood and budget.',
        createdAt: now.subtract(const Duration(minutes: 2)),
        updatedAt: now.subtract(const Duration(minutes: 2)),
      ),
      DecisionTemplate(
        id: 'starter_photo_choice',
        name: 'Photo Choice Helper',
        prompt: 'Which option in this photo is the best fit?',
        mediaType: MediaType.image,
        questionType: QuestionType.multipleChoice,
        options: const <String>[
          'Option A (First / Left)',
          'Option B (Second / Middle)',
          'Option C (Third / Right)',
        ],
        rubric: 'Best overall quality, visual appeal, and practical fit.',
        createdAt: now.subtract(const Duration(minutes: 1)),
        updatedAt: now.subtract(const Duration(minutes: 1)),
      ),
    ];
  }
}
