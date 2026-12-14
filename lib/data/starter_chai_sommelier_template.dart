import 'dart:convert';

import '../models/decision_template.dart';

/// Default preloaded template for tea & chai photo evaluation
/// (11 mixed noul / score / choice questions covering brew strength, froth/malai,
/// coziness, tea style, vessel vibe, mood, and chai-lover archetype).
class StarterChaiSommelierTemplate {
  StarterChaiSommelierTemplate._();

  static const String templateId = 'starter_chai_sommelier';
  static const String templateName = 'Chai Critic & Tea Brew Verdict';
  static const String templateDescription =
      'Snap your cup of chai, kahwa, or tea — rates kadak brew strength, dhaba-grade malai froth, rainy-day coziness, vessel vibe, sweetness guess, and your tea-lover archetype.';

  static const Map<String, String> _questionTitleOverrides = <String, String>{
    'has_snacks_or_biscuits': 'Has Snacks or Biscuits',
    'brew_strength_and_color_score': 'Brew Strength & Color Score',
    'froth_and_creaminess_score': 'Froth & Creaminess Score',
    'coziness_and_aesthetic_score': 'Coziness & Aesthetic Score',
    'sugar_and_sweetness_guess': 'Sugar & Sweetness Guess',
  };

  static const Map<String, String> _choiceLabelOverrides = <String, String>{
    'not_applicable': 'Not Applicable',
    'doodh_patti_karak_chai': 'Doodh Patti / Karak Chai',
    'green_tea_kahwa': 'Green Tea / Kahwa',
    'black_tea_lemon_tea': 'Black Tea / Lemon Tea',
    'iced_tea_boba': 'Iced Tea / Boba',
    'clay_kulhad_or_dhaba_glass': 'Clay Kulhad or Dhaba Glass',
    'clear_glass_or_teapot': 'Clear Glass or Teapot',
    'strictly_sugar_free': 'Strictly Sugar-Free',
    'evening_gup_shup_session': 'Evening Gup-Shup Session',
    'rainy_weather_main_character': 'Rainy-Weather Main Character',
    'late_night_overthinking': 'Late-Night Overthinking',
    'biscuit_dipping_strategist': 'Biscuit-Dipping Strategist',
    'five_cups_a_day_legend': 'Five-Cups-a-Day Legend',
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
    "has_tea": {
      "type": "noul",
      "instructions": "Does the image clearly show a cup, mug, glass, kulhad, or teapot of tea or chai as a primary subject?"
    },
    "tea_clearly_visible": {
      "type": "noul",
      "instructions": "Is the tea liquid surface, color, froth/malai, and cup/glass clearly visible and well-lit?"
    },
    "has_snacks_or_biscuits": {
      "type": "noul",
      "instructions": "Are tea-time accompaniments (biscuits, rusk/cake rusk, samosas, pakoras, or pastries) visible alongside the tea?"
    },
    "brew_strength_and_color_score": {
      "type": "score",
      "instructions": "Rate the visual brew strength and tea-to-milk ratio from the liquid color (pale milky beige vs. deep rich terracotta/amber).",
      "criteria": [
        "Hot milk with a hint of tea (1–2): extremely pale, almost white or watery beige",
        "Mild & light (3–4): soft creamy tan with gentle tea color",
        "Balanced everyday brew (5–6): warm golden-brown milk tea or clear amber black/green tea",
        "Strong & kadak (7–8): deep rich caramel-terracotta color with bold tea body",
        "Ultra-kadak rocket fuel (9–10): intense dark mahogany-copper brew that wakes up the soul"
      ]
    },
    "froth_and_creaminess_score": {
      "type": "score",
      "instructions": "Rate the visible richness, foam, bubbles, or cream layer (malai) on top of the tea.",
      "criteria": [
        "Flat & thin: watery surface with zero bubbles or creaminess",
        "Light surface sheen: minimal bubbles, light milk texture",
        "Smooth everyday cup: pleasant creamy body",
        "Rich & frothy: visible aerated bubbles or thick velvety texture",
        "Dhaba-grade perfection: thick layer of malai or frothy aerated foam on top"
      ]
    },
    "coziness_and_aesthetic_score": {
      "type": "score",
      "instructions": "Rate the overall visual warmth, steam/lighting atmosphere, and aesthetic comfort of the tea photo.",
      "criteria": [
        "Rushed desk cup (1–2): harsh fluorescent lighting, stained mug, or cluttered background",
        "Everyday routine cup (3–4): casual home or office snapshot",
        "Pleasant tea break (5–6): neat cup and warm inviting look",
        "Cozy & soothing (7–8): great lighting, charming cup/kulhad, and relaxing vibe",
        "Rainy-day poetry (9–10): cinematic steam, golden light, and peak cozy perfection"
      ]
    },
    "tea_style": {
      "type": "choice",
      "instructions": "Classify the visible type of tea based on color, transparency, vessel, and toppings. Return 'not_applicable' if no tea is visible.",
      "criteria": {
        "doodh_patti_karak_chai": "Rich, thick South Asian milk tea simmered to a deep caramel-brown hue.",
        "everyday_milk_tea": "Classic light-to-medium brown tea with milk.",
        "kashmiri_pink_chai": "Distinctive pastel pink creamy tea, often topped with crushed pistachios/almonds.",
        "green_tea_kahwa": "Clear pale gold, greenish, or amber herbal/green tea without milk (often with cardamom or lemon).",
        "black_tea_lemon_tea": "Clear deep amber or reddish-brown tea without milk.",
        "iced_tea_boba": "Cold tea served over ice, with fruit slices or tapioca pearls.",
        "not_applicable": "No tea is visible in the image."
      }
    },
    "vessel_vibe": {
      "type": "choice",
      "instructions": "Identify the cup or container holding the tea. Return 'not_applicable' if no tea is visible.",
      "criteria": {
        "clay_kulhad_or_dhaba_glass": "Traditional terracotta clay cup (kulhad) or small thick roadside glass.",
        "classic_porcelain_teacup": "Delicate ceramic teacup with saucer or fine bone china.",
        "cozy_everyday_mug": "Standard ceramic home or office mug.",
        "paper_disposable_cup": "Takeaway paper or styrofoam cup.",
        "clear_glass_or_teapot": "Modern transparent glass mug or brewed teapot setup.",
        "not_applicable": "No tea is visible in the image."
      }
    },
    "sugar_and_sweetness_guess": {
      "type": "choice",
      "instructions": "Playfully guess the sweetness level of this cup based on vessel style, richness, and overall tea vibe. Return 'not_applicable' if no tea is visible.",
      "criteria": {
        "strictly_sugar_free": "Clean, disciplined cup — zero sugar, pure tea flavor.",
        "lightly_sweetened": "Balanced half-spoon sweetness that lets the tea leaves shine.",
        "classic_sweet_chai": "Proper sweet comfort cup that hits the spot.",
        "dessert_in_a_cup": "Thick, syrupy, sweet enough to count as a full dessert.",
        "not_applicable": "No tea is visible in the image."
      }
    },
    "tea_moment_mood": {
      "type": "choice",
      "instructions": "Playfully infer what life moment the photographer is currently having based on the tea and background. Return 'not_applicable' if no tea is visible.",
      "criteria": {
        "morning_engine_starter": "First cup of the day — do not speak to the drinker until this is finished.",
        "office_survival_break": "Laptop or desk nearby — fueled by deadlines and chai.",
        "evening_gup_shup_session": "Relaxed catch-up mood, biscuits nearby, zero rush.",
        "rainy_weather_main_character": "Window view, cozy lighting, and peak nostalgic mood.",
        "late_night_overthinking": "Quiet night cup keeping company during late-night work or thoughts.",
        "not_applicable": "No tea is visible in the image."
      }
    },
    "chai_personality_archetype": {
      "type": "choice",
      "instructions": "Assign a playful tea-lover personality title based on brew strength and presentation. Return 'not_applicable' if no tea is visible.",
      "criteria": {
        "karak_purist": "Accepts nothing weaker than deep terracotta-colored strong chai.",
        "biscuit_dipping_strategist": "Calculates exact 2.5-second biscuit dunk timing without structural collapse.",
        "aesthetic_tea_connoisseur": "Appreciates delicate teaware, floral notes, and peaceful presentation.",
        "five_cups_a_day_legend": "Bloodstream is officially 60% tea at this point.",
        "not_applicable": "No tea is visible in the image."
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
        'assets/template_samples/chai_sommelier.jpg',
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
