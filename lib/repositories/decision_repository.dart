import '../data/starter_cat_overlord_template.dart';
import '../data/starter_chai_sommelier_template.dart';
import '../data/starter_coffee_barista_template.dart';
import '../data/starter_couple_chemistry_template.dart';
import '../data/starter_dog_rater_template.dart';
import '../data/starter_duo_face_off_template.dart';
import '../data/starter_extra_image_templates.dart';
import '../data/starter_face_analysis_template.dart';
import '../data/starter_female_gym_fitness_template.dart';
import '../data/starter_fit_check_template.dart';
import '../data/starter_male_gym_fitness_template.dart';
import '../data/starter_meal_critic_template.dart';
import '../data/starter_mom_or_dad_template.dart';
import '../data/starter_palm_reader_template.dart';
import '../data/starter_pizza_judge_template.dart';
import '../data/starter_signature_decoder_template.dart';
import '../data/starter_text_templates.dart';
import '../data/starter_writing_analyzer_template.dart';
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

  /// Legacy preloaded starter template IDs removed when transitioning to the
  /// curated image-based starter library.
  static const Set<String> legacyRemovedStarterIds = <String>{
    'starter_daily_priority',
    'starter_what_next',
    'starter_photo_choice',
    'starter_should_buy',
    'starter_weekend_plan',
    'starter_outfit_check',
  };

  static List<DecisionTemplate> buildStarterTemplates() {
    final now = DateTime.now();
    return <DecisionTemplate>[
      StarterFaceAnalysisTemplate.build(
        timestamp: now.subtract(const Duration(seconds: 150)),
      ),
      StarterDuoFaceOffTemplate.build(
        timestamp: now.subtract(const Duration(seconds: 145)),
      ),
      StarterMealCriticTemplate.build(
        timestamp: now.subtract(const Duration(seconds: 140)),
      ),
      StarterPizzaJudgeTemplate.build(
        timestamp: now.subtract(const Duration(seconds: 135)),
      ),
      StarterFitCheckTemplate.build(
        timestamp: now.subtract(const Duration(seconds: 130)),
      ),
      StarterSignatureDecoderTemplate.build(
        timestamp: now.subtract(const Duration(seconds: 125)),
      ),
      StarterCoupleChemistryTemplate.build(
        timestamp: now.subtract(const Duration(seconds: 120)),
      ),
      StarterDogRaterTemplate.build(
        timestamp: now.subtract(const Duration(seconds: 115)),
      ),
      StarterCatOverlordTemplate.build(
        timestamp: now.subtract(const Duration(seconds: 110)),
      ),
      StarterMaleGymFitnessTemplate.build(
        timestamp: now.subtract(const Duration(seconds: 105)),
      ),
      StarterFemaleGymFitnessTemplate.build(
        timestamp: now.subtract(const Duration(seconds: 100)),
      ),
      StarterChaiSommelierTemplate.build(
        timestamp: now.subtract(const Duration(seconds: 95)),
      ),
      StarterCoffeeBaristaTemplate.build(
        timestamp: now.subtract(const Duration(seconds: 90)),
      ),
      StarterPalmReaderTemplate.build(
        timestamp: now.subtract(const Duration(seconds: 85)),
      ),
      StarterMomOrDadTemplate.build(
        timestamp: now.subtract(const Duration(seconds: 82)),
      ),
      ...StarterExtraImageTemplates.buildAll(
        baseTimestamp: now.subtract(const Duration(seconds: 45)),
      ),
      StarterWritingAnalyzerTemplate.build(
        timestamp: now.subtract(const Duration(seconds: 42)),
      ),
      ...StarterTextTemplates.buildAll(baseTimestamp: now),
    ];
  }
}
