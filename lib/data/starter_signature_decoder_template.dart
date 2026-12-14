import 'dart:convert';

import '../models/decision_template.dart';

/// Default preloaded template for handwritten signature & autograph analysis
/// (15 mixed noul / score / choice questions covering legibility, elegance,
/// pen speed, slant, writing tool, forgery difficulty, and playful archetypes).
class StarterSignatureDecoderTemplate {
  StarterSignatureDecoderTemplate._();

  static const String templateId = 'starter_signature_decoder';
  static const String templateName = 'Signature Decoder & Autograph Vibe';
  static const String templateDescription =
      'Snap any handwritten signature or autograph to decode its ink — rates legibility, calligraphic elegance, pen speed, slant, forgery difficulty, and whether it screams CEO, celebrity, or doctor prescription.';

  static const Map<String, String> _questionTitleOverrides = <String, String>{
    'has_underline_or_flourish': 'Has Underline or Flourish',
    'stroke_confidence_and_speed': 'Stroke Confidence & Speed',
  };

  static const Map<String, String> _choiceLabelOverrides = <String, String>{
    'not_applicable': 'Not Applicable',
    'rightward_forward_slant': 'Rightward / Forward Slant',
    'vertical_upright': 'Vertical / Upright',
    'leftward_backward_slant': 'Leftward / Backward Slant',
    'mixed_variable_slant': 'Mixed / Variable Slant',
    'ascending_upward': 'Ascending / Upward',
    'level_horizontal': 'Level / Horizontal',
    'descending_downward': 'Descending / Downward',
    'full_name_cursive': 'Full Name (Cursive)',
    'initial_plus_surname': 'Initial + Surname',
    'initials_monogram_only': 'Initials / Monogram Only',
    'ballpoint_gel_pen': 'Ballpoint / Gel Pen',
    'felt_tip_marker_sharpie': 'Felt-Tip / Marker / Sharpie',
    'digital_stylus_touchscreen': 'Digital Stylus / Touchscreen',
    'the_ceo_executive': 'The CEO Executive',
    'fort_knox_impossible': 'Fort Knox (Impossible)',
  };

  static const Set<String> _lowercaseWords = <String>{
    'of',
    'or',
    'vs',
    'and',
    'the',
    'for',
    'with',
    'a',
  };

