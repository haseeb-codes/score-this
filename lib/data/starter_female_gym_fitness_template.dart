import 'dart:convert';

import '../models/decision_template.dart';

/// Default preloaded template for female fitness & activewear progress photos
/// (12 mixed noul / score / choice questions covering athletic tone, posture,
/// activewear fit, vitality, body-fat bracket, workout vibe, and persona).
class StarterFemaleGymFitnessTemplate {
  StarterFemaleGymFitnessTemplate._();

  static const String templateId = 'starter_female_gym_fitness';
  static const String templateName = 'Fitness Tone & Activewear Check (Women)';
  static const String templateDescription =
      'Upload a gym mirror selfie or studio check-in — scores athletic tone, Pilates-grade posture, activewear fit, post-workout glow, workout vibe, and your gym-girl persona.';

  static const Map<String, String> _questionTitleOverrides = <String, String>{
    'gym_or_studio_setting': 'Gym or Studio Setting',
    'athletic_tone_and_definition': 'Athletic Tone & Definition',
    'posture_and_alignment_score': 'Posture & Alignment Score',
    'activewear_style_and_fit': 'Activewear Style & Fit',
    'energy_and_vitality_score': 'Energy & Vitality Score',
  };

  static const Map<String, String> _choiceLabelOverrides = <String, String>{
    'not_applicable': 'Not Applicable',
    'pilates_yoga_sculpted': 'Pilates / Yoga Sculpted',
    'strength_and_glute_lifter': 'Strength & Glute Lifter',
    'runner_endurance_athlete': 'Runner / Endurance Athlete',
    'balanced_wellness_all_rounder': 'Balanced Wellness All-Rounder',
    'early_journey_transformer': 'Early-Journey Transformer',
    'under_16_percent_stage_lean': 'Under 16% (Stage Lean)',
    '16_to_20_percent_athletic': '16–20% (Athletic)',
    '21_to_25_percent_fit': '21–25% (Fit)',
    '26_to_31_percent_average_soft': '26–31% (Average / Soft)',
    'over_31_percent_fuller_build': 'Over 31% (Fuller Build)',
    'sculpted_shoulders_and_arms': 'Sculpted Shoulders & Arms',
    'core_and_waist_definition': 'Core & Waist Definition',
    'posture_and_grace': 'Posture & Grace',
    'balanced_all_around': 'Balanced All-Around',
    'reformer_pilates_or_hot_yoga': 'Reformer Pilates or Hot Yoga',
    'treadmill_run_or_hiit': 'Treadmill Run or HIIT',
    'upper_body_and_abs': 'Upper Body & Abs',
    'rest_day_athleisure_coffee_run': 'Rest-Day Athleisure / Coffee Run',
    'no_nonsense_heavy_lifter': 'No-Nonsense Heavy Lifter',
    'pilates_princess_wellness_guru': 'Pilates Princess / Wellness Guru',
  };

  static const Set<String> _lowercaseWords = <String>{
    'of',
    'or',
    'vs',
    'and',
    'the',
    'for',
    'with',
    'to',
  };

