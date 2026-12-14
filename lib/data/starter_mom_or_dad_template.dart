import '../models/decision_template.dart';
import 'starter_template_builder.dart';

/// Default preloaded template for comparing whether a child in the middle
/// resembles their father or mother positioned on the left and right
/// (12 mixed noul / score / choice questions).
class StarterMomOrDadTemplate {
  StarterMomOrDadTemplate._();

  static const String templateId = 'starter_mom_or_dad_lookalike';
  static const String templateName = 'Mom or Dad Lookalike? (Family Match)';
  static const String templateDescription =
      'Upload a photo with the child in the middle and parents on the left and right — settles the Mom-vs-Dad resemblance debate across eyes, nose, smile, face shape, and genetics verdict.';

  static const String rawJson = r'''
{
  "questions": {
    "three_family_faces_present": {
      "type": "noul",
      "instructions": "Does the image clearly show three human faces arranged with a child in the middle and two adults (parents) positioned on the left and right?"
    },
    "all_faces_clearly_visible": {
      "type": "noul",
      "instructions": "Are all three faces (left parent, middle child, and right parent) sharply in focus, well-lit, and unobstructed enough to compare eyes, nose, mouth, and face shape?"
    },
    "parent_positions": {
      "type": "choice",
      "instructions": "Identify which parent is on the left and which parent is on the right based on visible facial structure and presentation. Return 'not_applicable' if three faces with a child in the middle are not visible.",
      "criteria": {
        "father_left_mother_right": "The father (male parent) is on the left and the mother (female parent) is on the right.",
        "mother_left_father_right": "The mother (female parent) is on the left and the father (male parent) is on the right.",
        "same_gender_or_unclear_adults": "Both adults appear the same gender or left/right parent roles cannot be clearly distinguished.",
        "not_applicable": "Three faces with a child in the middle are not clearly visible."
      }
    },
    "overall_resemblance_winner": {
      "type": "choice",
      "instructions": "Compare the child in the middle against both parents on the left and right across overall facial proportions, eyes, nose, smile, and expression. Who does the child look like more overall? Return 'not_applicable' if three faces are not visible.",
      "criteria": {
        "strongly_looks_like_father": "The child is a clear mini-me of the father across most facial features.",
        "leans_toward_father": "The child blends both parents while leaning noticeably more toward the father.",
        "perfect_50_50_blend": "The child is a remarkably even 50/50 blend of both mother and father.",
        "leans_toward_mother": "The child blends both parents while leaning noticeably more toward the mother.",
        "strongly_looks_like_mother": "The child is a clear mini-me of the mother across most facial features.",
        "not_applicable": "Three faces with a child in the middle are not clearly visible."
      }
    },
    "father_resemblance_score": {
      "type": "score",
      "instructions": "Rate how strongly the child in the middle visually resembles the father across eyes, brows, nose, mouth, face outline, and coloring.",
      "criteria": [
        "Minimal resemblance (1–2): very few visible traits shared with the father",
        "Subtle hints (3–4): a slight shared expression or one minor feature",
        "Moderate resemblance (5–6): clear family resemblance in several features",
        "Strong resemblance (7–8): unmistakably takes after the father across key landmarks",
        "Spitting-image mini-me (9–10): striking near-twin resemblance to the father"
      ]
    },
    "mother_resemblance_score": {
      "type": "score",
      "instructions": "Rate how strongly the child in the middle visually resembles the mother across eyes, brows, nose, mouth, face outline, and coloring.",
      "criteria": [
        "Minimal resemblance (1–2): very few visible traits shared with the mother",
        "Subtle hints (3–4): a slight shared expression or one minor feature",
        "Moderate resemblance (5–6): clear family resemblance in several features",
        "Strong resemblance (7–8): unmistakably takes after the mother across key landmarks",
        "Spitting-image mini-me (9–10): striking near-twin resemblance to the mother"
      ]
    },
    "eyes_and_brows_match": {
      "type": "choice",
      "instructions": "Compare the middle child's eye shape, eyelid fold, eye color, and eyebrow arch against the father and mother. Whose eyes did the child inherit? Return 'not_applicable' if three faces are not visible.",
      "criteria": {
        "fathers_eyes": "Eye shape, gaze, or eyebrow arch closely match the father.",
        "mothers_eyes": "Eye shape, gaze, or eyebrow arch closely match the mother.",
        "blend_of_both": "Eyes and brows combine features from both parents.",
        "not_applicable": "Three faces are not clearly visible."
      }
    },
    "nose_and_cheeks_match": {
      "type": "choice",
      "instructions": "Compare the middle child's nasal bridge, nose tip, and cheekbone fullness against the father and mother. Whose nose and cheeks match closer? Return 'not_applicable' if three faces are not visible.",
      "criteria": {
        "fathers_nose_and_cheeks": "Nose contour and cheeks lean noticeably closer to the father.",
        "mothers_nose_and_cheeks": "Nose contour and cheeks lean noticeably closer to the mother.",
        "blend_of_both": "Nose and cheeks blend both parents evenly.",
        "not_applicable": "Three faces are not clearly visible."
      }
    },
    "smile_and_mouth_match": {
      "type": "choice",
      "instructions": "Compare the middle child's lip fullness, mouth width, and smile expression against the father and mother. Whose smile did the child inherit? Return 'not_applicable' if three faces are not visible.",
      "criteria": {
        "fathers_smile": "Mouth shape and smile expression closely echo the father.",
        "mothers_smile": "Mouth shape and smile expression closely echo the mother.",
        "blend_of_both": "Smile and lip shape blend both parents.",
        "not_applicable": "Three faces are not clearly visible."
      }
    },
    "face_shape_and_chin_match": {
      "type": "choice",
      "instructions": "Compare the middle child's overall face outline, forehead, and chin shape against both parents. Return 'not_applicable' if three faces are not visible.",
      "criteria": {
        "fathers_face_shape": "Face outline, forehead, and chin align more with the father.",
        "mothers_face_shape": "Face outline, forehead, and chin align more with the mother.",
        "blend_of_both": "Face contour is an even mix of both parents.",
        "not_applicable": "Three faces are not clearly visible."
      }
    },
    "hair_and_complexion_match": {
      "type": "choice",
      "instructions": "Compare the middle child's hair color, hair texture, and skin undertone against the father and mother. Return 'not_applicable' if three faces are not visible.",
      "criteria": {
        "matches_father": "Hair texture, hair color, and skin undertone match the father more closely.",
        "matches_mother": "Hair texture, hair color, and skin undertone match the mother more closely.",
        "blend_of_both": "Coloring and hair texture sit right between both parents.",
        "not_applicable": "Three faces are not clearly visible."
      }
    },
    "family_resemblance_verdict": {
      "type": "choice",
      "instructions": "Deliver a playful, heartwarming family genetics verdict summarizing who won the 'looks like me' debate. Return 'not_applicable' if three faces are not visible.",
      "criteria": {
        "copy_paste_of_dad": "Ctrl+C, Ctrl+V of Dad — father officially wins the resemblance debate.",
        "copy_paste_of_mom": "Ctrl+C, Ctrl+V of Mom — mother officially wins the resemblance debate.",
        "best_of_both_worlds": "Picked the best features from both parents — diplomatic 50/50 tie.",
        "wild_card_own_look": "Uniquely adorable wild card with a look all their own (maybe a grandparent twin!).",
        "not_applicable": "Three faces are not clearly visible."
      }
    }
  }
}
''';

