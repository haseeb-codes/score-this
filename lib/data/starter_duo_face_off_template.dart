import 'dart:convert';

import '../models/decision_template.dart';

/// Default preloaded template for side-by-side two-person photo comparison
/// (29 mixed noul / choice questions covering chemistry, style, and playful
/// social dynamics).
class StarterDuoFaceOffTemplate {
  StarterDuoFaceOffTemplate._();

  static const String templateId = 'starter_duo_face_off';
  static const String templateName = 'Duo Face-Off: Left vs Right';
  static const String templateDescription =
      'Drop in any two-person photo for a playful left-vs-right showdown — compare charm, style, chemistry, cat-vs-dog person vibes, main-character energy, and who is the troublemaker.';

  static const Map<String, String> _questionTitleOverrides = <String, String>{
    'romantic_vs_platonic_vibe': 'Romantic vs Platonic Vibe',
    'taller_or_larger_build': 'Taller or Larger Build',
    'forced_into_photo': 'Forced Into Photo',
    'life_of_the_party': 'Life of the Party',
    'cat_person_vs_dog_person': 'Cat Person vs Dog Person',
  };

  static const Map<String, String> _choiceLabelOverrides = <String, String>{
    'not_applicable': 'Not Applicable',
    'left_female_right_male': 'Left Female / Right Male',
    'left_male_right_female': 'Left Male / Right Female',
    'neither_casual_vibe': 'Neither (Casual Vibe)',
    'neither_modest_casual': 'Neither (Modest / Casual)',
    'both_traditional_straight_vibe': 'Both Traditional / Straight Vibe',
    'left_queer_coded': 'Left Queer-Coded',
    'right_queer_coded': 'Right Queer-Coded',
    'both_queer_coded': 'Both Queer-Coded',
    'both_well_groomed': 'Both Well-Groomed',
    'neither_both_willing': 'Neither (Both Willing)',
    'co_leads': 'Co-Leads',
    'left_cat_right_dog': 'Left Cat Person / Right Dog Person',
    'left_dog_right_cat': 'Left Dog Person / Right Cat Person',
    'neither_not_pet_people': 'Neither (Not Pet People)',
  };

  static const Set<String> _lowercaseWords = <String>{
    'of',
    'or',
    'vs',
    'and',
    'the',
    'at',
    'into',
  };

