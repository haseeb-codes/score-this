import 'dart:convert';

import '../models/decision_template.dart';

/// Default preloaded template for comprehensive outfit & dressing evaluation
/// (14 mixed noul / score / choice questions covering tailoring, color harmony,
/// fabric care, occasion readiness, prep time, and wardrobe personality).
class StarterFitCheckTemplate {
  StarterFitCheckTemplate._();

  static const String templateId = 'starter_fit_check_studio';
  static const String templateName = 'Fit Check & Drip Verdict';
  static const String templateDescription =
      'Upload a mirror selfie or full-body fit for a full wardrobe breakdown — scores tailoring, color harmony, fabric care, occasion readiness, prep time, and your main-character drip.';

  static const Map<String, String> _questionTitleOverrides = <String, String>{
    'has_person_outfit': 'Has Person & Outfit',
    'fit_and_tailoring': 'Fit & Tailoring',
    'neatness_and_fabric_care': 'Neatness & Fabric Care',
  };

  static const Map<String, String> _choiceLabelOverrides = <String, String>{
    'not_applicable': 'Not Applicable',
    'formal_tailored': 'Formal / Tailored',
    'streetwear_urban': 'Streetwear / Urban',
    'traditional_ethnic': 'Traditional / Ethnic',
    'athleisure_sportswear': 'Athleisure / Sportswear',
    'boho_artistic': 'Boho / Artistic',
    'wedding_festive_gala': 'Wedding / Festive Gala',
    'office_business_meeting': 'Office / Business Meeting',
    'date_night_dinner': 'Date Night / Dinner',
    'coffee_run_hangout': 'Coffee Run / Hangout',
    'gym_outdoor_errands': 'Gym / Outdoor Errands',
    'couch_pajama_mode': 'Couch / Pajama Mode',
    'all_black_dark_monochrome': 'All-Black / Dark Monochrome',
    'neutral_earth_tones': 'Neutral / Earth Tones',
    'pastel_soft_tones': 'Pastel / Soft Tones',
    'bold_bright_vibrant': 'Bold / Bright Vibrant',
    'heavy_print_pattern': 'Heavy Print / Pattern',
    'minimal_tasteful': 'Minimal & Tasteful',
    'well_accessorized': 'Well-Accessorized',
    'over_accessorized': 'Over-Accessorized',
    'rolled_out_of_bed_2_mins': 'Rolled Out of Bed (2 mins)',
    'effortless_10_mins': 'Effortless (10 mins)',
    'thoughtful_30_mins': 'Thoughtful (30 mins)',
    'full_production_1_hour_plus': 'Full Production (1 hr+)',
    'trend_chaser_hypebeast': 'Trend Chaser / Hypebeast',
    'comfort_first_pragmatist': 'Comfort-First Pragmatist',
  };

  static const Set<String> _lowercaseWords = <String>{
    'of',
    'or',
    'vs',
    'and',
    'the',
    'for',
    'with',
    'into',
  };