  static const String rawJson = r'''
{
  "questions": {
    "has_female_physique": {
      "type": "noul",
      "instructions": "Does the image clearly show a female subject in activewear, gym attire, or fitness-focused clothing (mirror selfie, studio, or workout photo)?"
    },
    "physique_clearly_visible": {
      "type": "noul",
      "instructions": "Is the body posture, silhouette, and athletic wear adequately lit and framed clearly enough to evaluate muscle tone, alignment, and fitness cues?"
    },
    "gym_or_studio_setting": {
      "type": "noul",
      "instructions": "Does the background clearly show a gym, Pilates/yoga studio, home workout space, or outdoor fitness setting?"
    },
    "athletic_tone_and_definition": {
      "type": "score",
      "instructions": "Rate visible overall muscle tone and athletic conditioning across the shoulders, arms, core/midsection, and legs.",
      "criteria": [
        "Soft / untrained look (1–2): minimal visible muscle tone or athletic conditioning",
        "Lightly active (3–4): early signs of fitness and healthy everyday movement",
        "Toned and fit (5–6): firm, balanced athletic shape with subtle arm and waist definition",
        "Strong and sculpted (7–8): crisp shoulder/arm lines, tight core, and strong lower-body shape",
        "Elite fitness athlete (9–10): deeply sculpted muscle definition, core lines, and peak conditioning"
      ]
    },
    "posture_and_alignment_score": {
      "type": "score",
      "instructions": "Evaluate spinal alignment, open shoulder carriage, core engagement, and overall poised athletic posture.",
      "criteria": [
        "Slouched or guarded: rounded shoulders or tense, collapsed posture",
        "Casual everyday stance: relaxed posture with minor hip/shoulder tilt",
        "Balanced natural posture: comfortable, upright stance",
        "Strong athletic poise: open chest, engaged core, and confident alignment",
        "Dancer / Pilates-grade alignment: graceful, tall, perfectly balanced posture"
      ]
    },
    "activewear_style_and_fit": {
      "type": "score",
      "instructions": "Rate how flattering, cohesive, and well-fitted the activewear set (leggings, sports bra, crop top, sneakers) looks.",
      "criteria": [
        "Mismatched or baggy: old oversized tee and worn-out lounge pants",
        "Basic functional gear: simple, no-frills workout clothes",
        "Clean everyday gym look: neat, comfortable activewear",
        "Coordinated matching set: flattering fit, stylish color palette, and put-together look",
        "Fitness influencer editorial: spotless matching set, sleek hair, and magazine-ready styling"
      ]
    },
    "energy_and_vitality_score": {
      "type": "score",
      "instructions": "Rate visible physical vitality, alertness, and post-workout glow based on expression, skin radiance, and body language.",
      "criteria": [
        "Exhausted / surviving leg day: visibly drained or tired posture",
        "Low-key / warming up: calm, gentle pre-workout energy",
        "Healthy everyday energy: alert and ready to move",
        "Vibrant and energized: bright expression, strong stance, and healthy glow",
        "Unstoppable main-character energy: radiant post-endorphin glow and high confidence"
      ]
    },
    "fitness_archetype": {
      "type": "choice",
      "instructions": "Classify the female subject's overall body composition and training style impression. Return 'not_applicable' if no female physique is visible.",
      "criteria": {
        "pilates_yoga_sculpted": "Long, lean, graceful muscle tone with strong core and posture focus.",
        "strength_and_glute_lifter": "Athletic lower-body strength, sculpted shoulders, and weight-training build.",
        "runner_endurance_athlete": "Slim, light, high-stamina frame built for running, cycling, or HIIT.",
        "balanced_wellness_all_rounder": "Healthy, proportionate, fit everyday physique.",
        "early_journey_transformer": "Building foundational habits and consistency on a new fitness journey.",
        "not_applicable": "No female physique is visible in the image."
      }
    },
    "estimated_body_fat_bracket": {
      "type": "choice",
      "instructions": "Estimate the approximate female body-fat percentage bracket from visible abdominal/oblique lines, shoulder definition, and overall softness. Return 'not_applicable' if no female physique is visible.",
      "criteria": {
        "under_16_percent_stage_lean": "Deep abdominal lines, crisp deltoid separation, and very low subcutaneous fat.",
        "16_to_20_percent_athletic": "Visible vertical ab lines (11-line abs), toned arms, and sharp athletic contours.",
        "21_to_25_percent_fit": "Flat, firm midsection with healthy, natural feminine curves and muscle tone.",
        "26_to_31_percent_average_soft": "Soft, natural curves with minimal visible muscle separation.",
        "over_31_percent_fuller_build": "Fuller, softer silhouette with smooth contours.",
        "not_applicable": "No female physique is visible in the image."
      }
    },
    "strongest_feature_highlight": {
      "type": "choice",
      "instructions": "Identify which visible physical attribute stands out most in the fitness photo. Return 'not_applicable' if no female physique is visible.",
      "criteria": {
        "sculpted_shoulders_and_arms": "Defined deltoids and toned upper arms.",
        "core_and_waist_definition": "Trim waist and visible vertical abdominal lines.",
        "lower_body_strength": "Strong, athletic quads, glutes, and calves.",
        "posture_and_grace": "Tall, poised, dancer-like alignment and confidence.",
        "balanced_all_around": "Harmonious, well-proportioned athletic conditioning.",
        "not_applicable": "No female physique is visible in the image."
      }
    },
    "workout_vibe_prediction": {
      "type": "choice",
      "instructions": "Playfully predict what kind of workout session this photo was taken before or after, based on outfit, gear, and energy. Return 'not_applicable' if no female physique is visible.",
      "criteria": {
        "heavy_lower_body_day": "Squats, RDLs, hip thrusts, and serious barbell work.",
        "reformer_pilates_or_hot_yoga": "Sleek matching set, grip socks, and core-burning slow control.",
        "treadmill_run_or_hiit": "High-sweat cardio, running shoes, and endurance stamina.",
        "upper_body_and_abs": "Dumbbells, cables, and shoulder/core sculpting.",
        "rest_day_athleisure_coffee_run": "Dressed in cute gym wear purely for iced coffee and errands.",
        "not_applicable": "No female physique is visible in the image."
      }
    },
    "gym_girl_persona": {
      "type": "choice",
      "instructions": "Playfully assign a classic fitness personality archetype based on styling, pose, and setting. Return 'not_applicable' if no female physique is visible.",
      "criteria": {
        "matching_set_aesthetic_queen": "Color-coordinated activewear, sleek bun, and aesthetic mirror check.",
        "no_nonsense_heavy_lifter": "Chalk, lifting straps, focused expression, and serious strength goals.",
        "pilates_princess_wellness_guru": "Green smoothie, morning sunlight, and mindful posture perfection.",
        "endorphin_cardio_sprinter": "High-energy, unstoppable stamina, and post-run glow.",
        "consistency_queen": "Showing up day after day and quietly outworking everyone.",
        "not_applicable": "No female physique is visible in the image."
      }
    }
  }
}
''';

