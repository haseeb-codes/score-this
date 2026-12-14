import 'dart:convert';

import '../models/decision_template.dart';

/// Default preloaded template for pet cat photo evaluation
/// (11 mixed noul / score / choice questions covering loaf posture, royal
/// judgment, fluffiness, murder-mittens chaos risk, breed, and human staff).
class StarterCatOverlordTemplate {
  StarterCatOverlordTemplate._();

  static const String templateId = 'starter_cat_overlord';
  static const String templateName = 'Cat Loaf & Feline Overlord Verdict';
  static const String templateDescription =
      'Upload a photo of your cat for a royal feline audit — checks loaf form, royal judgment level, cloud-floof rating, murder-mittens chaos risk, breed, and whether you are failing as human staff.';

  static const Map<String, String> _questionTitleOverrides = <String, String>{
    'is_in_loaf_position': 'Is in Loaf Position',
    'judgment_and_attitude_score': 'Judgment & Attitude Score',
    'fluffiness_and_coat_score': 'Fluffiness & Coat Score',
    'chaos_and_murder_mittens_risk': 'Chaos & Murder Mittens Risk',
  };

  static const Map<String, String> _choiceLabelOverrides = <String, String>{
    'not_applicable': 'Not Applicable',
    'domestic_shorthair_mixed': 'Domestic Shorthair / Mixed',
    'domestic_longhair_mixed': 'Domestic Longhair / Mixed',
    'persian_exotic_shorthair': 'Persian / Exotic Shorthair',
    'british_scottish_plush': 'British / Scottish Plush',
    'siamese_oriental_colorpoint': 'Siamese / Oriental / Colorpoint',
    'maine_coon_forest_giant': 'Maine Coon / Forest Giant',
    'bengal_spotted_exotic': 'Bengal / Spotted Exotic',
    'sphynx_hairless_rex': 'Sphynx / Hairless / Rex',
    'orange_ginger_tabby': 'Orange / Ginger Tabby',
    'brown_gray_tabby': 'Brown / Gray Tabby',
    'tuxedo_bicolor': 'Tuxedo / Bicolor',
    'solid_black_void': 'Solid Black (Void)',
    'solid_white_cream': 'Solid White / Cream',
    'calico_tortoiseshell': 'Calico / Tortoiseshell',
    'colorpoint_siamese_ragdoll': 'Colorpoint (Siamese / Ragdoll)',
    'bowls_are_empty_unacceptable': 'Bowls Are Empty (Unacceptable)',
  };

  static const Set<String> _lowercaseWords = <String>{
    'of',
    'or',
    'vs',
    'and',
    'the',
    'for',
    'with',
    'in',
    'is',
  };