  static const String rawJson = r'''
{
  "questions": {
    "two_faces_present": {
      "type": "noul",
      "instructions": "Does the image clearly show exactly two primary human faces side-by-side (left and right)?"
    },
    "faces_clearly_visible": {
      "type": "noul",
      "instructions": "Are both primary human faces sharply in focus, well-lit, and unobstructed (no sunglasses, masks, or heavy shadows)?"
    },
    "older_person": {
      "type": "choice",
      "instructions": "Compare the person on the left and the person on the right. Based on visible biological aging cues (skin elasticity, fine lines, facial maturity, hair graying), which person appears older? Return 'not_applicable' if two faces are not visible.",
      "criteria": {
        "left_person": "The person on the left appears noticeably older.",
        "right_person": "The person on the right appears noticeably older.",
        "about_same_age": "Both appear roughly the same age.",
        "not_applicable": "Two human faces are not clearly visible."
      }
    },
    "gender_composition": {
      "type": "choice",
      "instructions": "Identify the visible gender presentation of the person on the left and the person on the right based on facial structure, facial hair, hairline, and styling. Return 'not_applicable' if two faces are not visible.",
      "criteria": {
        "both_female": "Both the left and right person appear female.",
        "both_male": "Both the left and right person appear male.",
        "left_female_right_male": "The person on the left appears female and the person on the right appears male.",
        "left_male_right_female": "The person on the left appears male and the person on the right appears female.",
        "ambiguous": "One or both presentations are androgynous or unclear.",
        "not_applicable": "Two human faces are not clearly visible."
      }
    },
    "taller_or_larger_build": {
      "type": "choice",
      "instructions": "Compare the person on the left and the person on the right using visible shoulder height, head-to-neck proportion, and upper-body frame. Who appears taller or larger-framed? Return 'not_applicable' if two faces are not visible.",
      "criteria": {
        "left_person": "The person on the left appears taller or larger-framed.",
        "right_person": "The person on the right appears taller or larger-framed.",
        "about_same": "Both appear roughly the same height and frame.",
        "not_applicable": "Two human faces are not clearly visible."
      }
    },
    "ethnic_background_similarity": {
      "type": "choice",
      "instructions": "Compare the craniofacial features and skin undertones of the person on the left and the person on the right. Do they appear to share a similar ethnic/regional background? Return 'not_applicable' if two faces are not visible.",
      "criteria": {
        "same_background": "Both appear to share the same ethnic or regional heritage.",
        "different_backgrounds": "They appear to come from noticeably different ethnic or regional backgrounds.",
        "not_applicable": "Two human faces are not clearly visible."
      }
    },
    "more_attractive": {
      "type": "choice",
      "instructions": "Compare the person on the left and the person on the right on conventional facial attractiveness (bilateral symmetry, skin clarity, harmonious facial proportions). Which person appears more attractive? Return 'not_applicable' if two faces are not visible.",
      "criteria": {
        "left_person": "The person on the left appears more conventionally attractive.",
        "right_person": "The person on the right appears more conventionally attractive.",
        "equally_attractive": "Both appear roughly equal in attractiveness.",
        "not_applicable": "Two human faces are not clearly visible."
      }
    },
    "more_sensual_appeal": {
      "type": "choice",
      "instructions": "Compare visible sex appeal and sensual allure between the person on the left and the person on the right based on gaze intensity, lip expression, jawline/neck poise, and alluring styling. Which person projects stronger sex appeal? Return 'not_applicable' if two faces are not visible.",
      "criteria": {
        "left_person": "The person on the left projects stronger sex appeal and allure.",
        "right_person": "The person on the right projects stronger sex appeal and allure.",
        "both_strong_appeal": "Both project equally strong sex appeal.",
        "neither_casual_vibe": "Both project a strictly wholesome, casual, or non-sensual vibe.",
        "not_applicable": "Two human faces are not clearly visible."
      }
    },
    "more_flirtatious_vibe": {
      "type": "choice",
      "instructions": "Compare playful charm, smoldering eye contact, subtle smirk, and head tilt between the person on the left and the person on the right. Who gives off a more flirtatious or teasing expression? Return 'not_applicable' if two faces are not visible.",
      "criteria": {
        "left_person": "The person on the left has a noticeably more flirtatious or teasing expression.",
        "right_person": "The person on the right has a noticeably more flirtatious or teasing expression.",
        "both": "Both have equally playful, flirtatious expressions.",
        "neither": "Neither person has a flirtatious expression.",
        "not_applicable": "Two human faces are not clearly visible."
      }
    },
    "boldest_styling": {
      "type": "choice",
      "instructions": "Compare clothing neckline/fit, makeup, grooming, and pose boldness between the person on the left and the person on the right. Whose styling is more daring, glamorous, or alluring? Return 'not_applicable' if two faces are not visible.",
      "criteria": {
        "left_person": "The person on the left has more daring, glamorous, or alluring styling.",
        "right_person": "The person on the right has more daring, glamorous, or alluring styling.",
        "both_bold": "Both have equally bold and glamorous styling.",
        "neither_modest_casual": "Both have modest or everyday casual styling.",
        "not_applicable": "Two human faces are not clearly visible."
      }
    },
    "romantic_vs_platonic_vibe": {
      "type": "choice",
      "instructions": "Evaluate physical closeness, body orientation, eye contact, and affectionate posture between the two people. Does their body language read as strictly platonic friends or romantic/intimate chemistry? Return 'not_applicable' if two faces are not visible.",
      "criteria": {
        "strictly_platonic": "Body language and spacing clearly look like platonic friends.",
        "subtle_romantic_tension": "Subtle closeness, leaning in, or affectionate gaze hints at romantic chemistry.",
        "clearly_romantic_couple": "Intimate posture, touch, or gaze strongly suggests a romantic couple.",
        "ambiguous": "Relationship dynamic cannot be determined from visible cues.",
        "not_applicable": "Two human faces are not clearly visible."
      }
    },
    "perceived_orientation_vibe": {
      "type": "choice",
      "instructions": "Based strictly on visible queer-coded fashion, grooming, accessories, and expressive styling cues (first-impression social perception only, not actual identity), does either person project an LGBTQ+ / queer aesthetic? Return 'not_applicable' if two faces are not visible.",
      "criteria": {
        "both_traditional_straight_vibe": "Both project conventional, traditional heterosexual styling cues.",
        "left_queer_coded": "The person on the left projects noticeable queer-coded or gender-nonconforming styling.",
        "right_queer_coded": "The person on the right projects noticeable queer-coded or gender-nonconforming styling.",
        "both_queer_coded": "Both project noticeable queer-coded or gender-nonconforming styling.",
        "ambiguous": "Styling cues are neutral or inconclusive.",
        "not_applicable": "Two human faces are not clearly visible."
      }
    },
    "better_groomed": {
      "type": "choice",
      "instructions": "Compare hair neatness, facial hair trim, skin care, and overall grooming polish between the person on the left and the person on the right. Who looks better groomed? Return 'not_applicable' if two faces are not visible.",
      "criteria": {
        "left_person": "The person on the left looks noticeably more polished and well-groomed.",
        "right_person": "The person on the right looks noticeably more polished and well-groomed.",
        "both_well_groomed": "Both look equally neat and well-groomed.",
        "neither": "Both look casual or minimally groomed.",
        "not_applicable": "Two human faces are not clearly visible."
      }
    },
    "more_stylish": {
      "type": "choice",
      "instructions": "Compare visible attire, color coordination, accessories, and styling choices between the person on the left and the person on the right. Who looks more fashionable or stylish? Return 'not_applicable' if two faces are not visible.",
      "criteria": {
        "left_person": "The person on the left has noticeably more stylish attire or accessories.",
        "right_person": "The person on the right has noticeably more stylish attire or accessories.",
        "both_stylish": "Both look equally fashionable and well-dressed.",
        "neither": "Both are wearing plain or casual everyday clothing.",
        "not_applicable": "Two human faces are not clearly visible."
      }
    },
    "better_smile": {
      "type": "choice",
      "instructions": "Compare the smiles of the person on the left and the person on the right (upturned mouth corners, eye crinkling, natural warmth). Whose smile looks better or more genuine? Return 'not_applicable' if two faces are not visible.",
      "criteria": {
        "left_person": "The person on the left has a warmer, more natural, or more radiant smile.",
        "right_person": "The person on the right has a warmer, more natural, or more radiant smile.",
        "both_great_smiles": "Both have equally genuine, appealing smiles.",
        "neither_smiling": "Neither person is visibly smiling.",
        "not_applicable": "Two human faces are not clearly visible."
      }
    },
    "more_photogenic": {
      "type": "choice",
      "instructions": "Compare camera angle, lighting, posture, and natural ease in front of the lens between the person on the left and the person on the right. Who looks more photogenic in this shot? Return 'not_applicable' if two faces are not visible.",
      "criteria": {
        "left_person": "The person on the left looks more natural and flattering on camera.",
        "right_person": "The person on the right looks more natural and flattering on camera.",
        "both_photogenic": "Both look equally comfortable and flattering on camera.",
        "not_applicable": "Two human faces are not clearly visible."
      }
    },
    "looking_at_camera": {
      "type": "choice",
      "instructions": "Check the gaze direction of both people. Who is making direct eye contact with the camera? Return 'not_applicable' if two faces are not visible.",
      "criteria": {
        "left_person_only": "Only the person on the left is looking directly at the camera.",
        "right_person_only": "Only the person on the right is looking directly at the camera.",
        "both": "Both people are looking directly at the camera.",
        "neither": "Neither person is looking directly at the camera.",
        "not_applicable": "Two human faces are not clearly visible."
      }
    },
    "more_confident": {
      "type": "choice",
      "instructions": "Compare upright head posture, chin tilt, and steady gaze between the person on the left and the person on the right. Who projects stronger self-confidence? Return 'not_applicable' if two faces are not visible.",
      "criteria": {
        "left_person": "The person on the left projects stronger self-confidence and poise.",
        "right_person": "The person on the right projects stronger self-confidence and poise.",
        "both_confident": "Both project equally strong self-confidence.",
        "neither": "Both appear shy, hesitant, or low-key.",
        "not_applicable": "Two human faces are not clearly visible."
      }
    },
    "more_approachable": {
      "type": "choice",
      "instructions": "Compare eye warmth, brow relaxation, and gentle expression between the person on the left and the person on the right. Who looks warmer and more approachable? Return 'not_applicable' if two faces are not visible.",
      "criteria": {
        "left_person": "The person on the left looks warmer, friendlier, and more approachable.",
        "right_person": "The person on the right looks warmer, friendlier, and more approachable.",
        "both_approachable": "Both look equally warm and welcoming.",
        "neither": "Both look serious, guarded, or stern.",
        "not_applicable": "Two human faces are not clearly visible."
      }
    },
    "more_energetic": {
      "type": "choice",
      "instructions": "Compare facial expressiveness, smile intensity, and outward social energy between the person on the left and the person on the right. Who brings higher energy to the photo? Return 'not_applicable' if two faces are not visible.",
      "criteria": {
        "left_person": "The person on the left appears noticeably more energetic and animated.",
        "right_person": "The person on the right appears noticeably more energetic and animated.",
        "both_energetic": "Both show equally high outward energy.",
        "neither": "Both appear calm, quiet, or low-energy.",
        "not_applicable": "Two human faces are not clearly visible."
      }
    },
    "more_rested": {
      "type": "choice",
      "instructions": "Compare periorbital cues (under-eye dark circles, puffiness, eyelid droop) and skin vitality between the person on the left and the person on the right. Who looks fresher and better rested? Return 'not_applicable' if two faces are not visible.",
      "criteria": {
        "left_person": "The person on the left looks noticeably fresher and better rested.",
        "right_person": "The person on the right looks noticeably fresher and better rested.",
        "both_rested": "Both look equally well-rested and alert.",
        "both_tired": "Both show visible signs of tiredness or fatigue.",
        "not_applicable": "Two human faces are not clearly visible."
      }
    },
    "the_troublemaker": {
      "type": "choice",
      "instructions": "Based playfully on facial expression, smirk, raised eyebrow, or mischievous gaze, which friend looks like the troublemaker who comes up with bad ideas? Return 'not_applicable' if two faces are not visible.",
      "criteria": {
        "left_person": "The person on the left has the more mischievous, troublemaker vibe.",
        "right_person": "The person on the right has the more mischievous, troublemaker vibe.",
        "both": "Both look equally mischievous and ready for trouble.",
        "neither": "Both look completely innocent and well-behaved.",
        "not_applicable": "Two human faces are not clearly visible."
      }
    },
    "the_responsible_planner": {
      "type": "choice",
      "instructions": "Based playfully on composed expression, neat grooming, and attentive posture, which friend looks like the responsible one who plans trips and keeps everyone on schedule? Return 'not_applicable' if two faces are not visible.",
      "criteria": {
        "left_person": "The person on the left looks like the organized, responsible planner.",
        "right_person": "The person on the right looks like the organized, responsible planner.",
        "both": "Both look equally organized and responsible.",
        "neither": "Neither looks like they have a plan.",
        "not_applicable": "Two human faces are not clearly visible."
      }
    },
    "forced_into_photo": {
      "type": "choice",
      "instructions": "Compare enthusiasm in expression and posture. Does either friend look like they were dragged into taking this photo against their will? Return 'not_applicable' if two faces are not visible.",
      "criteria": {
        "left_person": "The person on the left looks reluctant or forced into the photo.",
        "right_person": "The person on the right looks reluctant or forced into the photo.",
        "both_reluctant": "Both look like they would rather not be photographed.",
        "neither_both_willing": "Both appear happy and willing to take the photo.",
        "not_applicable": "Two human faces are not clearly visible."
      }
    },
    "main_character_energy": {
      "type": "choice",
      "instructions": "Compare framing, posture, lighting, and commanding presence. Who gives off stronger 'main character of a movie' energy in this photo? Return 'not_applicable' if two faces are not visible.",
      "criteria": {
        "left_person": "The person on the left has stronger main-character presence.",
        "right_person": "The person on the right has stronger main-character presence.",
        "co_leads": "Both share equal co-lead presence in the frame.",
        "not_applicable": "Two human faces are not clearly visible."
      }
    },
    "better_poker_face": {
      "type": "choice",
      "instructions": "Compare emotional guardedness and neutral expression control. Who looks harder to read or better at keeping a secret? Return 'not_applicable' if two faces are not visible.",
      "criteria": {
        "left_person": "The person on the left has the more unreadable poker face.",
        "right_person": "The person on the right has the more unreadable poker face.",
        "both": "Both have equally composed, unreadable expressions.",
        "neither": "Both wear their emotions openly on their faces.",
        "not_applicable": "Two human faces are not clearly visible."
      }
    },
    "secretly_judging": {
      "type": "choice",
      "instructions": "Inspect eye narrowing, subtle smirk, or head tilt for playful 'side-eye' energy. Whose expression looks like they are silently judging the photographer? Return 'not_applicable' if two faces are not visible.",
      "criteria": {
        "left_person": "The person on the left looks like they are silently judging.",
        "right_person": "The person on the right looks like they are silently judging.",
        "both": "Both look equally skeptical and judgmental.",
        "neither": "Neither looks judgmental.",
        "not_applicable": "Two human faces are not clearly visible."
      }
    },
    "life_of_the_party": {
      "type": "choice",
      "instructions": "Compare outgoing warmth, broad smile, and celebratory energy. Who looks more likely to start dancing first at a wedding or party? Return 'not_applicable' if two faces are not visible.",
      "criteria": {
        "left_person": "The person on the left looks like the first one on the dance floor.",
        "right_person": "The person on the right looks like the first one on the dance floor.",
        "both": "Both look ready to start the party together.",
        "neither": "Both look like they would stay seated near the snacks.",
        "not_applicable": "Two human faces are not clearly visible."
      }
    },
    "cat_person_vs_dog_person": {
      "type": "choice",
      "instructions": "Based playfully on visible warmth, outgoing energy, aloof poise, and personal styling between the person on the left and the person on the right, who seems more like a cat person versus a dog person? Return 'not_applicable' if two faces are not visible.",
      "criteria": {
        "both_dog_people": "Both project outgoing, energetic, golden-retriever dog-person vibes.",
        "both_cat_people": "Both project cool, selective, cozy, independent cat-person vibes.",
        "left_cat_right_dog": "The person on the left gives off cool cat-person energy while the person on the right gives off enthusiastic dog-person energy.",
        "left_dog_right_cat": "The person on the left gives off enthusiastic dog-person energy while the person on the right gives off cool cat-person energy.",
        "neither_not_pet_people": "Neither projects strong cat-person or dog-person vibes.",
        "not_applicable": "Two human faces are not clearly visible."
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
        'assets/template_samples/duo_face_off.jpg',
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
