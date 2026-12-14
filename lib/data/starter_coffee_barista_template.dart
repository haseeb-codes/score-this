import 'dart:convert';

import '../models/decision_template.dart';

/// Default preloaded template for coffee & café drink photo evaluation
/// (10 mixed noul / score / choice questions covering barista microfoam craft,
/// caffeine intensity, café aesthetic, drink type, and barista approval).
class StarterCoffeeBaristaTemplate {
  StarterCoffeeBaristaTemplate._();

  static const String templateId = 'starter_coffee_barista_judge';
  static const String templateName = 'Barista Judge & Coffee Vibe';
  static const String templateDescription =
      'Snap your espresso, iced latte, or café pour — scores barista microfoam craft, caffeine punch, café aesthetic, drink style, caffeine-urgency diagnosis, and whether the barista secretly judges your syrup.';

  static const Map<String, String> _questionTitleOverrides = <String, String>{
    'barista_craft_and_foam_score': 'Barista Craft & Foam Score',
    'roast_and_caffeine_intensity': 'Roast & Caffeine Intensity',
    'cafe_aesthetic_score': 'Café Aesthetic Score',
  };

  static const Map<String, String> _choiceLabelOverrides = <String, String>{
    'not_applicable': 'Not Applicable',
    'espresso_or_cortado': 'Espresso or Cortado',
    'latte_or_flat_white': 'Latte or Flat White',
    'americano_or_black_drip': 'Americano or Black Drip',
    'iced_latte_or_cold_brew': 'Iced Latte or Cold Brew',
    'frappe_mocha_sweet_specialty': 'Frappe / Mocha / Sweet Specialty',
    'third_wave_coffee_snob': 'Third-Wave Coffee Snob',
    'iced_coffee_in_winter_loyalist': 'Iced-Coffee-in-Winter Loyalist',
    'no_nonsense_black_coffee_pro': 'No-Nonsense Black Coffee Pro',
    'laptop_cafe_nomad': 'Laptop Café Nomad',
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
    'a',
  };

