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

  static bool isStarterTemplateId(String id) => id.startsWith('starter_');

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
        createdAt: now.subtract(const Duration(minutes: 6)),
        updatedAt: now.subtract(const Duration(minutes: 6)),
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
        createdAt: now.subtract(const Duration(minutes: 5)),
        updatedAt: now.subtract(const Duration(minutes: 5)),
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
        createdAt: now.subtract(const Duration(minutes: 4)),
        updatedAt: now.subtract(const Duration(minutes: 4)),
      ),
      DecisionTemplate(
        id: 'starter_should_buy',
        name: 'Should I Buy This?',
        prompt: 'Is this purchase worth making right now?',
        mediaType: MediaType.text,
        questionType: QuestionType.trueFalse,
        options: DecisionTemplate.trueFalseOptions,
        rubric:
            'Weigh practical usefulness, budget impact, longevity, and impulse risk.',
        createdAt: now.subtract(const Duration(minutes: 3)),
        updatedAt: now.subtract(const Duration(minutes: 3)),
      ),
      DecisionTemplate(
        id: 'starter_weekend_plan',
        name: 'Weekend Plan Picker',
        prompt: 'Which weekend plan fits my energy and mood best?',
        mediaType: MediaType.text,
        questionType: QuestionType.multipleChoice,
        options: const <String>[
          'Outdoor walk or hike',
          'Catch up with friends',
          'Work on a personal project',
          'Movie marathon & rest',
          'Try a new cafe or spot',
        ],
        rubric: 'Balance recovery, enjoyment, weather, and available time.',
        createdAt: now.subtract(const Duration(minutes: 2)),
        updatedAt: now.subtract(const Duration(minutes: 2)),
      ),
      DecisionTemplate(
        id: 'starter_outfit_check',
        name: 'Outfit & Style Check',
        mediaType: MediaType.image,
        questions: <DecisionQuestion>[
          DecisionQuestion(
            id: 'occasion_fit',
            title: 'Occasion Fit',
            prompt: 'Does this outfit look well-suited for the stated occasion?',
            questionType: QuestionType.trueFalse,
            options: DecisionTemplate.trueFalseOptions,
          ),
          DecisionQuestion(
            id: 'overall_vibe',
            title: 'Overall Vibe',
            prompt: 'Which style vibe does this outfit give off most clearly?',
            questionType: QuestionType.multipleChoice,
            options: const <String>[
              'Sharp & polished',
              'Smart casual',
              'Relaxed & effortless',
              'Needs a quick tweak',
            ],
          ),
          DecisionQuestion(
            id: 'coordination_score',
            title: 'Color & Fit Score',
            prompt: 'Rate how cohesive the colors, proportions, and fit look.',
            questionType: QuestionType.score,
            options: const <String>[
              'Mismatched',
              'Good everyday look',
              'Standout & cohesive',
            ],
          ),
        ],
        createdAt: now.subtract(const Duration(minutes: 1)),
        updatedAt: now.subtract(const Duration(minutes: 1)),
      ),
    ];
  }
}