  static const String rawJson = r'''
{
  "questions": {
    "has_signature": {
      "type": "noul",
      "instructions": "Does the image clearly show a handwritten signature, autograph, or stylized personal sign-off as a primary subject?"
    },
    "signature_clearly_visible": {
      "type": "noul",
      "instructions": "Is the signature sharply in focus, adequately lit, and unobstructed against its background so individual pen strokes and flourishes can be inspected?"
    },
    "has_underline_or_flourish": {
      "type": "noul",
      "instructions": "Does the signature include a distinct decorative underline, trailing stroke, loop, or graphic flourish beyond the letters themselves?"
    },
    "legibility_score": {
      "type": "score",
      "instructions": "Rate how easily an unfamiliar reader can decipher the actual letters of the signer's name from the signature.",
      "criteria": [
        "Completely illegible (1–2): abstract scribble, zigzag, or stylized symbol with zero readable letters",
        "Mostly illegible (3–4): only the first initial or vague letter shapes can be guessed",
        "Partially readable (5–6): initial letters and a few characters are clear while the rest trails off",
        "Mostly legible (7–8): most of the first or last name can be read with minor stylization",
        "Crystal clear (9–10): every letter is clearly formed and easily readable"
      ]
    },
    "aesthetic_elegance_score": {
      "type": "score",
      "instructions": "Rate the visual balance, rhythmic flow, stroke smoothness, and calligraphic appeal of the signature.",
      "criteria": [
        "Messy or rushed (1–2): jagged, hesitant, or uneven scrawl",
        "Plain and utilitarian (3–4): basic cursive or print with little visual rhythm",
        "Neat and balanced (5–6): clean, steady everyday signature",
        "Stylish and fluid (7–8): confident pen flow, harmonious proportions, and attractive loops",
        "Calligraphic masterpiece (9–10): executive-grade elegance, dynamic rhythm, and iconic autograph quality"
      ]
    },
    "stroke_confidence_and_speed": {
      "type": "score",
      "instructions": "Evaluate the apparent pen speed, line smoothness, and decisiveness of the strokes (smooth sweeping lines versus slow, shaky, or hesitant pen pressure).",
      "criteria": [
        "Very slow and hesitant: shaky lines, stops, or overly careful letter-by-letter drawing",
        "Somewhat cautious: controlled, deliberate, moderate-speed strokes",
        "Balanced natural pace: steady everyday writing speed",
        "Fast and decisive: smooth, sweeping strokes with confident momentum",
        "Lightning-fast and bold: rapid, slashing, high-momentum strokes with strong pen pressure"
      ]
    },
    "embellishment_complexity": {
      "type": "score",
      "instructions": "Rate how ornate, dramatic, or complex the signature is based on loops, swirls, oversized capitals, and decorative extensions.",
      "criteria": [
        "Ultra-minimalist: plain, unadorned letters with zero extra strokes",
        "Subtle flair: one clean capital loop or simple trailing tail",
        "Moderate stylization: balanced mix of readable strokes and expressive curves",
        "Ornate and dramatic: prominent loops, sweeping underline, or bold oversized initials",
        "Theatrical / baroque: elaborate multi-loop flourishes and dramatic graphic architecture"
      ]
    },
    "slant_direction": {
      "type": "choice",
      "instructions": "Inspect the dominant vertical angle of the tall letters and ascenders relative to the baseline. Return 'not_applicable' if no signature is visible.",
      "criteria": {
        "rightward_forward_slant": "Letters lean noticeably to the right (forward, expressive, outward-leaning angle).",
        "vertical_upright": "Letters stand straight up at roughly 90 degrees.",
        "leftward_backward_slant": "Letters lean noticeably to the left (backward-tilted angle).",
        "mixed_variable_slant": "Letter angles shift direction across the signature.",
        "not_applicable": "No signature is visible in the image."
      }
    },
    "baseline_trajectory": {
      "type": "choice",
      "instructions": "Observe the overall horizontal slope of the signature from start to finish (ignoring printed guide lines if absent). Return 'not_applicable' if no signature is visible.",
      "criteria": {
        "ascending_upward": "The signature angles noticeably upward from left to right.",
        "level_horizontal": "The signature stays straight and level across the page.",
        "descending_downward": "The signature slopes noticeably downward toward the end.",
        "arched_or_wavy": "The baseline curves up then down, or undulates.",
        "not_applicable": "No signature is visible in the image."
      }
    },
    "signature_structure_type": {
      "type": "choice",
      "instructions": "Classify the structural format of the signature. Return 'not_applicable' if no signature is visible.",
      "criteria": {
        "full_name_cursive": "Both first and last name written out in connected cursive.",
        "initial_plus_surname": "A prominent first initial followed by a written-out surname.",
        "initials_monogram_only": "Only two or three initials styled together as a compact monogram.",
        "abstract_stylized_mark": "A personalized graphic symbol, wave, or abstract stroke pattern rather than traditional letters.",
        "printed_block_letters": "Disconnected print or semi-print letters rather than flowing cursive.",
        "not_applicable": "No signature is visible in the image."
      }
    },
    "capital_letter_prominence": {
      "type": "choice",
      "instructions": "Compare the height and visual dominance of the opening capital letter(s) against the lowercase body of the signature. Return 'not_applicable' if no signature is visible.",
      "criteria": {
        "oversized_commanding_capitals": "Opening capitals tower dramatically over the rest of the signature.",
        "proportional_balanced_capitals": "Capitals are cleanly proportional to the lowercase strokes.",
        "understated_small_capitals": "Capitals are barely larger than the rest of the strokes.",
        "not_applicable": "No signature is visible in the image."
      }
    },
    "writing_implement_detected": {
      "type": "choice",
      "instructions": "Identify the likely pen or digital tool used to create the signature based on ink texture, line weight variation, and paper bleed. Return 'not_applicable' if no signature is visible.",
      "criteria": {
        "ballpoint_gel_pen": "Fine, consistent ink line typical of an everyday ballpoint or gel pen on paper.",
        "fountain_or_calligraphy_pen": "Visible thick-to-thin line width variation and rich ink shading.",
        "felt_tip_marker_sharpie": "Thick, bold, saturated strokes typical of a marker or autograph pen.",
        "digital_stylus_touchscreen": "Smooth digital vector/pixel stroke on a screen or electronic pad.",
        "pencil": "Matte, textured graphite line.",
        "not_applicable": "No signature is visible in the image."
      }
    },
    "archetype_vibe": {
      "type": "choice",
      "instructions": "Playfully match the signature's visual style to a classic real-world persona archetype. Return 'not_applicable' if no signature is visible.",
      "criteria": {
        "the_ceo_executive": "Sharp, fast, bold strokes with an authoritative underline — signs million-dollar deals in 0.5 seconds.",
        "the_doctor_prescription": "Cryptic horizontal wave that only a pharmacist could ever decode.",
        "the_celebrity_autograph": "Dramatic sweeping loops and theatrical flair built for red carpets and jerseys.",
        "the_meticulous_perfectionist": "Neat, readable, evenly spaced letters with zero wasted ink.",
        "the_secret_agent_minimalist": "Compact, cryptic monogram that reveals nothing about the signer.",
        "not_applicable": "No signature is visible in the image."
      }
    },
    "forgery_difficulty_verdict": {
      "type": "choice",
      "instructions": "Playfully judge how hard it would be for someone else to copy or forge this signature convincingly. Return 'not_applicable' if no signature is visible.",
      "criteria": {
        "fort_knox_impossible": "Complex rhythm, rapid pen speed, and subtle loops — virtually impossible to fake.",
        "moderately_tricky": "Distinctive flourishes and proportions that would take serious practice to copy.",
        "easy_for_a_determined_friend": "Simple, slow, or predictable strokes that could be copied with a few tries.",
        "not_applicable": "No signature is visible in the image."
      }
    },
    "signer_personality_impression": {
      "type": "choice",
      "instructions": "Based playfully on traditional graphology tropes (size, slant, speed, and flourishes — purely for fun, not scientific assessment), what personality vibe does this signature project? Return 'not_applicable' if no signature is visible.",
      "criteria": {
        "bold_ambitious_extrovert": "Large, fast, ascending strokes with dramatic flair — loves the spotlight.",
        "analytical_organized_thinker": "Clean, upright, legible, and structured — values clarity and order.",
        "private_mysterious_observer": "Compact, tightly guarded, or unreadable strokes — keeps cards close to the chest.",
        "creative_free_spirit": "Expressive curves, unconventional loops, and artistic flow.",
        "not_applicable": "No signature is visible in the image."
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
        'assets/template_samples/signature_decoder.jpg',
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
