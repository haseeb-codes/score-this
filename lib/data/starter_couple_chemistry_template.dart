import 'dart:convert';

import '../models/decision_template.dart';

/// Default preloaded template for couple chemistry & romantic dynamic reading
/// (13 mixed noul / score / choice questions covering spark, aesthetic match,
/// candid comfort, relationship stage, cat/dog person vibes, and playful
/// couple archetypes).
class StarterCoupleChemistryTemplate {
  StarterCoupleChemistryTemplate._();

  static const String templateId = 'starter_couple_chemistry';
  static const String templateName = 'Couple Chemistry & Spark Check';
  static const String templateDescription =
      'Upload a couple photo to read the spark — rates romantic chemistry, aesthetic match, candid comfort, relationship stage, cat-vs-dog person energy, who apologizes first, and your couple archetype.';

  static const Map<String, String> _questionTitleOverrides = <String, String>{
    'comfort_and_naturalness': 'Comfort & Naturalness',
    'who_takes_longer_to_get_ready': 'Who Takes Longer to Get Ready',
    'cat_person_vs_dog_person': 'Cat Person vs Dog Person',
  };

  static const Map<String, String> _choiceLabelOverrides = <String, String>{
    'not_applicable': 'Not Applicable',
    'new_crush_first_dates': 'New Crush / First Dates',
    'comfortable_long_term': 'Comfortable Long-Term',
    'ambiguous_just_friends': 'Ambiguous / Just Friends',
    'spontaneous_no_plan': 'Spontaneous / No Plan',
    'both_high_effort': 'Both High-Effort',
    'both_effortless_casual': 'Both Effortless / Casual',
    'golden_retriever_and_black_cat': 'Golden Retriever & Black Cat',
    'left_cat_right_dog': 'Left Cat Person / Right Dog Person',
    'left_dog_right_cat': 'Left Dog Person / Right Cat Person',
    'equally_love_both_or_neither': 'Equally Love Both or Neither',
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
    'it',
    'is',
  };