  static const String rawJson = r'''
{
  "questions": {
    "has_cat": {
      "type": "noul",
      "instructions": "Does the image clearly show at least one real domestic cat or kitten as a primary subject? Ignore stuffed toys, cartoons, or big wild cats."
    },
    "cat_clearly_visible": {
      "type": "noul",
      "instructions": "Is the cat sharply in focus, adequately lit, and unobstructed enough to inspect its eyes, ears, whiskers, coat, and posture?"
    },
    "is_in_loaf_position": {
      "type": "noul",
      "instructions": "Is the cat sitting in a classic 'cat loaf' posture with all four paws and tail tucked neatly underneath its body?"
    },
    "judgment_and_attitude_score": {
      "type": "score",
      "instructions": "Rate how intensely the cat appears to be judging the photographer or surrounding humans based on half-lidded eyes, flattened ears, intense glare, or regal disdain.",
      "criteria": [
        "Zero judgment (1–2): sweet, wide-eyed, affectionate, and completely unbothered",
        "Mildly skeptical (3–4): curious sniff or cautious side-glance",
        "Standard feline aloofness (5–6): classic cool, indifferent cat stare",
        "Deeply unimpressed (7–8): narrowed eyes, airplane ears, and clear superiority",
        "Supreme royal disdain (9–10): looking at humans like disappointing peasants"
      ]
    },
    "fluffiness_and_coat_score": {
      "type": "score",
      "instructions": "Rate the cat's visible fur volume, softness, and grooming neatness.",
      "criteria": [
        "Scruffy street-cat look (1–2): rumpled, patchy, or outdoor-weathered fur",
        "Sleek short-hair (3–4): smooth, flat, low-fluff everyday coat",
        "Soft plush coat (5–6): healthy, dense, velvety fur",
        "Very fluffy (7–8): thick ruff, bushy tail, and plush medium-long fur",
        "Maximum cloud floof (9–10): Persian/Maine Coon level majestic fur explosion"
      ]
    },
    "chaos_and_murder_mittens_risk": {
      "type": "score",
      "instructions": "Rate how likely this cat is to knock a glass off a table, attack ankles, or deploy claws ('murder mittens') right after this photo.",
      "criteria": [
        "Peaceful purr-machine: slow-blinking, sleepy, and completely harmless",
        "Calm observer: relaxed posture, watching quietly",
        "Playful hunter: tracking movement with twitching whiskers",
        "High pounce alert: dilated black pupils, crouched haunches, and wiggling butt",
        "Full goblin mode: airplane ears, wide eyes, and imminent 3 AM chaos"
      ]
    },
    "cat_breed_type": {
      "type": "choice",
      "instructions": "Identify the cat's closest visible breed or morphological type based on facial structure (brachycephalic flat face vs. wedge-shaped muzzle), ear shape, fur length, and body build. Return 'not_applicable' if no cat is visible.",
      "criteria": {
        "domestic_shorthair_mixed": "Standard mixed-breed shorthair ('moggie' or local street/house cat) with balanced facial proportions.",
        "domestic_longhair_mixed": "Mixed-breed medium or long-haired cat without extreme pedigree facial features.",
        "persian_exotic_shorthair": "Flat brachycephalic face, round cheeks, small ears, and plush or long fluffy coat (Persian, Himalayan, or Exotic Shorthair).",
        "british_scottish_plush": "Round chubby face, dense plush teddy-bear coat, and round eyes or folded ears (British Shorthair or Scottish Fold).",
        "siamese_oriental_colorpoint": "Sleek slender body, wedge-shaped face, large ears, or blue-eyed colorpoint features (Siamese, Ragdoll, Birman).",
        "maine_coon_forest_giant": "Large heavy-boned frame, tufted lynx-like ears, square muzzle, and shaggy coat (Maine Coon, Norwegian Forest, Siberian).",
        "bengal_spotted_exotic": "Wild leopard-like spotted/marbled coat or athletic muscular build (Bengal, Abyssinian, Savannah).",
        "sphynx_hairless_rex": "Hairless wrinkled skin or short wavy/curly rex coat with large ears (Sphynx, Devon Rex, Cornish Rex).",
        "not_applicable": "No cat is visible in the image."
      }
    },
    "cat_coat_pattern": {
      "type": "choice",
      "instructions": "Identify the cat's primary coat color or pattern. Return 'not_applicable' if no cat is visible.",
      "criteria": {
        "orange_ginger_tabby": "Orange, ginger, or marmalade tabby.",
        "brown_gray_tabby": "Classic striped or spotted brown, gray, or silver tabby.",
        "tuxedo_bicolor": "Black-and-white tuxedo, cow-print, or bicolor coat.",
        "solid_black_void": "Solid black coat ('void cat').",
        "solid_white_cream": "Pure white or light cream coat.",
        "calico_tortoiseshell": "Tricolor calico or mottled tortoiseshell pattern.",
        "colorpoint_siamese_ragdoll": "Light body with darker face, ears, paws, and tail (Siamese/Ragdoll style).",
        "not_applicable": "No cat is visible in the image."
      }
    },
    "life_stage": {
      "type": "choice",
      "instructions": "Estimate the cat's life stage from ear-to-head ratio, eye color maturity, and body proportions. Return 'not_applicable' if no cat is visible.",
      "criteria": {
        "kitten": "Tiny frame, oversized ears, round baby face, and playful kitten proportions.",
        "young_adult": "Sleek, agile, fully grown cat with sharp alert gaze.",
        "mature_adult": "Plump, settled adult cat with confident territorial posture.",
        "senior_cat": "Older cat with softer fur texture, slightly weathered face, or restful posture.",
        "not_applicable": "No cat is visible in the image."
      }
    },
    "feline_archetype": {
      "type": "choice",
      "instructions": "Playfully assign a classic cat internet archetype based on coat, expression, and pose. Return 'not_applicable' if no cat is visible.",
      "criteria": {
        "single_braincell_orange": "Goofy, blank-eyed, lovable chaos energy.",
        "pampered_aristocrat": "Lounging on velvet, pillows, or sunbeams demanding tribute.",
        "midnight_void_assassin": "Staring from the shadows with glowing eyes.",
        "window_bird_watcher": "Perked ears and chattering focus locked onto something outside.",
        "liquid_contortionist": "Sleeping twisted in an anatomically impossible position or squeezed inside a tiny box.",
        "not_applicable": "No cat is visible in the image."
      }
    },
    "human_servant_status": {
      "type": "choice",
      "instructions": "Playfully judge how well the cat's human owners are performing their duties based on the cat's mood and environment. Return 'not_applicable' if no cat is visible.",
      "criteria": {
        "bowls_are_empty_unacceptable": "Staring with urgent, betrayed eyes — clearly hasn't been fed in 10 minutes.",
        "staff_is_adequate": "Tolerating the humans' presence for now.",
        "spoiled_rotten_royalty": "Surrounded by cozy beds, toys, and sunbeams — humans are well-trained.",
        "not_applicable": "No cat is visible in the image."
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
