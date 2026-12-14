import 'dart:convert';

import '../models/decision_template.dart';

/// Default preloaded template for pet dog photo evaluation
/// (11 mixed noul / score / choice questions covering good-dog energy,
/// zoomies imminence, coat grooming, breed group, job title, and treat focus).
class StarterDogRaterTemplate {
  StarterDogRaterTemplate._();

  static const String templateId = 'starter_dog_rater';
  static const String templateName = 'Good Boy / Girl & Pup Verdict';
  static const String templateDescription =
      'Snap your dog for an official 14/10 pup report — rates good-dog energy, zoomies imminence, fluffy coat polish, breed group, household job title, and treat-bribe focus.';

  static const Map<String, String> _questionTitleOverrides = <String, String>{
    'has_collar_or_accessory': 'Has Collar or Accessory',
    'good_boy_girl_score': 'Good Boy / Girl Score',
    'coat_and_grooming_score': 'Coat & Grooming Score',
  };

  static const Map<String, String> _choiceLabelOverrides = <String, String>{
    'not_applicable': 'Not Applicable',
    'retriever_sporting': 'Retriever / Sporting',
    'shepherd_working_guardian': 'Shepherd / Working Guardian',
    'toy_lap_companion': 'Toy / Lap Companion',
    'terrier_dachshund_quirky': 'Terrier / Dachshund / Quirky',
    'poodle_doodle_curly': 'Poodle / Doodle / Curly',
    'desi_indie_mixed_breed': 'Desi Indie / Mixed Breed',
    'tiny_teacup_under_5kg': 'Tiny / Teacup (<5 kg)',
    'small_5_12kg': 'Small (5–12 kg)',
    'medium_12_25kg': 'Medium (12–25 kg)',
    'large_25_40kg': 'Large (25–40 kg)',
    'giant_over_40kg': 'Giant (40+ kg)',
    'senior_sugar_face': 'Senior (Sugar Face)',
    'branch_manager_stick_collector': 'Branch Manager / Stick Collector',
    'laser_locked_on_snacks': 'Laser-Locked on Snacks',
  };

  static const Set<String> _lowercaseWords = <String>{
    'of',
    'or',
    'vs',
    'and',
    'the',
    'for',
    'with',
    'on',
  };