  static DecisionTemplate build({required DateTime timestamp}) {
    return StarterTemplateBuilder.fromRawJson(
      id: templateId,
      name: templateName,
      description: templateDescription,
      mediaType: MediaType.image,
      rawJson: rawJson,
      timestamp: timestamp,
      questionTitleOverrides: const <String, String>{
        'eyes_and_brows_match': 'Eyes & Brows Match',
        'nose_and_cheeks_match': 'Nose & Cheeks Match',
        'smile_and_mouth_match': 'Smile & Mouth Match',
        'face_shape_and_chin_match': 'Face Shape & Chin Match',
        'hair_and_complexion_match': 'Hair & Complexion Match',
      },
      choiceLabelOverrides: const <String, String>{
        'father_left_mother_right': 'Father Left / Mother Right',
        'mother_left_father_right': 'Mother Left / Father Right',
        'same_gender_or_unclear_adults': 'Same Gender or Unclear',
        'perfect_50_50_blend': 'Perfect 50/50 Blend',
        'fathers_eyes': 'Father\'s Eyes',
        'mothers_eyes': 'Mother\'s Eyes',
        'fathers_nose_and_cheeks': 'Father\'s Nose & Cheeks',
        'mothers_nose_and_cheeks': 'Mother\'s Nose & Cheeks',
        'fathers_smile': 'Father\'s Smile',
        'mothers_smile': 'Mother\'s Smile',
        'fathers_face_shape': 'Father\'s Face Shape',
        'mothers_face_shape': 'Mother\'s Face Shape',
        'copy_paste_of_dad': 'Copy-Paste of Dad',
        'copy_paste_of_mom': 'Copy-Paste of Mom',
        'wild_card_own_look': 'Wild Card (Own Unique Look)',
      },
    );
  }
}
