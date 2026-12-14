import 'dart:convert';

import '../models/decision_template.dart';

/// Default preloaded template for pizza photo inspection & playful verdict
/// (14 mixed noul / score / choice questions covering cheese melt, crust bake,
/// toppings, pineapple detection, and crust fate).
class StarterPizzaJudgeTemplate {
  StarterPizzaJudgeTemplate._();

  static const String templateId = 'starter_pizza_judge';
  static const String templateName = 'Pizza Judge & Crust Verdict';
  static const String templateDescription =
      'Put any slice or whole pie on trial — rates cheese melt, wood-fired crust bake, grease levels, pineapple controversy, crust-bone survival odds, and whether you should guard the box.';

  static const Map<String, String> _questionTitleOverrides = <String, String>{
    'whole_pizza_or_slice': 'Whole Pizza or Slice',
    'cheese_pull_and_melt_score': 'Cheese Pull & Melt Score',
  };

  static const Map<String, String> _choiceLabelOverrides = <String, String>{
    'not_applicable': 'Not Applicable',
    'neapolitan_artisan': 'Neapolitan / Artisan',
    'new_york_thin_crust': 'New York Thin Crust',
    'pan_deep_dish': 'Pan / Deep Dish',
    'flatbread_square': 'Flatbread / Square',
    'classic_margherita_cheese': 'Classic Margherita / Cheese',
    'pepperoni_cured_meat': 'Pepperoni / Cured Meat',
    'chicken_tikka_bbq': 'Chicken Tikka / BBQ',
    'meat_lovers_supreme': 'Meat Lovers / Supreme',
    'controversial_pineapple_sweet': 'Controversial Pineapple / Sweet',
    'white_or_pesto_base': 'White or Pesto Base',
    'delivery_chain_box': 'Delivery Chain Box',
    'frozen_reheated': 'Frozen / Reheated',
    'pineapple_free': 'Pineapple-Free',
    'purist_traditionalist': 'Purist / Traditionalist',
    'rebel_wildcard': 'Rebel / Wildcard',
  };

  static const Set<String> _lowercaseWords = <String>{
    'of',
    'or',
    'vs',
    'and',
    'the',
    'for',
    'with',
  };