  static const String rawJson = r'''
{
  "questions": {
    "has_dog": {
      "type": "noul",
      "instructions": "Does the image clearly show at least one real domestic dog or puppy as a primary subject? Ignore stuffed toys, cartoons, or other animals."
    },
    "dog_clearly_visible": {
      "type": "noul",
      "instructions": "Is the dog sharply in focus, adequately lit, and unobstructed enough to inspect its face, ears, coat, posture, and expression?"
    },
    "has_collar_or_accessory": {
      "type": "noul",
      "instructions": "Is the dog wearing a visible collar, harness, bandana, sweater, or tag?"
    },
    "good_boy_girl_score": {
      "type": "score",
      "instructions": "Rate the dog's visible 'Good Boy / Good Girl' energy based on attentive eye contact, polite sitting/lying posture, soft ears, and eager expression.",
      "criteria": [
        "Absolute menace (1–2): actively chewing furniture, digging, or ignoring all commands",
        "Playful rascal (3–4): distracted, hyper, or up to sneaky mischief",
        "Decent pup (5–6): normal everyday dog behavior",
        "Very good pup (7–8): attentive gaze, sweet head tilt, and polite posture",
        "Certified 14/10 angel (9–10): pure devotion, soulful eyes, and peak good-dog perfection"
      ]
    },
    "zoomies_imminence_score": {
      "type": "score",
      "instructions": "Rate how close this dog looks to bursting into full-speed 'zoomies' based on dilated pupils, play-bow posture, alert ears, panting grin, or tense muscles.",
      "criteria": [
        "Deeply asleep / potato mode: completely relaxed, curled up, zero movement energy",
        "Calm and lazy: resting comfortably with heavy eyelids",
        "Alert and ready: awake and attentive, normal energy",
        "Charged up: bright wide eyes, perked ears, and ready to sprint",
        "T-minus 1 second to lift-off: wild eyes, play crouch, and unstoppable zoomies imminent"
      ]
    },
    "coat_and_grooming_score": {
      "type": "score",
      "instructions": "Evaluate visible fur cleanliness, brushing neatness, shine, and absence of heavy mud, tangles, or tear stains.",
      "criteria": [
        "Fresh from a mud puddle: visibly dirty, wet, or heavily tangled coat",
        "Scruffy and windblown: messy, unbrushed, or outdoor-rumpled fur",
        "Normal everyday pup: clean enough for daily life",
        "Well-brushed and fluffy: clean, soft, neatly maintained coat",
        "Groomer's showcase: freshly bathed, silky, and show-ring ready"
      ]
    },
    "breed_category_impression": {
      "type": "choice",
      "instructions": "Classify the dog's closest visible breed group or morphological type. Return 'not_applicable' if no dog is visible.",
      "criteria": {
        "retriever_sporting": "Golden Retriever, Labrador, Spaniel, or friendly medium-large sporting breed.",
        "shepherd_working_guardian": "German Shepherd, Husky, Rottweiler, Malinois, Doberman, or Bully/Mastiff type.",
        "toy_lap_companion": "Pomeranian, Shih Tzu, Chihuahua, Pug, Maltese, or small lap dog.",
        "terrier_dachshund_quirky": "Beagle, Dachshund, Corgi, Jack Russell, or compact expressive breed.",
        "poodle_doodle_curly": "Poodle, Goldendoodle, Cockapoo, or curly/wavy-coated companion.",
        "desi_indie_mixed_breed": "South Asian Indie / Pariah dog or lovable unique mixed-breed mutt.",
        "not_applicable": "No dog is visible in the image."
      }
    },
    "size_class": {
      "type": "choice",
      "instructions": "Estimate the dog's adult size class from visible body proportions and surroundings. Return 'not_applicable' if no dog is visible.",
      "criteria": {
        "tiny_teacup_under_5kg": "Tiny toy breed or small puppy that fits in a handbag.",
        "small_5_12kg": "Small compact dog (Corgi, Pug, Shih Tzu size).",
        "medium_12_25kg": "Medium athletic dog (Beagle, Border Collie, Indie size).",
        "large_25_40kg": "Large strong dog (Labrador, Golden Retriever, German Shepherd size).",
        "giant_over_40kg": "Giant breed (Saint Bernard, Great Dane, Mastiff size).",
        "not_applicable": "No dog is visible in the image."
      }
    },
    "life_stage": {
      "type": "choice",
      "instructions": "Estimate the dog's age stage from muzzle proportions, paw size, tooth/eye clarity, and white graying around the snout. Return 'not_applicable' if no dog is visible.",
      "criteria": {
        "puppy": "Oversized paws, floppy baby proportions, and soft puppy coat.",
        "young_adult": "Lean, energetic, fully grown frame with bright eyes and smooth coat.",
        "mature_adult": "Solid, settled adult build with confident posture.",
        "senior_sugar_face": "White/gray frosting around the muzzle and eyes, gentle senior demeanor.",
        "not_applicable": "No dog is visible in the image."
      }
    },
    "dog_job_title": {
      "type": "choice",
      "instructions": "Playfully assign the dog a realistic household job title based on its posture, location, and expression. Return 'not_applicable' if no dog is visible.",
      "criteria": {
        "chief_crumb_inspector": "Stationed near the kitchen or dining table waiting for dropped food.",
        "head_of_home_security": "Alert posture guarding the front door, gate, or window.",
        "professional_couch_potato": "Melted into a sofa, bed, or blanket with maximum comfort.",
        "emotional_support_therapist": "Leaning close with soulful eyes ready to cure any bad day.",
        "branch_manager_stick_collector": "Outdoors in full adventure mode ready to chase balls or sticks.",
        "not_applicable": "No dog is visible in the image."
      }
    },
    "treat_motivation_verdict": {
      "type": "choice",
      "instructions": "Judge from the dog's focus and gaze how badly it is currently waiting for a treat. Return 'not_applicable' if no dog is visible.",
      "criteria": {
        "laser_locked_on_snacks": "Eyes glued just above the camera lens — clearly being bribed with a treat.",
        "politely_hopeful": "Sitting nicely just in case snacks are handed out.",
        "too_busy_having_fun": "Distracted by toys, outdoors, or belly rubs.",
        "fast_asleep": "Dreaming about treats rather than asking for them.",
        "not_applicable": "No dog is visible in the image."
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