  static DecisionTemplate build({required DateTime timestamp}) {
    final decoded = jsonDecode(rawJson) as Map<String, dynamic>;
    final rawQuestions = decoded['questions'] as Map<String, dynamic>;
    final questions = <DecisionQuestion>[];

    for (final entry in rawQuestions.entries) {
      final id = entry.key;
      final spec = entry.value as Map<String, dynamic>;
      final type = QuestionType.fromStorageKey(spec['type'] as String?);
      final instructions = (spec['instructions'] as String).trim();
      final title = _questionTitleOverrides[id] ?? _toTitleCase(id);

      switch (type) {
        case QuestionType.trueFalse:
          questions.add(
            DecisionQuestion(
              id: id,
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
            final label = _formatChoiceLabel(critEntry.key);
            final description = critEntry.value.toString().trim();
            options.add(label);
            if (description.isNotEmpty) {
              optionCriteria[label] = description;
            }
          }
          questions.add(
            DecisionQuestion(
              id: id,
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
              id: id,
              title: title,
              prompt: instructions,
              questionType: QuestionType.score,
              options: criteriaList,
            ),
          );
      }
    }

    return DecisionTemplate(
      id: templateId,
      name: templateName,
      description: templateDescription,
      sampleImageAssets: const <String>[
        'assets/template_samples/female_gym_fitness.jpg',
      ],
      mediaType: MediaType.image,
      questions: questions,
      createdAt: timestamp,
      updatedAt: timestamp,
    );
  }

  static String _formatChoiceLabel(String key) {
    final override = _choiceLabelOverrides[key];
    if (override != null) return override;
    return _toTitleCase(key);
  }

  static String _toTitleCase(String snakeKey) {
    final parts = snakeKey.split('_').where((part) => part.isNotEmpty).toList();
    if (parts.isEmpty) return snakeKey;
    final words = <String>[];
    for (var i = 0; i < parts.length; i++) {
      final word = parts[i];
      if (i > 0 && _lowercaseWords.contains(word.toLowerCase())) {
        words.add(word.toLowerCase());
      } else {
        words.add(word[0].toUpperCase() + word.substring(1));
      }
    }
    return words.join(' ');
  }
}
