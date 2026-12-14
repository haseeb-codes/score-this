import 'dart:convert';

import '../models/decision_template.dart';

/// Default preloaded template for playful palmistry & open-palm reading
/// (14 mixed noul / score / choice questions covering Heart, Head, Life, and
/// Fate lines, elemental hand shape, mounts, and fortune-teller archetypes).
class StarterPalmReaderTemplate {
  StarterPalmReaderTemplate._();

  static const String templateId = 'starter_palm_reader';
  static const String templateName = 'Palm Reader & Destiny Lines';
  static const String templateDescription =
      'Hold up your open palm for a playful palmistry reading — traces your Heart, Head, Life, and Fate lines, elemental hand shape, mounts, destiny archetype, and a witty fortune-teller verdict.';

  static const Map<String, String> _questionTitleOverrides = <String, String>{
    'line_depth_and_clarity_score': 'Line Depth & Clarity Score',
    'index_vs_ring_finger_ratio': 'Index vs Ring Finger Ratio',
  };

  static const Map<String, String> _choiceLabelOverrides = <String, String>{
    'not_applicable': 'Not Applicable',
    'simian_merged_crease': 'Simian / Merged Crease',
    'straight_and_level': 'Straight & Level',
    'short_and_crisp': 'Short & Crisp',
    'chained_or_double_lined': 'Chained or Double-Lined',
    'the_heart_on_sleeve_romantic': 'The Heart-on-Sleeve Romantic',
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
    'from',
    'on',
  };