  static const String rawJson = r'''
{
  "questions": {
    "two_people_present": {
      "type": "noul",
      "instructions": "Does the image clearly show two primary people side-by-side or together in the frame?"
    },
    "faces_clearly_visible": {
      "type": "noul",
      "instructions": "Are both people's faces sharply in focus, adequately lit, and unobstructed enough to read their facial expressions and eye direction?"
    },
    "physical_affection_visible": {
      "type": "noul",
      "instructions": "Are the two people visibly touching (holding hands, arm around waist/shoulder, leaning heads together, or hugging) rather than standing apart?"
    },
    "overall_chemistry_score": {
      "type": "score",
      "instructions": "Rate the overall romantic chemistry and emotional warmth visible between the two people based on body proximity, head tilt toward each other, relaxed posture, and shared expression.",
      "criteria": [
        "Zero chemistry (1–2): stiff, distant, or awkward spacing with disconnected expressions",
        "Mild warmth (3–4): polite or casual closeness, more like acquaintances",
        "Sweet and comfortable (5–6): relaxed, warm, and naturally comfortable together",
        "Strong romantic spark (7–8): affectionate leaning, genuine smiles, and clear emotional connection",
        "Electric power couple (9–10): effortless intimacy, magnetic warmth, and undeniable romantic chemistry"
      ]
    },
    "aesthetic_match_score": {
      "type": "score",
      "instructions": "Rate how visually complementary the couple looks together in terms of outfit coordination, grooming polish, and overall visual harmony.",
      "criteria": [
        "Mismatched vibe (1–2): completely clashing outfits or vastly different levels of dressing up",
        "Casual contrast (3–4): somewhat different styles that feel accidental",
        "Pleasant everyday match (5–6): comfortable, natural pairing",
        "Well-coordinated couple (7–8): complementary color palettes, styling, and visual balance",
        "Editorial / magazine-cover match (9–10): effortlessly synchronized styling, posture, and visual symmetry"
      ]
    },
    "comfort_and_naturalness": {
      "type": "score",
      "instructions": "Evaluate whether the couple's pose looks genuinely candid and relaxed versus stiff, forced, or overly staged for the camera.",
      "criteria": [
        "Very stiff or awkward: tense shoulders, forced smiles, or uncomfortable distance",
        "Slightly posed: polite camera-ready posture with mild tension",
        "Normal everyday photo: relaxed enough for a standard couple snapshot",
        "Naturally comfortable: easy posture, genuine smiles, and effortless closeness",
        "Pure candid magic: completely unguarded, natural, and deeply at ease with each other"
      ]
    },
    "relationship_stage_vibe": {
      "type": "choice",
      "instructions": "Estimate the romantic stage or dynamic suggested by their body language, comfort level, and styling. Return 'not_applicable' if two people are not visible.",
      "criteria": {
        "new_crush_first_dates": "Excited, slightly nervous energy with dressed-up styling and bright smiles.",
        "honeymoon_phase": "High physical affection, starry-eyed closeness, and inseparable energy.",
        "comfortable_long_term": "Deeply relaxed, effortless closeness with zero need to perform for the camera.",
        "married_power_duo": "Polished, synchronized, established partnership vibe.",
        "ambiguous_just_friends": "Spacing and posture look more like platonic friends or siblings.",
        "not_applicable": "Two people are not clearly visible in the image."
      }
    },
    "who_is_more_obsessed": {
      "type": "choice",
      "instructions": "Playfully compare head lean, body angle, and gaze warmth between the person on the left and the person on the right. Who looks more visibly smitten or obsessed with the other? Return 'not_applicable' if two people are not visible.",
      "criteria": {
        "left_person_more_smitten": "The person on the left is leaning in more or looking noticeably more smitten.",
        "right_person_more_smitten": "The person on the right is leaning in more or looking noticeably more smitten.",
        "equally_obsessed": "Both look equally head-over-heels for each other.",
        "both_playing_it_cool": "Both are keeping a cool, composed expression.",
        "not_applicable": "Two people are not clearly visible in the image."
      }
    },
    "who_planned_the_date": {
      "type": "choice",
      "instructions": "Based playfully on outfit effort, grooming, and enthusiastic expression, who looks like the one who planned the outing and picked the spot? Return 'not_applicable' if two people are not visible.",
      "criteria": {
        "left_person": "The person on the left looks like the thoughtful date planner.",
        "right_person": "The person on the right looks like the thoughtful date planner.",
        "joint_effort": "Both look equally invested and coordinated.",
        "spontaneous_no_plan": "Looks like a completely spontaneous, unplanned moment.",
        "not_applicable": "Two people are not clearly visible in the image."
      }
    },
    "who_takes_longer_to_get_ready": {
      "type": "choice",
      "instructions": "Compare hair styling, makeup/beard grooming, outfit layering, and accessories. Who clearly spent more time getting ready for this photo? Return 'not_applicable' if two people are not visible.",
      "criteria": {
        "left_person": "The person on the left clearly spent more time on hair, outfit, and grooming.",
        "right_person": "The person on the right clearly spent more time on hair, outfit, and grooming.",
        "both_high_effort": "Both put serious time and effort into their look.",
        "both_effortless_casual": "Both kept it quick and casual.",
        "not_applicable": "Two people are not clearly visible in the image."
      }
    },
    "who_apologizes_first": {
      "type": "choice",
      "instructions": "Playfully judge from warmth of expression, eye softness, and approachable demeanor who is softer-hearted and more likely to apologize first after a minor argument. Return 'not_applicable' if two people are not visible.",
      "criteria": {
        "left_person": "The person on the left looks softer-hearted and more likely to apologize first.",
        "right_person": "The person on the right looks softer-hearted and more likely to apologize first.",
        "both_stubborn": "Both look playfully stubborn — neither backs down easily.",
        "both_peacemakers": "Both look warm, gentle, and quick to make peace.",
        "not_applicable": "Two people are not clearly visible in the image."
      }
    },
    "couple_archetype": {
      "type": "choice",
      "instructions": "Assign a playful couple archetype based on contrasting or matching energies, expressions, and styling. Return 'not_applicable' if two people are not visible.",
      "criteria": {
        "golden_retriever_and_black_cat": "One is bright, bubbly, and expressive while the other is cool, calm, and understated.",
        "two_golden_retrievers": "Both are beaming with high energy, big smiles, and sunshine vibes.",
        "stylish_power_couple": "Sharp outfits, confident posture, and high-achieving aesthetic.",
        "cozy_best_friends": "Warm, playful, low-key energy — clearly best friends first.",
        "hopeless_romantics": "Soft, affectionate, movie-poster romantic energy.",
        "not_applicable": "Two people are not clearly visible in the image."
      }
    },
    "cat_person_vs_dog_person": {
      "type": "choice",
      "instructions": "Based playfully on their visible warmth, bubbly openness, cool composure, and styling, does this couple seem more interested in cats, dogs, or one of each? Return 'not_applicable' if two people are not visible.",
      "criteria": {
        "both_dog_people": "Both seem like enthusiastic dog lovers who would adopt a playful pup together.",
        "both_cat_people": "Both seem like cozy, low-key cat lovers who prefer quiet nights in with a cat.",
        "left_cat_right_dog": "The person on the left seems like the cat person while the person on the right seems like the dog person.",
        "left_dog_right_cat": "The person on the left seems like the dog person while the person on the right seems like the cat person.",
        "equally_love_both_or_neither": "Hard to tell — they could easily love both pets or neither.",
        "not_applicable": "Two people are not clearly visible in the image."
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
        'assets/template_samples/couple_chemistry.jpg',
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
