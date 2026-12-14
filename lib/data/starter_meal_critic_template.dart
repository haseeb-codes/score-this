import 'dart:convert';

import '../models/decision_template.dart';

/// Default preloaded template for comprehensive food & meal photo evaluation
/// (17 mixed noul / score / choice questions covering visual appeal, nutrition,
/// spice, calories, and playful foodie vibes).
class StarterMealCriticTemplate {
  StarterMealCriticTemplate._();

  static const String templateId = 'starter_meal_critic';
  static const String templateName = 'Plate Critic & Food Vibe';
  static const String templateDescription =
      'Snap any meal, snack, or feast for an instant foodie verdict — scores appetizing appeal, healthiness, spice heat, calories, cheat-meal status, and your post-meal food-coma risk.';

  static const Map<String, String> _questionTitleOverrides = <String, String>{
    'spice_heat_level': 'Spice & Heat Level',
    'richness_oiliness': 'Richness & Oiliness',
    'post_meal_food_coma_risk': 'Post-Meal Food Coma Risk',
    'eaten_alone_or_with_company': 'Eaten Alone or with Company',
  };

  static const Map<String, String> _choiceLabelOverrides = <String, String>{
    'not_applicable': 'Not Applicable',
    'breakfast_brunch': 'Breakfast / Brunch',
    'main_meal_lunch_dinner': 'Main Meal (Lunch / Dinner)',
    'fast_food_street_food': 'Fast Food / Street Food',
    'dessert_sweet': 'Dessert / Sweet',
    'healthy_salad_bowl': 'Healthy Salad / Bowl',
    'pakistani_north_indian': 'Pakistani / North Indian',
    'fast_food_american': 'Fast Food / American',
    'italian_mediterranean': 'Italian / Mediterranean',
    'middle_eastern_arabic': 'Middle Eastern / Arabic',
    'continental_bakery': 'Continental / Bakery',
    'fusion_other': 'Fusion / Other',
    'dine_in_restaurant': 'Dine-In Restaurant',
    'takeout_delivery': 'Takeout / Delivery',
    'under_250_kcal': 'Under 250 kcal',
    'kcal_250_500': '250–500 kcal',
    'kcal_500_800': '500–800 kcal',
    'kcal_800_1200': '800–1,200 kcal',
    'over_1200_kcal': 'Over 1,200 kcal',
    'carb_heavy': 'Carb-Heavy',
    'protein_heavy': 'Protein-Heavy',
    'fat_oil_heavy': 'Fat / Oil-Heavy',
    'fiber_veggie_heavy': 'Fiber / Veggie-Heavy',
    'health_conscious_planner': 'Health-Conscious Planner',
    'late_night_snacker': 'Late-Night Snacker',
    'aesthetic_cafe_hopper': 'Aesthetic Café Hopper',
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
    "has_food": {
      "type": "noul",
      "instructions": "Does the image clearly show edible food or a prepared meal/drink as a primary subject?"
    },
    "food_clearly_visible": {
      "type": "noul",
      "instructions": "Is the food well-lit, in focus, and close enough to identify ingredients, portion size, and preparation style?"
    },
    "multiple_dishes": {
      "type": "noul",
      "instructions": "Does the image show two or more distinct dishes, plates, or courses rather than a single standalone item?"
    },
    "appetizing_appeal": {
      "type": "score",
      "instructions": "Rate the visual appetizing appeal of the food based on color contrast, freshness, plating neatness, moisture/gloss, and lighting.",
      "criteria": [
        "Unappetizing (1–2): messy, dry, burnt, or poorly lit presentation",
        "Below average (3–4): plain, bland, or careless plating",
        "Average everyday meal (5–6): looks decent and edible",
        "Very appetizing (7–8): vibrant colors, fresh texture, and inviting presentation",
        "Mouthwatering / Instagram-worthy (9–10): restaurant-grade plating, rich textures, and irresistible visual appeal"
      ]
    },
    "healthiness_score": {
      "type": "score",
      "instructions": "Rate the overall nutritional balance of the visible meal based on whole foods, vegetables, lean protein, fiber, and visible oil/sugar/deep-frying levels.",
      "criteria": [
        "Very unhealthy (1–2): heavily deep-fried, ultra-processed, or overloaded with sugar/saturated fat",
        "Somewhat unhealthy (3–4): high in refined carbs, oil, or heavy sauces with minimal vegetables",
        "Moderately balanced (5–6): mix of carbs, protein, and fats",
        "Healthy (7–8): nutrient-dense with visible vegetables, lean protein, and controlled oil",
        "Exceptionally clean and nutritious (9–10): whole, minimally processed ingredients rich in fiber, micronutrients, and lean protein"
      ]
    },
    "spice_heat_level": {
      "type": "score",
      "instructions": "Estimate the likely chili heat and spice intensity from visible cues: red chili oil/tadka, green chilies, chili flakes, dark masala gravy, or cayenne dusting.",
      "criteria": [
        "Completely mild / zero visible chili heat",
        "Lightly seasoned with subtle warmth",
        "Medium spice / standard everyday seasoning",
        "Noticeably spicy with visible chilies, masala, or chili oil",
        "Fiery / extra-hot with heavy chili load"
      ]
    },
    "richness_oiliness": {
      "type": "score",
      "instructions": "Rate how heavy, oily, creamy, or buttery the dish looks based on visible surface sheen, ghee/oil pooling, melted cheese, or thick cream sauces.",
      "criteria": [
        "Very light and clean: steamed, grilled, or raw with almost no visible oil or butter",
        "Lightly dressed: minimal oil or light sauce",
        "Moderate richness: standard home-cooked oil or sauce level",
        "Rich and indulgent: noticeable oil sheen, butter, cream, or cheese",
        "Ultra-heavy / decadent: dripping with oil, ghee, melted cheese, or deep-fried batter"
      ]
    },
    "meal_category": {
      "type": "choice",
      "instructions": "Classify the primary type of meal or food shown in the image. Return 'not_applicable' if no food is visible.",
      "criteria": {
        "breakfast_brunch": "Morning foods such as eggs, toast, paratha, pancakes, cereal, or chai/coffee breakfast.",
        "main_meal_lunch_dinner": "Savory plated meal, rice/roti dish, curry, grilled meat, pasta, or hearty bowl.",
        "fast_food_street_food": "Burgers, pizza, fries, shawarma, samosas, chaat, tacos, or fried street snacks.",
        "dessert_sweet": "Cake, ice cream, mithai, pastries, chocolate, or sweet treats.",
        "healthy_salad_bowl": "Fresh salad, smoothie bowl, fruit plate, or light grain/protein bowl.",
        "light_snack": "Chips, nuts, biscuits, sandwich, or small finger food.",
        "beverage_only": "Coffee, tea, juice, smoothie, or drink without solid food.",
        "not_applicable": "No edible food is visible in the image."
      }
    },
    "cuisine_style": {
      "type": "choice",
      "instructions": "Identify the closest culinary tradition or regional cuisine style based on ingredients, spices, bread/grain type, and plating. Return 'not_applicable' if no food is visible.",
      "criteria": {
        "pakistani_north_indian": "Biryani, karahi, nihari, dal, naan/roti, kebabs, or South Asian curries.",
        "fast_food_american": "Burgers, fried chicken, fries, hot dogs, or American diner food.",
        "italian_mediterranean": "Pizza, pasta, risotto, hummus, shawarma, or grilled Mediterranean platters.",
        "east_asian": "Noodles, ramen, sushi, stir-fry, dumplings, or fried rice.",
        "middle_eastern_arabic": "Mandi, kabsa, mezze, falafel, grilled meats with flatbread.",
        "continental_bakery": "Steaks, sandwiches, pastries, cakes, croissants, or café brunch.",
        "fusion_other": "Mixed fusion dish or another regional cuisine.",
        "not_applicable": "No edible food is visible in the image."
      }
    },
    "preparation_origin": {
      "type": "choice",
      "instructions": "Judge from the tableware, packaging, portion plating, and background setting whether this food is homemade, restaurant-served, or street/takeout food. Return 'not_applicable' if no food is visible.",
      "criteria": {
        "homemade": "Served on everyday home plates/bowls with casual home-style presentation.",
        "dine_in_restaurant": "Served on commercial restaurant tableware, slate, or café plating.",
        "takeout_delivery": "Served in disposable plastic, foil, cardboard boxes, or takeaway wrappers.",
        "street_food_stall": "Served on paper plates, steel trays, or street-vendor wrapping.",
        "not_applicable": "No edible food is visible in the image."
      }
    },
    "portion_size": {
      "type": "choice",
      "instructions": "Estimate the calorie/volume portion size visible in the frame relative to a single adult meal. Return 'not_applicable' if no food is visible.",
      "criteria": {
        "tiny_bite": "A small bite, single pastry, or light snack.",
        "regular_single_portion": "A standard single-person meal portion.",
        "generous_large_portion": "An oversized, extra-hungry single portion.",
        "feast_for_multiple_people": "A massive platter or multi-dish spread meant for sharing (or an extreme solo feast).",
        "not_applicable": "No edible food is visible in the image."
      }
    },
    "calorie_density_estimate": {
      "type": "choice",
      "instructions": "Estimate the approximate total calories visible on the main plate/serving based on food volume, fats, sugars, and starches. Return 'not_applicable' if no food is visible.",
      "criteria": {
        "under_250_kcal": "Very light snack, fruit, plain tea/coffee, or small side.",
        "kcal_250_500": "Light meal, small salad, two eggs with toast, or modest portion.",
        "kcal_500_800": "Standard full meal (plate of rice/curry, burger, or pasta).",
        "kcal_800_1200": "Heavy, rich meal with sides, fried items, or creamy sauces.",
        "over_1200_kcal": "Massive calorie bomb, large feast, or heavy dessert-plus-meal combo.",
        "not_applicable": "No edible food is visible in the image."
      }
    },
    "dominant_macronutrient": {
      "type": "choice",
      "instructions": "Identify which macronutrient dominates the visible dish based on primary ingredients. Return 'not_applicable' if no food is visible.",
      "criteria": {
        "carb_heavy": "Dominated by rice, bread, naan, pasta, potatoes, or pastries.",
        "protein_heavy": "Dominated by meat, chicken, fish, eggs, lentils, or paneer.",
        "fat_oil_heavy": "Dominated by deep-fried batter, heavy ghee/oil, cheese, or cream.",
        "fiber_veggie_heavy": "Dominated by leafy greens, raw/roasted vegetables, or fresh fruit.",
        "balanced_mix": "Evenly balanced combination of protein, carbs, and fats.",
        "not_applicable": "No edible food is visible in the image."
      }
    },
    "post_meal_food_coma_risk": {
      "type": "choice",
      "instructions": "Playfully predict how sleepy or sluggish the person will feel 30 minutes after finishing this meal based on carb load, portion size, and richness. Return 'not_applicable' if no food is visible.",
      "criteria": {
        "light_and_energized": "Clean, light meal — zero drowsiness, ready to run a marathon.",
        "mild_satisfaction": "Pleasantly full without heavy sluggishness.",
        "nap_territory": "Heavy carbs and richness — strong urge for a 2-hour afternoon nap.",
        "instant_food_coma": "Massive feast — immediate couch paralysis guaranteed.",
        "not_applicable": "No edible food is visible in the image."
      }
    },
    "cheat_meal_verdict": {
      "type": "choice",
      "instructions": "Judge whether this meal looks like strict fitness diet food or a full-blown cheat meal. Return 'not_applicable' if no food is visible.",
      "criteria": {
        "strict_gym_diet": "Clean protein and veggies — a nutritionist would applaud.",
        "everyday_balanced": "Normal everyday eating — neither diet food nor junk food.",
        "guilty_pleasure": "Indulgent treat, dessert, or fried snack.",
        "ultimate_cheat_meal": "Full-send cheat day masterpiece — calories do not count today.",
        "not_applicable": "No edible food is visible in the image."
      }
    },
    "eater_personality_vibe": {
      "type": "choice",
      "instructions": "Based playfully on the dish choice, plating, and setting, what kind of eater does this photo suggest? Return 'not_applicable' if no food is visible.",
      "criteria": {
        "health_conscious_planner": "Clean, portion-controlled, nutrient-focused meal.",
        "comfort_food_lover": "Hearty, nostalgic, rich, and deeply satisfying comfort dish.",
        "adventurous_foodie": "Bold spices, unique textures, or specialty restaurant dish.",
        "late_night_snacker": "Quick, indulgent fast food or messy snack.",
        "aesthetic_cafe_hopper": "Pretty, carefully photographed café plate or dessert.",
        "not_applicable": "No edible food is visible in the image."
      }
    },
    "eaten_alone_or_with_company": {
      "type": "choice",
      "instructions": "Infer from plate count, extra cutlery/glasses, and table setup whether the person is eating solo or sharing a meal with others. Return 'not_applicable' if no food is visible.",
      "criteria": {
        "solo_meal": "Single plate, single drink, or desk/couch setting suggesting solo dining.",
        "eating_with_company": "Multiple plates, shared platters, or extra glasses/hands visible across the table.",
        "unclear": "Cropped too tightly on the plate to tell.",
        "not_applicable": "No edible food is visible in the image."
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
        'assets/template_samples/meal_critic.jpg',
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