  static const String rawJson = r'''
{
  "questions": {
    "has_person_outfit": {
      "type": "noul",
      "instructions": "Does the image clearly show at least one person wearing visible clothing (upper body, full body, or mirror selfie) as a primary subject?"
    },
    "outfit_clearly_visible": {
      "type": "noul",
      "instructions": "Is the clothing well-lit, in focus, and framed wide enough to evaluate fit, fabric, color palette, and styling?"
    },
    "full_body_visible": {
      "type": "noul",
      "instructions": "Is the entire outfit visible from shoulders to footwear rather than cropped at the chest or waist?"
    },
    "overall_style_score": {
      "type": "score",
      "instructions": "Rate the overall aesthetic appeal and visual cohesion of the outfit based on silhouette, color harmony, proportion, and styling effort.",
      "criteria": [
        "Very poor (1–2): mismatched, sloppy, or clashing pieces with zero styling effort",
        "Below average (3–4): basic or slightly awkward pairing with weak visual balance",
        "Everyday decent (5–6): clean, acceptable casual outfit",
        "Stylish and sharp (7–8): well-coordinated colors, flattering fit, and intentional styling",
        "Runway / editorial level (9–10): effortlessly cohesive, high-impact outfit with standout styling"
      ]
    },
    "fit_and_tailoring": {
      "type": "score",
      "instructions": "Evaluate how well the garments fit the wearer's frame across the shoulders, torso, sleeves, and trouser/hem length (ignoring intentional oversized streetwear silhouettes).",
      "criteria": [
        "Poor fit: visibly ill-fitting, overly tight, bunching, or awkwardly baggy",
        "Loose or slightly off: minor shoulder droop, long sleeves, or unhemmed length",
        "Standard off-the-rack fit: acceptable everyday fit",
        "Well-fitted: clean shoulder seams, balanced drape, and flattering proportions",
        "Bespoke / tailored perfection: crisp lines and exact proportions tailored to the frame"
      ]
    },
    "color_coordination": {
      "type": "score",
      "instructions": "Rate how harmoniously the colors, patterns, and textures of the outfit work together.",
      "criteria": [
        "Clashing colors or chaotic competing patterns",
        "Slightly disconnected color pairing",
        "Safe, neutral, or basic color combination",
        "Well-balanced palette with complementary tones or tasteful contrast",
        "Masterful color harmony with cohesive tones, accents, and texture balance"
      ]
    },
    "neatness_and_fabric_care": {
      "type": "score",
      "instructions": "Inspect the visible clothing for fabric care cues: crisp pressing/ironing, absence of heavy wrinkles, lint, stains, or worn-out pilling.",
      "criteria": [
        "Heavily wrinkled, stained, or visibly worn-out clothing",
        "Noticeably creased or rumpled fabric",
        "Average everyday neatness",
        "Clean, smooth, and well-maintained garments",
        "Crisply pressed, spotless, and immaculate presentation"
      ]
    },
    "dressing_style_category": {
      "type": "choice",
      "instructions": "Classify the primary fashion category or aesthetic of the outfit. Return 'not_applicable' if no outfit is visible.",
      "criteria": {
        "formal_tailored": "Suit, blazer with dress trousers, tie, evening gown, or structured formalwear.",
        "smart_casual": "Collared shirt, polo, chinos, neat knitwear, blazer with jeans, or elevated daywear.",
        "everyday_casual": "T-shirt, jeans, casual top, hoodie, or relaxed daily wear.",
        "streetwear_urban": "Oversized tees/hoodies, cargo pants, sneakers, graphic prints, or layered urban fashion.",
        "traditional_ethnic": "Shalwar kameez, kurta, sherwani, saree, lehenga, abaya, or cultural attire.",
        "athleisure_sportswear": "Gym wear, tracksuit, joggers, athletic tee, or performance activewear.",
        "boho_artistic": "Flowy silhouettes, eclectic prints, vintage thrift pieces, or expressive artistic layering.",
        "not_applicable": "No visible outfit is present in the image."
      }
    },
    "occasion_readiness": {
      "type": "choice",
      "instructions": "Determine which social setting or event this outfit is best suited for. Return 'not_applicable' if no outfit is visible.",
      "criteria": {
        "wedding_festive_gala": "Elaborate formal, embroidered, or celebratory attire fit for weddings or galas.",
        "office_business_meeting": "Professional, polished attire suitable for work or client meetings.",
        "date_night_dinner": "Stylish, flattering, elevated look suited for a nice dinner or night out.",
        "coffee_run_hangout": "Relaxed, stylish casual look fit for brunch, shopping, or meeting friends.",
        "gym_outdoor_errands": "Sporty or ultra-casual attire fit for workouts, travel, or quick errands.",
        "couch_pajama_mode": "Loungewear or sleepwear strictly meant for staying home.",
        "not_applicable": "No visible outfit is present in the image."
      }
    },
    "color_palette_vibe": {
      "type": "choice",
      "instructions": "Identify the dominant color scheme of the outfit. Return 'not_applicable' if no outfit is visible.",
      "criteria": {
        "all_black_dark_monochrome": "Dominated by black, charcoal, or deep dark tones.",
        "neutral_earth_tones": "Beige, white, cream, brown, olive, navy, or soft muted neutrals.",
        "pastel_soft_tones": "Light pink, baby blue, mint, lavender, or soft washed shades.",
        "bold_bright_vibrant": "High-saturation red, yellow, royal blue, emerald, or bright statement colors.",
        "heavy_print_pattern": "Dominated by florals, stripes, plaid, geometric, or graphic patterns.",
        "not_applicable": "No visible outfit is present in the image."
      }
    },
    "accessorizing_level": {
      "type": "choice",
      "instructions": "Evaluate visible accessories (watch, jewelry, sunglasses, belt, bag, scarf, headwear) and how much they elevate the outfit. Return 'not_applicable' if no outfit is visible.",
      "criteria": {
        "zero_accessories": "No visible watch, jewelry, or styling accessories.",
        "minimal_tasteful": "One or two subtle, well-chosen pieces (e.g., classic watch or simple earrings).",
        "well_accessorized": "Intentional layering of watch, jewelry, bag, belt, or eyewear that completes the look.",
        "over_accessorized": "Too many competing statement accessories fighting for attention.",
        "not_applicable": "No visible outfit is present in the image."
      }
    },
    "prep_time_estimate": {
      "type": "choice",
      "instructions": "Playfully estimate how long the wearer spent planning and putting together this outfit before stepping out. Return 'not_applicable' if no outfit is visible.",
      "criteria": {
        "rolled_out_of_bed_2_mins": "Grabbed the nearest clean clothes in under 2 minutes.",
        "effortless_10_mins": "Quick, reliable go-to outfit put together in about 10 minutes.",
        "thoughtful_30_mins": "Tried on a couple of combinations and coordinated colors carefully.",
        "full_production_1_hour_plus": "Planned days in advance with steamed fabric, matched accessories, and mirror checks.",
        "not_applicable": "No visible outfit is present in the image."
      }
    },
    "main_character_drip_verdict": {
      "type": "choice",
      "instructions": "Playfully judge the confidence and presence of the outfit. Does the wearer own the room in these clothes, or are the clothes wearing them? Return 'not_applicable' if no outfit is visible.",
      "criteria": {
        "stealing_the_spotlight": "Sharp, confident, head-turning look — easily the best-dressed person in the room.",
        "quiet_luxury_cool": "Understated, effortless taste that looks expensive without trying too hard.",
        "blending_into_the_crowd": "Safe, comfortable everyday clothes that neither impress nor offend.",
        "fashion_risk_taker": "Bold, experimental choices — high risk, high reward.",
        "not_applicable": "No visible outfit is present in the image."
      }
    },
    "wardrobe_personality": {
      "type": "choice",
      "instructions": "Based playfully on the outfit's silhouette, colors, and styling cues, what fashion archetype best describes the wearer? Return 'not_applicable' if no outfit is visible.",
      "criteria": {
        "classic_minimalist": "Clean lines, neutral colors, timeless staples — values quality over hype.",
        "trend_chaser_hypebeast": "Current silhouettes, statement sneakers, logos, or viral fashion pieces.",
        "comfort_first_pragmatist": "Soft fabrics, relaxed fit, practical layers — refuses to suffer for fashion.",
        "desi_traditionalist": "Gravitates toward crisp kurtas, eastern elegance, and cultural craftsmanship.",
        "corporate_sharp_shooter": "Structured collars, tailored fits, and authoritative presence.",
        "not_applicable": "No visible outfit is present in the image."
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
        'assets/template_samples/fit_check.jpg',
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