  static const String rawJson = r'''
{
  "questions": {
    "has_open_palm": {
      "type": "noul",
      "instructions": "Does the image clearly show the open inner palm of a human hand with fingers extended?"
    },
    "palm_lines_clearly_visible": {
      "type": "noul",
      "instructions": "Is the palm sharply in focus, well-lit, and close enough to trace the major palmar creases (heart line, head line, life line, and fate line)?"
    },
    "has_distinct_fate_line": {
      "type": "noul",
      "instructions": "Is a vertical crease (the Fate / Saturn line) visibly running up the center of the palm toward the middle finger?"
    },
    "line_depth_and_clarity_score": {
      "type": "score",
      "instructions": "Rate how deep, crisp, and unbroken the primary palmar lines (Heart, Head, and Life lines) appear.",
      "criteria": [
        "Very faint or fragmented (1–2): shallow, wispy, or heavily broken creases",
        "Light and fine (3–4): thin, delicate lines with many fine cross-hatchings",
        "Moderate everyday definition (5–6): clearly visible standard palm creases",
        "Deep and well-etched (7–8): bold, continuous, cleanly carved primary lines",
        "Masterwork clarity (9–10): remarkably deep, uninterrupted, textbook palm lines"
      ]
    },
    "palmar_grid_complexity_score": {
      "type": "score",
      "instructions": "Rate the density of secondary lines, branches, and fine cross-lines across the palm (ranging from minimal clean lines to a dense, intricate web of creases).",
      "criteria": [
        "Ultra-minimalist palm (1–2): only 3 or 4 clean lines with smooth skin in between",
        "Simple and uncluttered (3–4): few secondary branches or fine lines",
        "Balanced line network (5–6): normal mix of major creases and minor lines",
        "Intricate and detailed (7–8): many fine lines, forks, and branches across the mounts",
        "Highly complex web (9–10): densely crisscrossed palm packed with fine lines"
      ]
    },
    "mount_prominence_score": {
      "type": "score",
      "instructions": "Evaluate the fullness and cushioning of the fleshy pads (mounts) at the base of the thumb (Mount of Venus) and below the fingers.",
      "criteria": [
        "Flat and lean (1–2): thin palm with minimal fleshy padding on the mounts",
        "Slightly sculpted (3–4): firm, low-profile mounts",
        "Balanced fullness (5–6): healthy, moderate cushioning across the palm",
        "Well-developed mounts (7–8): noticeably padded, resilient palm cushions",
        "Highly prominent mounts (9–10): very full, sculpted, high-energy mounts especially at the thumb base"
      ]
    },
    "which_hand_shown": {
      "type": "choice",
      "instructions": "Identify whether the open palm shown belongs to the left hand or the right hand (accounting for thumb position). Return 'not_applicable' if no open palm is visible.",
      "criteria": {
        "left_hand": "Open left palm (thumb on the left when fingers point up).",
        "right_hand": "Open right palm (thumb on the right when fingers point up).",
        "both_hands": "Both left and right palms are shown side-by-side.",
        "not_applicable": "No open palm is visible in the image."
      }
    },
    "elemental_hand_shape": {
      "type": "choice",
      "instructions": "Classify the hand using traditional palmistry's four elemental shapes based on palm width-to-length ratio and finger length. Return 'not_applicable' if no open palm is visible.",
      "criteria": {
        "earth_hand": "Square palm with short, sturdy fingers and few deep lines — grounded and practical.",
        "air_hand": "Square or rectangular palm with long, slender fingers — analytical, curious, and communicative.",
        "fire_hand": "Long rectangular palm with short, energetic fingers — bold, passionate, and action-oriented.",
        "water_hand": "Long oval palm with long, graceful fingers and many fine lines — intuitive, creative, and empathetic.",
        "not_applicable": "No open palm is visible in the image."
      }
    },
    "heart_line_style": {
      "type": "choice",
      "instructions": "Trace the uppermost horizontal crease (Heart Line) running from under the pinky toward the index/middle finger. Return 'not_applicable' if no open palm is visible.",
      "criteria": {
        "curved_upward_to_index": "Curves high up toward the index finger (Jupiter mount) — idealistic and openly romantic.",
        "curved_toward_middle_finger": "Curves smoothly toward the base of the middle finger (Saturn mount) — balanced and selective in love.",
        "straight_horizontal": "Runs straight across the upper palm — rational, steady, and practical in relationships.",
        "forked_or_branched_end": "Splits into a distinct two- or three-pronged fork at the end — warm, adaptable, and expressive.",
        "simian_merged_crease": "Heart and Head lines merge into a single horizontal crease across the palm.",
        "not_applicable": "No open palm is visible in the image."
      }
    },
    "head_line_style": {
      "type": "choice",
      "instructions": "Trace the middle horizontal crease (Head Line) starting between the thumb and index finger and moving across the palm. Return 'not_applicable' if no open palm is visible.",
      "criteria": {
        "straight_and_level": "Runs straight across the palm — logical, structured, and analytical thinker.",
        "gently_sloping_downward": "Curves smoothly downward toward the lower outer palm (Luna mount) — imaginative, creative, and intuitive.",
        "steeply_curved_downward": "Dips deeply toward the wrist/outer edge — vivid imagination and artistic depth.",
        "short_and_crisp": "Ends around the middle of the palm — fast, decisive, and action-focused thinker.",
        "separated_from_life_line": "Starts with a clear gap above the Life Line — independent, bold, and free-spirited.",
        "not_applicable": "No open palm is visible in the image."
      }
    },
    "life_line_arc": {
      "type": "choice",
      "instructions": "Inspect the curve of the Life Line wrapping around the base of the thumb toward the wrist. Return 'not_applicable' if no open palm is visible.",
      "criteria": {
        "wide_sweeping_arc": "Sweeps wide into the center of the palm — high vitality, adventurous spirit, and outward energy.",
        "close_narrow_arc": "Hugs close to the thumb base — reserved, thoughtful, and energy-conserving.",
        "chained_or_double_lined": "Accompanied by a parallel sister line or braided texture — resilient and adaptable.",
        "not_applicable": "No open palm is visible in the image."
      }
    },
    "index_vs_ring_finger_ratio": {
      "type": "choice",
      "instructions": "Compare the tip height of the index finger (Jupiter) against the ring finger (Apollo). Return 'not_applicable' if fingers are not clearly extended.",
      "criteria": {
        "ring_finger_longer": "Ring finger is noticeably longer than the index finger — charismatic, risk-taking, and creative.",
        "index_finger_longer": "Index finger is noticeably longer than the ring finger — natural leadership, ambition, and confidence.",
        "nearly_equal_length": "Index and ring fingers reach almost the exact same height — diplomatic, balanced, and peace-loving.",
        "not_applicable": "No open palm with extended fingers is visible."
      }
    },
    "palmistry_destiny_archetype": {
      "type": "choice",
      "instructions": "Playfully synthesize the palm's line clarity, hand shape, and mounts into a fun fortune-teller persona reading (for entertainment only). Return 'not_applicable' if no open palm is visible.",
      "criteria": {
        "the_visionary_leader": "Strong Fate line, bold mounts, and commanding index finger — destined to run the show.",
        "the_creative_dreamer": "Sloping Head line and expressive Water/Air hand — rich imagination and artistic soul.",
        "the_heart_on_sleeve_romantic": "Deep, sweeping Heart line and full Venus mount — loyal, warm, and deeply affectionate.",
        "the_pragmatic_builder": "Crisp straight lines and sturdy Earth hand — unstoppable work ethic and common sense.",
        "the_unpredictable_free_spirit": "Independent Head line and dynamic branches — refuses to follow anyone else's script.",
        "not_applicable": "No open palm is visible in the image."
      }
    },
    "fortune_teller_playful_verdict": {
      "type": "choice",
      "instructions": "Deliver a lighthearted, witty fortune-teller summary based on the palm's visual vibe. Return 'not_applicable' if no open palm is visible.",
      "criteria": {
        "big_plot_twist_incoming": "Intricate branching lines suggest exciting surprises and new adventures ahead.",
        "main_character_luck": "Clean, deep, unbroken lines point to smooth sailing and strong personal momentum.",
        "overthinker_certified": "A dense network of fine lines reveals a brain that never stops running 47 tabs at once.",
        "secret_softie": "Strong structure paired with a curved Heart line — acts tough, cares deeply.",
        "not_applicable": "No open palm is visible in the image."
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
        'assets/template_samples/palm_reader.jpg',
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
