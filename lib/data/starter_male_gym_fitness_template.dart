import 'dart:convert';

import '../models/decision_template.dart';

/// Default preloaded template for male gym physique & fitness progress photos
/// (12 mixed noul / score / choice questions covering muscularity, leanness,
/// V-taper, pump/lighting assist, body-fat bracket, and leg-day verdict).
class StarterMaleGymFitnessTemplate {
  StarterMaleGymFitnessTemplate._();

  static const String templateId = 'starter_male_gym_fitness';
  static const String templateName = 'Gym Physique & Gains Check (Men)';
  static const String templateDescription =
      'Drop in a mirror pump pic or gym progress photo — scores muscularity, leanness, V-taper, anabolic lighting assist, body-fat bracket, strongest muscle group, and the leg-day verdict.';

  static const Map<String, String> _questionTitleOverrides = <String, String>{
    'muscularity_and_mass_score': 'Muscularity & Mass Score',
    'leanness_and_definition_score': 'Leanness & Definition Score',
    'posture_and_v_taper_score': 'Posture & V-Taper Score',
    'pump_and_lighting_assist': 'Pump & Lighting Assist',
  };

  static const Map<String, String> _choiceLabelOverrides = <String, String>{
    'not_applicable': 'Not Applicable',
    'lean_athletic_runner': 'Lean Athletic / Runner',
    'aesthetic_fitness_model': 'Aesthetic Fitness Model',
    'mass_monster_powerbuilder': 'Mass Monster / Powerbuilder',
    'skinny_fat_recomp_starter': 'Skinny-Fat / Recomp Starter',
    'dad_bod_strongman': 'Dad Bod / Strongman',
    'under_10_percent_shredded': 'Under 10% (Shredded)',
    '10_to_14_percent_athletic': '10–14% (Athletic)',
    '15_to_19_percent_fit': '15–19% (Fit)',
    '20_to_25_percent_average': '20–25% (Average)',
    'over_25_percent_bulking_or_soft': 'Over 25% (Bulking / Soft)',
    'shoulders_and_traps': 'Shoulders & Traps',
    'chest_pectorals': 'Chest (Pectorals)',
    'arms_biceps_triceps': 'Arms (Biceps / Triceps)',
    'abs_and_core': 'Abs & Core',
    'back_and_lats': 'Back & Lats',
    'legs_quads_calves': 'Legs (Quads / Calves)',
    'balanced_all_around': 'Balanced All-Around',
    'suspicious_waist_up_crop': 'Suspicious Waist-Up Crop',
    'upper_body_specialist': 'Upper-Body Specialist',
    'cardio_and_calisthenics_athlete': 'Cardio & Calisthenics Athlete',
    'day_one_comeback_king': 'Day-One Comeback King',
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
    "has_male_physique": {
      "type": "noul",
      "instructions": "Does the image clearly show a male subject in athletic wear, gym attire, or physique-revealing clothing (mirror selfie, gym floor, or progress photo)?"
    },
    "physique_clearly_visible": {
      "type": "noul",
      "instructions": "Is the upper body or full physique adequately lit, in focus, and unobstructed enough to evaluate muscle tone, posture, and proportions?"
    },
    "gym_setting_visible": {
      "type": "noul",
      "instructions": "Does the background clearly show a gym, weight room, locker room mirror, or home workout equipment?"
    },
    "muscularity_and_mass_score": {
      "type": "score",
      "instructions": "Rate visible overall muscle mass and development across the shoulders (deltoids), chest (pectorals), arms (biceps/triceps), and back/lats.",
      "criteria": [
        "Minimal muscle mass (1–2): slender, untrained, or soft frame with little visible muscle volume",
        "Beginner lifter (3–4): early signs of arm and shoulder tone",
        "Consistent gym-goer (5–6): solid, noticeable upper-body fullness and athletic build",
        "Advanced physique (7–8): broad shoulders, thick chest/arms, and clear muscle bellies",
        "Bodybuilder / peak mass (9–10): dense, stage-worthy muscularity and dramatic V-taper"
      ]
    },
    "leanness_and_definition_score": {
      "type": "score",
      "instructions": "Rate visible leanness, muscle separation, and vascularity (abdominal visibility, deltoid striations, forearm/bicep veins, and low midsection fat).",
      "criteria": [
        "High body fat / soft (1–2): smooth contours with no visible muscle separation or abs",
        "Off-season / bulk (3–4): solid size covered by a soft layer of body fat",
        "Moderately lean (5–6): flat stomach with upper-body shape and light arm definition",
        "Athletic cut (7–8): visible abs, sharp shoulder separation, and clear vascularity",
        "Shredded / competition lean (9–10): deep six-pack definition, striations, and razor-sharp conditioning"
      ]
    },
    "posture_and_v_taper_score": {
      "type": "score",
      "instructions": "Evaluate shoulder-to-waist ratio (V-taper), upright chest carriage, and overall structural symmetry.",
      "criteria": [
        "Slouched / narrow frame: rounded shoulders or wider waist relative to shoulders",
        "Average everyday posture: neutral shoulder-to-waist proportions",
        "Balanced athletic frame: upright posture with decent shoulder width",
        "Strong V-taper: wide lateral deltoids tapering cleanly into a trim waist",
        "Classic Greek-statue proportions: commanding shoulder breadth, narrow waist, and balanced symmetry"
      ]
    },
    "pump_and_lighting_assist": {
      "type": "score",
      "instructions": "Playfully rate how much the photo benefits from a fresh post-workout 'pump' and dramatic overhead 'anabolic' gym lighting.",
      "criteria": [
        "Cold & flat lighting: harsh or flat everyday lighting with zero pump",
        "Mild natural light: casual snapshot without gym lighting tricks",
        "Solid post-set glow: decent lighting showing natural muscle fullness",
        "Serious gym-mirror magic: noticeable pump and flattering overhead shadows",
        "Maximum anabolic lighting: peak vascular pump combined with Hollywood-level downlighting"
      ]
    },
    "physique_archetype": {
      "type": "choice",
      "instructions": "Classify the male subject's overall body composition and training style impression. Return 'not_applicable' if no male physique is visible.",
      "criteria": {
        "lean_athletic_runner": "Slim, wiry, low body fat with endurance-athlete proportions.",
        "aesthetic_fitness_model": "Balanced muscle mass, sharp abs, and symmetrical V-taper.",
        "mass_monster_powerbuilder": "Thick, heavy, high-strength build prioritizing raw size and power.",
        "skinny_fat_recomp_starter": "Average limb size with softer midsection — prime body-recomposition candidate.",
        "dad_bod_strongman": "Sturdy, broad frame carrying extra comfort weight alongside solid strength.",
        "not_applicable": "No male physique is visible in the image."
      }
    },
    "estimated_body_fat_bracket": {
      "type": "choice",
      "instructions": "Estimate the approximate male body-fat percentage bracket from visible abdominal definition, oblique lines, and facial/midsection leanness. Return 'not_applicable' if no male physique is visible.",
      "criteria": {
        "under_10_percent_shredded": "Deeply etched six-pack, oblique veins, and visible striations.",
        "10_to_14_percent_athletic": "Clear abs, defined arms/shoulders, and crisp jawline.",
        "15_to_19_percent_fit": "Flat stomach, faint top-abs in good lighting, healthy athletic look.",
        "20_to_25_percent_average": "Smooth midsection with minimal abdominal separation.",
        "over_25_percent_bulking_or_soft": "Noticeable abdominal fullness with smooth torso contours.",
        "not_applicable": "No male physique is visible in the image."
      }
    },
    "strongest_muscle_group": {
      "type": "choice",
      "instructions": "Identify which visible muscle group stands out most prominently in the photo. Return 'not_applicable' if no male physique is visible.",
      "criteria": {
        "shoulders_and_traps": "Capped deltoids and thick upper trapezius.",
        "chest_pectorals": "Full, well-developed upper and lower chest.",
        "arms_biceps_triceps": "Thick sleeves-stretching biceps, triceps, and forearms.",
        "abs_and_core": "Sharp six-pack and deep serratus/oblique lines.",
        "back_and_lats": "Wide lat spread creating a dramatic V-taper.",
        "legs_quads_calves": "Well-developed quads, hamstrings, or calves (did not skip leg day).",
        "balanced_all_around": "Even, proportional development across all visible muscle groups.",
        "not_applicable": "No male physique is visible in the image."
      }
    },
    "leg_day_verdict": {
      "type": "choice",
      "instructions": "Playfully judge whether this lifter takes leg day seriously based on visible lower-body proportions or whether they cropped the photo suspiciously at the waist. Return 'not_applicable' if no male physique is visible.",
      "criteria": {
        "quadzilla_certified": "Legs are clearly visible and heavily trained — zero leg days skipped.",
        "balanced_athlete": "Visible legs match upper-body proportions nicely.",
        "suspicious_waist_up_crop": "Framed strictly from the waist up — the jury is still out on leg day.",
        "upper_body_specialist": "Massive upper body paired with noticeably slim legs.",
        "not_applicable": "No male physique is visible in the image."
      }
    },
    "gym_bro_persona": {
      "type": "choice",
      "instructions": "Playfully assign a classic gym personality archetype based on pose, outfit, and setting. Return 'not_applicable' if no male physique is visible.",
      "criteria": {
        "silent_hoodie_grinder": "Headphones on, zero distractions, strictly there to move heavy weight.",
        "mirror_posing_scientist": "Knows the exact angle and lighting of every mirror in the building.",
        "cardio_and_calisthenics_athlete": "Lean, agile, high-rep endurance and bodyweight specialist.",
        "protein_shake_evangelist": "Tracks every gram of macros and never misses anabolic window.",
        "day_one_comeback_king": "Freshly motivated and starting a brand-new transformation arc.",
        "not_applicable": "No male physique is visible in the image."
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
        'assets/template_samples/male_gym_fitness.jpg',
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