  static const String rawJson = r'''
{
  "questions": {
    "has_coffee": {
      "type": "noul",
      "instructions": "Does the image clearly show a cup, mug, glass, or takeaway cup of coffee (espresso, latte, cappuccino, iced coffee, black coffee, etc.) as a primary subject?"
    },
    "coffee_clearly_visible": {
      "type": "noul",
      "instructions": "Is the coffee surface, foam/crema, or layered glass clearly visible and well-lit?"
    },
    "has_latte_art": {
      "type": "noul",
      "instructions": "Is visible steamed-milk latte art (heart, rosetta, tulip, swan, or cocoa stencil) poured on top of the coffee?"
    },
    "barista_craft_and_foam_score": {
      "type": "score",
      "instructions": "Rate the visible barista craft based on microfoam silkiness, espresso crema richness, latte art symmetry, or clean ice/milk layering.",
      "criteria": [
        "Instant / office machine (1–2): bubbly dish-soap foam, watery surface, or flat instant coffee",
        "Basic home brew (3–4): simple everyday coffee with minimal crema or foam",
        "Solid café standard (5–6): smooth milk texture or clean dark brew",
        "Skilled barista pour (7–8): glossy microfoam, crisp latte art, or distinct espresso-milk marbling",
        "Specialty third-wave masterpiece (9–10): competition-grade rosetta/tulip art and velvety crema"
      ]
    },
    "roast_and_caffeine_intensity": {
      "type": "score",
      "instructions": "Estimate the apparent coffee strength and caffeine punch from the dark espresso color, shot-to-milk ratio, and cup size.",
      "criteria": [
        "Milkshake in disguise (1–2): mostly sweet milk, syrup, and whipped cream with a whisper of coffee",
        "Mild & creamy (3–4): gentle latte or milky everyday cup",
        "Balanced daily driver (5–6): classic cappuccino, flat white, or medium-roast drip",
        "Strong & bold (7–8): rich dark Americano, cortado, or double-shot brew",
        "Pure rocket fuel (9–10): straight dark espresso or cold brew concentrate"
      ]
    },
    "cafe_aesthetic_score": {
      "type": "score",
      "instructions": "Rate the visual aesthetic of the coffee setup (ceramic ware, table surface, lighting, pastry pairing, and composition).",
      "criteria": [
        "Chaotic commute cup (1–2): crumpled paper cup in a car or messy desk",
        "Casual everyday shot (3–4): normal kitchen counter or office mug",
        "Nice coffee break (5–6): clean presentation and decent natural light",
        "Instagram-ready café table (7–8): stylish ceramic cup, wooden/marble table, and great lighting",
        "Editorial coffee-book cover (9–10): effortless specialty-café minimalism and gallery-worthy framing"
      ]
    },
    "coffee_drink_type": {
      "type": "choice",
      "instructions": "Classify the visible coffee beverage based on cup size, foam thickness, milk ratio, and temperature. Return 'not_applicable' if no coffee is visible.",
      "criteria": {
        "espresso_or_cortado": "Small concentrated dark shot with golden crema or minimal silky milk.",
        "latte_or_flat_white": "Medium-to-large milk-forward coffee with thin glossy microfoam and/or latte art.",
        "cappuccino": "Thick, airy dome of foamed milk, often dusted with cocoa or cinnamon.",
        "americano_or_black_drip": "Large dark black coffee without milk (pour-over, French press, or Americano).",
        "iced_latte_or_cold_brew": "Chilled coffee served in a clear glass/cup over ice cubes with swirling milk or dark cold brew.",
        "frappe_mocha_sweet_specialty": "Blended iced coffee, whipped cream topping, chocolate/caramel drizzle, or dessert coffee.",
        "not_applicable": "No coffee is visible in the image."
      }
    },
    "caffeine_urgency_diagnosis": {
      "type": "choice",
      "instructions": "Playfully diagnose why the photographer needed this coffee right now based on drink strength, size, and setting. Return 'not_applicable' if no coffee is visible.",
      "criteria": {
        "emergency_life_support": "High caffeine dose — clearly running on 3 hours of sleep and pure willpower.",
        "productive_deep_work": "Steady focus fuel for coding, studying, or clearing an inbox.",
        "aesthetic_weekend_stroll": "Sipping slowly purely for the vibes and café atmosphere.",
        "sweet_treat_reward": "Less about caffeine, more about celebrating surviving the week.",
        "not_applicable": "No coffee is visible in the image."
      }
    },
    "coffee_drinker_archetype": {
      "type": "choice",
      "instructions": "Assign a playful coffee personality archetype based on the drink choice and presentation. Return 'not_applicable' if no coffee is visible.",
      "criteria": {
        "third_wave_coffee_snob": "Knows the single-origin altitude, roast date, and tasting notes by heart.",
        "iced_coffee_in_winter_loyalist": "Orders iced coffee regardless of freezing temperatures or rain.",
        "no_nonsense_black_coffee_pro": "Zero sugar, zero foam, zero small talk — strictly business.",
        "caramel_foam_sweet_tooth": "Treats coffee as a canvas for syrups, cold foam, and happiness.",
        "laptop_cafe_nomad": "Settles into a corner table for 4 hours with one latte and a charger.",
        "not_applicable": "No coffee is visible in the image."
      }
    },
    "barista_approval_verdict": {
      "type": "choice",
      "instructions": "Playfully judge what a specialty coffee barista would say upon seeing this cup. Return 'not_applicable' if no coffee is visible.",
      "criteria": {
        "nods_with_deep_respect": "Impeccable extraction, silky microfoam, and zero shortcuts.",
        "solid_daily_order": "Classic, reliable order with zero complaints.",
        "secretly_judging_the_syrup": "Smiles politely while pouring three pumps of caramel and extra whipped cream.",
        "needs_a_fresh_pour": "Looks like it sat on the counter for 20 minutes before the photo.",
        "not_applicable": "No coffee is visible in the image."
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
        'assets/template_samples/coffee_barista.jpg',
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