  static const String rawJson = r'''
{
  "questions": {
    "has_pizza": {
      "type": "noul",
      "instructions": "Does the image clearly show pizza (a whole pie, slice, flatbread pizza, or calzone) as a primary subject?"
    },
    "pizza_clearly_visible": {
      "type": "noul",
      "instructions": "Is the pizza unobstructed, well-lit, and close enough to inspect the crust, cheese melt, sauce, and toppings?"
    },
    "whole_pizza_or_slice": {
      "type": "noul",
      "instructions": "Is a full, intact (or mostly intact) whole pizza visible rather than just one or two isolated slices?"
    },
    "cheese_pull_and_melt_score": {
      "type": "score",
      "instructions": "Rate the visual quality of the cheese melt based on coverage, bubbling, golden-brown blistering, and gooey texture.",
      "criteria": [
        "Dry or unmelted (1–2): sparse, rubbery, or barely melted cheese",
        "Basic melt (3–4): standard flat melt with little browning",
        "Good coverage (5–6): evenly melted cheese with decent coverage",
        "Rich and bubbly (7–8): thick, glossy melted cheese with golden blistered spots",
        "Supreme cheese heaven (9–10): bubbling, caramelized cheese blanket with epic gooey stretch"
      ]
    },
    "crust_bake_quality": {
      "type": "score",
      "instructions": "Evaluate the crust bake quality based on puff/rise, golden color, wood-fired leopard spotting or crispness, and absence of raw dough or heavy burning.",
      "criteria": [
        "Underbaked or burnt (1–2): pale raw-looking dough or severely charred black crust",
        "Mediocre crust (3–4): flat, dense, or soggy-looking crust",
        "Decent everyday crust (5–6): properly cooked standard crust",
        "Artisan bake (7–8): well-risen, airy crust with crisp golden-brown edges",
        "Masterpiece crust (9–10): blistered wood-fired char, airy cornicione, and crisp golden underside"
      ]
    },
    "topping_generosity": {
      "type": "score",
      "instructions": "Rate how generously and evenly the toppings (meats, vegetables, herbs, extra cheese) are distributed across the pizza.",
      "criteria": [
        "Barely any toppings (1–2): mostly bare sauce or empty crust",
        "Light toppings (3–4): sparse toppings with large empty gaps",
        "Balanced standard load (5–6): normal restaurant topping distribution",
        "Generously loaded (7–8): abundant, well-distributed toppings in every bite",
        "Overloaded feast (9–10): edge-to-edge mountain of toppings"
      ]
    },
    "greasiness_level": {
      "type": "score",
      "instructions": "Rate how oily or greasy the pizza looks based on orange oil pooling on top of the cheese, pepperoni grease cups, or oil-soaked box/plate.",
      "criteria": [
        "Very clean / minimal oil: dry surface with almost no visible grease",
        "Light sheen: natural mild cheese oil",
        "Moderate grease: typical takeaway pizza oil level",
        "Noticeably greasy: visible pools of oil on cheese and toppings",
        "Maximum grease drip: heavy oil puddles requiring a napkin blot"
      ]
    },
    "pizza_style": {
      "type": "choice",
      "instructions": "Identify the closest pizza style based on crust thickness, edge puff, shape, and baking cues. Return 'not_applicable' if no pizza is visible.",
      "criteria": {
        "neapolitan_artisan": "Thin center with puffy, blistered wood-fired edges (cornicione) and fresh mozzarella/basil.",
        "new_york_thin_crust": "Large, wide, foldable thin-crust slices with even golden cheese.",
        "pan_deep_dish": "Thick, fluffy pan crust or high-walled Chicago/Detroit-style deep dish.",
        "stuffed_crust": "Thick outer rim visibly stuffed with cheese or fillings.",
        "desi_fusion_pizza": "Thick spiced crust loaded with chicken tikka, fajita, seekh kebab, green chilies, or creamy mayo drizzle.",
        "flatbread_square": "Rectangular flatbread, pinsa, or thin crispy tavern-style cut.",
        "not_applicable": "No pizza is visible in the image."
      }
    },
    "topping_profile": {
      "type": "choice",
      "instructions": "Classify the primary topping profile visible on the pizza. Return 'not_applicable' if no pizza is visible.",
      "criteria": {
        "classic_margherita_cheese": "Cheese, tomato sauce, and basil/herbs only — no meats or heavy veggies.",
        "pepperoni_cured_meat": "Dominated by pepperoni, salami, or cured meat slices.",
        "chicken_tikka_bbq": "Dominated by grilled/spiced chicken pieces, tikka, or BBQ chicken.",
        "meat_lovers_supreme": "Heavy mix of multiple meats (chicken, beef, pepperoni, sausage) with or without veggies.",
        "veggie_loaded": "Dominated by bell peppers, onions, mushrooms, olives, corn, or jalapeños.",
        "controversial_pineapple_sweet": "Visibly includes pineapple chunks (Hawaiian) or sweet/savory fruit toppings.",
        "white_or_pesto_base": "Creamy garlic/alfredo white sauce or green pesto base instead of red tomato sauce.",
        "not_applicable": "No pizza is visible in the image."
      }
    },
    "source_type": {
      "type": "choice",
      "instructions": "Infer from the box, plate, slice cut uniformity, and crust shape whether this is a chain delivery pizza, artisan pizzeria pie, homemade pizza, or frozen store-bought pizza. Return 'not_applicable' if no pizza is visible.",
      "criteria": {
        "delivery_chain_box": "In a cardboard delivery box with uniform commercial slices (Domino's, Pizza Hut, Papa John's style).",
        "artisan_pizzeria": "Served on a wooden peel, metal tray, or restaurant plate with rustic hand-stretched crust.",
        "homemade": "Baked on a home baking sheet/stone with irregular hand-shaped crust.",
        "frozen_reheated": "Uniform circular disc with factory-diced toppings typical of frozen supermarket pizza.",
        "not_applicable": "No pizza is visible in the image."
      }
    },
    "pineapple_controversy_detector": {
      "type": "choice",
      "instructions": "Inspect the toppings specifically for yellow pineapple chunks. Return 'not_applicable' if no pizza is visible.",
      "criteria": {
        "pineapple_detected": "Pineapple is present — instant internet debate triggered.",
        "pineapple_free": "Zero pineapple detected — safe for pizza purists.",
        "not_applicable": "No pizza is visible in the image."
      }
    },
    "crust_fate_prediction": {
      "type": "choice",
      "instructions": "Playfully predict whether the person eating this pizza will eat the outer crust bones or leave them behind on the plate, based on how appetizing, golden, or stuffed the crust looks. Return 'not_applicable' if no pizza is visible.",
      "criteria": {
        "crust_eaten_first": "Stuffed or garlic-buttered perfection — people might eat the crust first.",
        "zero_leftovers": "Crispy, airy, and golden — not a single crumb will survive.",
        "crust_bones_left_behind": "Dry, thick, or plain outer edge — high chance of leftover crust pile.",
        "needs_garlic_dip": "Looks decent, but definitely requires a garlic mayo or marinara dip to finish.",
        "not_applicable": "No pizza is visible in the image."
      }
    },
    "slice_sharing_verdict": {
      "type": "choice",
      "instructions": "Based playfully on how delicious and tempting the pizza looks, judge whether the photographer will actually share it with friends or guard the box. Return 'not_applicable' if no pizza is visible.",
      "criteria": {
        "guard_with_your_life": "Too good to share — pretend you already ate it all.",
        "share_reluctantly": "Give away one small slice to be polite, keep the rest.",
        "party_sharing_pie": "Large, crowd-pleasing pie built for sharing with friends.",
        "not_applicable": "No pizza is visible in the image."
      }
    },
    "pizza_personality_vibe": {
      "type": "choice",
      "instructions": "Based playfully on the pizza style and topping choices, what kind of pizza lover does this order reveal? Return 'not_applicable' if no pizza is visible.",
      "criteria": {
        "purist_traditionalist": "Simple cheese, Margherita, or classic pepperoni — respects the fundamentals.",
        "maximalist_carnivore": "Loaded meats, extra cheese, and stuffed crust — more is always better.",
        "spice_chaser": "Loaded with jalapeños, green chilies, or spicy tikka — lives for the heat.",
        "aesthetic_foodie": "Artisan wood-fired pie photographed for the feed before the first bite.",
        "rebel_wildcard": "Pineapple, sweet corn, or unconventional fusion toppings — fears no judgment.",
        "not_applicable": "No pizza is visible in the image."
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
        'assets/template_samples/pizza_judge.jpg',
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
