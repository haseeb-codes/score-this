import 'dart:convert';

import '../models/decision_template.dart';

/// Default preloaded template for comprehensive facial attribute, health-cue,
/// and first-impression analysis (36 mixed noul / choice / score questions).
class StarterFaceAnalysisTemplate {
  StarterFaceAnalysisTemplate._();

  static const String templateId = 'starter_face_analysis';
  static const String templateName = 'Face Score & Analysis';
  static const String templateDescription =
      'Deep portrait breakdown across 36 visual cues — from age, ancestry, and symmetry to skin clarity, vitality, and first-impression personality vibes.';

  static const Map<String, String> _questionTitleOverrides = <String, String>{
    'attractiveness_vs_average_pakistani':
        'Attractiveness vs Average Pakistani',
    'bmi_category_estimate': 'BMI Category Estimate',
    'neck_jaw_definition': 'Neck & Jaw Definition',
    'facial_swelling_pallor': 'Facial Swelling / Pallor',
  };

  static const Map<String, String> _choiceLabelOverrides = <String, String>{
    'not_applicable': 'Not Applicable',
    'age_81_plus': 'Age 81+',
    'underweight_below_18_5': 'Underweight (<18.5)',
    'normal_18_5_24_9': 'Normal (18.5–24.9)',
    'overweight_25_29_9': 'Overweight (25–29.9)',
    'obese_30_34_9': 'Obese (30–34.9)',
    'obese_35_39_9': 'Obese (35–39.9)',
    'obese_40_plus': 'Obese (40+)',
    'underweight_40_55': 'Underweight (40–55 kg)',
    'low_normal_55_65': 'Low Normal (55–65 kg)',
    'normal_65_75': 'Normal (65–75 kg)',
    'upper_normal_75_85': 'Upper Normal (75–85 kg)',
    'overweight_85_100': 'Overweight (85–100 kg)',
    'obese_100_120': 'Obese (100–120 kg)',
    'severely_obese_120_plus': 'Severely Obese (120+ kg)',
    'afro_caribbean': 'Afro-Caribbean',
    'berber_amazigh': 'Berber / Amazigh',
    'assyrian_chaldean': 'Assyrian / Chaldean',
    'finno_ugric': 'Finno-Ugric',
    'dardic_chitrali': 'Dardic / Chitrali',
    'balti_gilgiti': 'Balti / Gilgiti',
    'frown_grimace': 'Frown / Grimace',
    'casual_everyday': 'Casual / Everyday',
    'neat_well_groomed': 'Neat & Well-Groomed',
    'alert_rested': 'Alert & Rested',
    'soft_undefined': 'Soft / Undefined',
    'normal_tone_contour': 'Normal Tone & Contour',
  };

  static const Set<String> _lowercaseWords = <String>{
    'of',
    'or',
    'vs',
    'and',
  };

  static const String rawJson = r'''
{
  "questions": {
    "has_face": {
      "type": "noul",
      "instructions": "Does the image contain at least one human face (frontal, three-quarter, or profile view), regardless of size or partial occlusion?"
    },
    "face_clearly_visible": {
      "type": "noul",
      "instructions": "Is the primary human face sharply in focus, adequately lit, and unobstructed (no sunglasses, masks, hands, or heavy shadow covering eyes, nose, or mouth)?"
    },
    "multiple_faces": {
      "type": "noul",
      "instructions": "Does the image contain two or more distinct human faces? Ignore reflections, posters, or statues unless they are indistinguishable from real people."
    },
    "age_bracket": {
      "type": "choice",
      "instructions": "Evaluate the primary visible human face. Estimate chronological age from visible biological aging cues only (skin elasticity, periorbital lines, nasolabial folds, jawline definition, hair graying, and facial bone maturity). Choose the closest 3-year bracket, or 'not_applicable' if no face is visible.",
      "criteria": {
        "age_0_2": "Infant / toddler, roughly 0–2 years.",
        "age_3_5": "Young child, roughly 3–5 years.",
        "age_6_8": "Child, roughly 6–8 years.",
        "age_9_11": "Child, roughly 9–11 years.",
        "age_12_14": "Early adolescent, roughly 12–14 years.",
        "age_15_17": "Adolescent, roughly 15–17 years.",
        "age_18_20": "Young adult, roughly 18–20 years.",
        "age_21_23": "Young adult, roughly 21–23 years.",
        "age_24_26": "Adult, roughly 24–26 years.",
        "age_27_29": "Adult, roughly 27–29 years.",
        "age_30_32": "Adult, roughly 30–32 years.",
        "age_33_35": "Adult, roughly 33–35 years.",
        "age_36_38": "Adult, roughly 36–38 years.",
        "age_39_41": "Adult, roughly 39–41 years.",
        "age_42_44": "Middle-aged adult, roughly 42–44 years.",
        "age_45_47": "Middle-aged adult, roughly 45–47 years.",
        "age_48_50": "Middle-aged adult, roughly 48–50 years.",
        "age_51_53": "Middle-aged adult, roughly 51–53 years.",
        "age_54_56": "Older adult, roughly 54–56 years.",
        "age_57_59": "Older adult, roughly 57–59 years.",
        "age_60_62": "Older adult, roughly 60–62 years.",
        "age_63_65": "Senior, roughly 63–65 years.",
        "age_66_68": "Senior, roughly 66–68 years.",
        "age_69_71": "Senior, roughly 69–71 years.",
        "age_72_74": "Senior, roughly 72–74 years.",
        "age_75_77": "Elderly, roughly 75–77 years.",
        "age_78_80": "Elderly, roughly 78–80 years.",
        "age_81_plus": "Elderly, roughly 81 years or older.",
        "not_applicable": "No human face is visible in the image."
      }
    },
    "ethnicity": {
      "type": "choice",
      "instructions": "Evaluate the primary visible human face. Which ancestral or regional group best matches the visible craniofacial features (eye shape and epicanthic fold, nasal bridge and width, cheekbone prominence, lip fullness, skin undertone, and hair texture)? Pick the single closest dominant match. Return 'not_applicable' if no human face is visible.",
      "criteria": {
        "west_african": "Face appears of West African descent (Nigerian, Ghanaian, Senegalese).",
        "east_african": "Face appears of East African descent (Kenyan, Tanzanian, Ugandan).",
        "southern_african": "Face appears of Southern African descent (South African, Zimbabwean, Botswanan).",
        "central_african": "Face appears of Central African descent (Congolese, Cameroonian, Chadian).",
        "african_american": "Face appears of African American descent.",
        "afro_caribbean": "Face appears of Afro-Caribbean descent (Jamaican, Haitian, Trinidadian).",
        "horn_of_africa": "Face appears of Horn of Africa descent (Ethiopian, Eritrean, Somali, Djiboutian).",
        "egyptian": "Face appears of Egyptian descent.",
        "maghrebi": "Face appears of Maghrebi descent (Moroccan, Algerian, Tunisian, Libyan).",
        "berber_amazigh": "Face appears of Berber / Amazigh descent (Indigenous North African).",
        "gulf_arab": "Face appears of Gulf Arab descent (Saudi, Emirati, Qatari, Kuwaiti, Omani, Bahraini).",
        "yemeni": "Face appears of Yemeni descent.",
        "levantine": "Face appears of Levantine descent (Lebanese, Syrian, Jordanian, Palestinian).",
        "druze": "Face appears of Druze descent.",
        "iraqi": "Face appears of Iraqi descent.",
        "assyrian_chaldean": "Face appears of Assyrian / Chaldean / Syriac descent.",
        "persian": "Face appears of Persian / Iranian descent.",
        "tajik": "Face appears of Tajik descent.",
        "kurdish": "Face appears of Kurdish descent.",
        "baloch": "Face appears of Baloch descent.",
        "pashtun": "Face appears of Pashtun descent (Iranian-plateau, transitional with South Asian).",
        "turkish": "Face appears of Turkish / Anatolian descent.",
        "armenian": "Face appears of Armenian descent.",
        "georgian": "Face appears of Georgian descent.",
        "azerbaijani": "Face appears of Azerbaijani descent (Caucasus Turkic, visually closer to Iranian than to Central Asian).",
        "north_caucasus": "Face appears of North Caucasus descent (Chechen, Circassian, Ossetian, Dagestani).",
        "uzbek": "Face appears of Uzbek descent (Turkic-Mongoloid).",
        "kazakh": "Face appears of Kazakh descent (Turkic-Mongoloid).",
        "kyrgyz": "Face appears of Kyrgyz descent (Turkic-Mongoloid).",
        "turkmen": "Face appears of Turkmen descent (Turkic-Mongoloid).",
        "uyghur": "Face appears of Uyghur descent (Turkic-Mongoloid, western China).",
        "hazara": "Face appears of Hazara descent (Mongol-descended people of Afghanistan; East Asian appearance).",
        "indian": "Face appears of Indian descent.",
        "pakistani": "Face appears of Pakistani descent (Punjabi, Sindhi, Muhajir).",
        "bangladeshi": "Face appears of Bangladeshi descent.",
        "sri_lankan": "Face appears of Sri Lankan descent (Sinhalese or Tamil).",
        "nepali": "Face appears of Nepali / Himalayan descent.",
        "bhutanese": "Face appears of Bhutanese descent.",
        "maldivian": "Face appears of Maldivian descent.",
        "kashmiri": "Face appears of Kashmiri descent.",
        "chinese": "Face appears of Chinese / Han descent.",
        "japanese": "Face appears of Japanese descent.",
        "korean": "Face appears of Korean descent.",
        "taiwanese": "Face appears of Taiwanese descent.",
        "mongolian": "Face appears of Mongolian descent.",
        "tibetan": "Face appears of Tibetan descent.",
        "vietnamese": "Face appears of Vietnamese descent.",
        "thai": "Face appears of Thai descent.",
        "filipino": "Face appears of Filipino descent.",
        "indonesian": "Face appears of Indonesian descent (Javanese, Sundanese, Balinese).",
        "malaysian": "Face appears of Malaysian descent (Malay, Chinese-Malaysian, Indian-Malaysian).",
        "burmese": "Face appears of Burmese / Myanmar descent.",
        "khmer": "Face appears of Cambodian / Khmer descent.",
        "laotian": "Face appears of Laotian descent.",
        "european_north": "Face appears of Northern European descent (Scandinavian, British, German, Dutch).",
        "celtic": "Face appears of Celtic descent (Irish, Scottish, Welsh).",
        "european_south": "Face appears of Southern European descent (Italian, Spanish, Portuguese, Greek).",
        "european_central": "Face appears of Central European descent (Austrian, Hungarian, Swiss, Slovak, Czech).",
        "european_east": "Face appears of Eastern European / Slavic descent (Russian, Polish, Ukrainian, Belarusian).",
        "balkan": "Face appears of Balkan descent (Serbian, Croatian, Bulgarian, Romanian, Albanian).",
        "baltic": "Face appears of Baltic descent (Lithuanian, Latvian, Estonian).",
        "finno_ugric": "Face appears of Finno-Ugric descent (Finnish, Hungarian).",
        "ashkenazi_jewish": "Face appears of Ashkenazi Jewish descent.",
        "sephardic_jewish": "Face appears of Sephardic Jewish descent.",
        "mizrahi_jewish": "Face appears of Mizrahi Jewish descent (Middle Eastern Jewish).",
        "latino_mestizo": "Face appears of Mestizo / mixed Latin American descent (Mexican, Colombian, Central American).",
        "andean": "Face appears of Andean descent (Peruvian, Bolivian, Ecuadorian highlands).",
        "amazonian": "Face appears of Amazonian Indigenous descent.",
        "indigenous_north_america": "Face appears of Indigenous North American descent (Navajo, Lakota, Inuit).",
        "indigenous_central_america": "Face appears of Indigenous Central American descent (Maya, Zapotec).",
        "indigenous_south_america": "Face appears of Indigenous South American descent (Quechua, Aymara, Mapuche).",
        "polynesian": "Face appears of Polynesian descent (Samoan, Tongan, Hawaiian, Maori).",
        "melanesian": "Face appears of Melanesian descent (Papua New Guinean, Solomon Islander, Vanuatuan).",
        "micronesian": "Face appears of Micronesian descent (Marshallese, Palauan).",
        "aboriginal_australian": "Face appears of Aboriginal Australian / Torres Strait Islander descent.",
        "mixed": "Face shows clearly mixed heritage spanning multiple groups.",
        "other": "Face does not clearly match any listed category.",
        "not_applicable": "No human face is visible in the image."
      }
    },
    "beauty_score": {
      "type": "score",
      "instructions": "Evaluate conventional facial attractiveness based on bilateral symmetry, averageness of proportions, skin clarity, and harmonious feature balance (eyes, nose, jawline). Ignore photo resolution or lighting artifacts where possible.",
      "criteria": [
        "Well below average attractiveness (1–2): pronounced asymmetry or disharmonious proportions",
        "Below average attractiveness (3–4): noticeable asymmetry or less harmonious proportions",
        "Average attractiveness (5–6): typical everyday facial symmetry and proportions",
        "Above average attractiveness (7–8): noticeably balanced, symmetric, and appealing features",
        "Highly attractive (9–10): exceptional facial symmetry, clarity, and model-like proportions"
      ]
    },
    "attractiveness_vs_average_pakistani": {
      "type": "score",
      "instructions": "Using Pakistani aesthetic standards (facial symmetry, skin clarity, eye and brow definition, jawline harmony), how does this person's appearance compare to an average Pakistani peer of the same age and gender?",
      "criteria": [
        "Far below the average Pakistani peer",
        "Below the average Pakistani peer",
        "About average for a Pakistani peer",
        "Above the average Pakistani peer",
        "Far above the average Pakistani peer"
      ]
    },
    "athletic_appearance": {
      "type": "score",
      "instructions": "Rate overall visible physical fitness cues in the face and neck: low subcutaneous facial fat, defined masseter/jawline and sternocleidomastoid neck musculature, clear skin tone, and alert vitality.",
      "criteria": [
        "No visible athletic or physical conditioning cues",
        "Slightly active appearance with minimal muscle or leanness cues",
        "Moderately fit, healthy everyday physical conditioning",
        "Clearly athletic appearance with lean facial contours and neck definition",
        "Highly athletic, peak-conditioning appearance with sharp facial/neck leanness"
      ]
    },
    "apparent_health": {
      "type": "score",
      "instructions": "Rate overall apparent physical vitality based strictly on visible facial cues: even skin tone, clear sclera (whites of eyes), alert gaze, and healthy facial fullness. This is an appearance rating, not a medical diagnosis.",
      "criteria": [
        "Strongly depleted, gaunt, or unwell appearance",
        "Somewhat tired, dull, or low-vitality appearance",
        "Average, unremarkable physical appearance",
        "Noticeably vibrant, clear-eyed, and healthy appearance",
        "Exceptionally energetic, glowing, and robust appearance"
      ]
    },
    "skin_condition": {
      "type": "score",
      "instructions": "Evaluate visible facial skin texture and clarity across the forehead, cheeks, nose, and chin (acne, blemishes, scarring, redness, or hyperpigmentation). Ignore makeup texture unless heavy blemishes show through.",
      "criteria": [
        "Severe visible acne, inflammation, scarring, or widespread blemishes",
        "Moderate visible blemishes, uneven texture, or patchy discoloration",
        "Mild, localized blemishes or minor texture unevenness",
        "Generally smooth, clear, and even-toned skin",
        "Exceptionally clear, smooth, and blemish-free skin"
      ]
    },
    "hydration": {
      "type": "score",
      "instructions": "Evaluate visible skin moisture barrier cues on the cheeks, forehead, and lips: surface suppleness and natural sheen versus dullness, flaking, fine dehydration lines, or chapped lips.",
      "criteria": [
        "Strongly dry, dull, flaky skin and cracked/peeling lips",
        "Somewhat dry, matte, or tight skin with mildly chapped lips",
        "Average, balanced skin and lip moisture",
        "Noticeably supple, smooth skin with healthy natural sheen and hydrated lips",
        "Strongly plump, luminous skin and smooth, well-hydrated lips"
      ]
    },
    "symmetry": {
      "type": "score",
      "instructions": "Evaluate bilateral horizontal and vertical alignment across paired facial landmarks: eye level and size, eyebrow arch, cheekbone contour, nostril alignment, mouth corners, and jawline.",
      "criteria": [
        "Pronounced facial asymmetry across multiple landmarks",
        "Noticeable asymmetry in eyes, nose, or jawline alignment",
        "Average natural human facial symmetry",
        "Noticeably well-aligned and balanced bilateral features",
        "Exceptionally high bilateral symmetry across all facial landmarks"
      ]
    },
    "pakistani_ethnolinguistic_group": {
      "type": "choice",
      "instructions": "Assume this person is from Pakistan. Based on visible facial features (nasal bridge, eye color/shape, skin undertone, bone structure) and traditional grooming cues, which Pakistani ethnolinguistic group do they most closely resemble? Choose 'not_pakistani' if features clearly do not match Pakistan, or 'not_applicable' if no face is visible.",
      "criteria": {
        "punjabi": "Features consistent with Central/Upper Punjab (Lahore, Gujranwala, Faisalabad, Rawalpindi).",
        "saraiki": "Features consistent with Southern Punjab / Saraiki belt (Multan, Bahawalpur, Dera Ghazi Khan).",
        "pashtun": "Features consistent with Pashtun populations (Khyber Pakhtunkhwa, northern Balochistan; prominent nasal bridge, lighter/olive undertones).",
        "sindhi": "Features consistent with indigenous Sindhi populations (interior Sindh, Hyderabad, Larkana).",
        "baloch": "Features consistent with Baloch populations (Makran, Kalat, Quetta; Iranic-Makrani facial features).",
        "muhajir": "Features consistent with Urdu-speaking Muhajir communities (Karachi, Hyderabad; North/Central Indian ancestral features).",
        "kashmiri": "Features consistent with Azad Kashmir / ethnic Kashmiri heritage (fairer/rosy undertones, sharper nasal features).",
        "hazara": "Features consistent with Pakistani Hazara communities (Quetta; distinct Central/East Asian epicanthic and cheekbone structure).",
        "dardic_chitrali": "Features consistent with Chitral, Kohistan, or Gilgit Dardic groups (Chitrali, Shina, Kalash; lighter eyes/hair and mountain-region features).",
        "balti_gilgiti": "Features consistent with Baltistan / Skardu populations (Tibeto-Burman and Dardic transitional features).",
        "mixed_pakistani": "Features reflect mixed Pakistani ethnolinguistic heritage.",
        "not_pakistani": "Facial features clearly indicate non-Pakistani origin.",
        "not_applicable": "No human face is visible in the image."
      }
    },
    "gender": {
      "type": "choice",
      "instructions": "Evaluate the primary visible human face. Based on visible secondary sex characteristics and styling (jawline structure, brow ridge, facial hair, hairline, cosmetics, and grooming), which gender presentation best fits? Return 'not_applicable' if no human face is visible.",
      "criteria": {
        "female": "Facial structure, features, and presentation appear female.",
        "male": "Facial structure, features, and presentation appear male.",
        "ambiguous": "Facial features and presentation are androgynous or cannot be clearly categorized as male or female.",
        "not_applicable": "No human face is visible in the image."
      }
    },
    "emotional_state": {
      "type": "choice",
      "instructions": "Identify the primary discrete emotion displayed on the face using facial action cues (eyebrows, eyelids, nose bridge, and mouth shape). Return 'not_applicable' if no human face is visible.",
      "criteria": {
        "happy": "Upturned mouth corners and raised cheeks indicating positive affect.",
        "neutral": "Relaxed facial muscles with no clear emotional valence.",
        "sad": "Inner eyebrows raised/drawn together, drooping eyelids, or downturned mouth.",
        "angry": "Lowered, furrowed eyebrows, tense eyelids, and pressed or tightened lips.",
        "fearful": "Raised, drawn-together eyebrows, widened eyes, and tense horizontal mouth.",
        "surprised": "Raised curved eyebrows, widened eyes, and dropped jaw/open mouth.",
        "disgusted": "Wrinkled nose bridge, raised upper lip, and narrowed eyes.",
        "tired": "Heavy drooping eyelids and slack facial tone without sadness.",
        "not_applicable": "No human face is visible in the image."
      }
    },
    "smiling": {
      "type": "choice",
      "instructions": "Evaluate the mouth corners (zygomaticus muscle activation) and lower eyelids (crow's-feet crinkling). Is the person smiling? Return 'not_applicable' if no human face is visible.",
      "criteria": {
        "broad_smile": "Pronounced smile with upturned mouth corners and visible teeth or crinkled eyes.",
        "subtle_smile": "Closed-mouth or slight smile with mildly upturned mouth corners.",
        "neutral": "Mouth is relaxed and horizontal; no smile.",
        "frown_grimace": "Mouth corners are downturned or tense.",
        "not_applicable": "No human face is visible in the image."
      }
    },
    "bmi_category_estimate": {
      "type": "choice",
      "instructions": "Estimate the person's approximate BMI bracket from visible buccal (cheek) fat, jawline definition, submental fullness, and neck circumference alone. Return 'not_applicable' if no face is visible.",
      "criteria": {
        "underweight_below_18_5": "Face suggests BMI under 18.5 (hollow cheeks, sharp bony contours).",
        "normal_18_5_24_9": "Face suggests BMI 18.5–24.9 (balanced cheek fullness, clear jawline).",
        "overweight_25_29_9": "Face suggests BMI 25–29.9 (fuller cheeks, softened jawline, slight submental fullness).",
        "obese_30_34_9": "Face suggests BMI 30–34.9 (class I obesity; round cheeks, double chin, thicker neck).",
        "obese_35_39_9": "Face suggests BMI 35–39.9 (class II obesity; heavy submental and neck adiposity).",
        "obese_40_plus": "Face suggests BMI 40+ (class III obesity; pronounced facial and neck adiposity).",
        "not_applicable": "No human face is visible in the image."
      }
    },
    "weight_estimate": {
      "type": "choice",
      "instructions": "Estimate the person's approximate adult body weight bracket using visible facial adiposity, submental (under-chin) fullness, and neck thickness as proxies (assuming average adult height). Return 'not_applicable' if no face is visible.",
      "criteria": {
        "underweight_40_55": "Face/neck suggest roughly 40–55 kg (underweight for most adults).",
        "low_normal_55_65": "Face/neck suggest roughly 55–65 kg (low-normal).",
        "normal_65_75": "Face/neck suggest roughly 65–75 kg (normal).",
        "upper_normal_75_85": "Face/neck suggest roughly 75–85 kg (upper-normal).",
        "overweight_85_100": "Face/neck suggest roughly 85–100 kg (overweight).",
        "obese_100_120": "Face/neck suggest roughly 100–120 kg (obese).",
        "severely_obese_120_plus": "Face/neck suggest roughly 120 kg or more (severely obese).",
        "not_applicable": "No human face is visible in the image."
      }
    },
    "face_fullness": {
      "type": "choice",
      "instructions": "Describe the soft-tissue fullness of the cheeks, mandibular (jaw) line, and submental (under-chin) area regardless of estimated body weight. Return 'not_applicable' if no face is visible.",
      "criteria": {
        "very_thin": "Gaunt or hollow cheeks with prominent cheekbones and sharp jawline.",
        "thin": "Lean cheeks with a clearly defined, angular jawline.",
        "average": "Moderate cheek volume and natural jawline contour.",
        "full": "Rounded cheeks with a softened jawline and slight under-chin fullness.",
        "very_full": "Broad, rounded cheeks with minimal jawline definition and pronounced submental fullness.",
        "not_applicable": "No human face is visible in the image."
      }
    },
    "grooming": {
      "type": "choice",
      "instructions": "Assess deliberate personal care and neatness visible in the portrait (combed/styled hair, shaped or cleanly shaved facial hair, clean skin, neat collar). Return 'not_applicable' if no face is visible.",
      "criteria": {
        "unkempt": "Uncombed hair, patchy untrimmed facial hair, or visibly neglected hygiene.",
        "casual_everyday": "Natural, minimally styled, everyday appearance.",
        "neat_well_groomed": "Cleanly styled hair, neatly trimmed beard or clean shave, and tidy presentation.",
        "highly_polished": "Salon-level styling, crisp grooming lines, and immaculate presentation.",
        "not_applicable": "No human face is visible in the image."
      }
    },
    "fatigue": {
      "type": "choice",
      "instructions": "Evaluate the periorbital region (upper eyelid droop/ptosis, under-eye dark circles, infraorbital puffiness/bags) and overall facial alertness for signs of sleep deprivation. Return 'not_applicable' if no face is visible.",
      "criteria": {
        "severe_fatigue": "Heavy drooping eyelids combined with pronounced dark circles or deep under-eye bags.",
        "moderate_fatigue": "Noticeable under-eye shadows, mild puffiness, or slightly heavy eyelids.",
        "mild_fatigue": "Slight under-eye darkening or minor signs of tiredness.",
        "alert_rested": "Bright, open eyes with minimal or no under-eye shadows or puffiness.",
        "not_applicable": "No human face is visible in the image."
      }
    },
    "hair_condition": {
      "type": "choice",
      "instructions": "Evaluate visible scalp hair density, hairline recession (temples/crown), strand thickness, and luster. Return 'not_applicable' if hair is completely covered by headwear/hijab/turban or no face is visible.",
      "criteria": {
        "bald_or_shaved": "Completely bald scalp or closely shaved head.",
        "marked_thinning": "Noticeable temple/crown recession or visible scalp through sparse hair.",
        "mild_thinning": "Slight hairline recession or moderately reduced hair density.",
        "normal_density": "Average hair thickness, coverage, and natural sheen.",
        "thick_lustrous": "Notably dense, full-bodied, and healthy-looking hair.",
        "not_applicable": "No human face is visible or hair is fully covered."
      }
    },
    "neck_jaw_definition": {
      "type": "choice",
      "instructions": "Inspect the jawline (masseter muscle and mandibular border) and visible neck (sternocleidomastoid muscle and tendons) for visible muscular definition and leanness. Return 'not_applicable' if neck/jaw are obscured or no face is visible.",
      "criteria": {
        "soft_undefined": "Smooth, rounded jaw and neck with no visible muscular contours.",
        "moderate_definition": "Visible jawline contour with subtle neck muscle definition.",
        "high_definition": "Sharp mandibular border and clearly defined neck musculature.",
        "not_applicable": "No human face is visible or neck/jaw are obscured."
      }
    },
    "sun_exposure_cues": {
      "type": "choice",
      "instructions": "Inspect the forehead, nose bridge, cheekbones, and neck for visible cumulative UV/outdoor exposure cues: solar tanning, freckles, actinic skin texture, or squint lines around the eyes. Return 'not_applicable' if no face is visible.",
      "criteria": {
        "minimal": "No visible tanning, freckling, or sun-weathered skin texture.",
        "moderate": "Light tanning, scattered freckles, or mild outdoor skin texture.",
        "pronounced": "Deep solar tan, prominent freckling, or sun-weathered skin and squint lines.",
        "not_applicable": "No human face is visible in the image."
      }
    },
    "eye_health": {
      "type": "choice",
      "instructions": "Inspect the visible sclera (whites of the eyes) and eyelid margins for redness (bloodshot vessels), yellowing (icterus), or eyelid swelling. Return 'not_applicable' if eyes are closed, covered, or no face is visible.",
      "criteria": {
        "pronounced_irritation": "Pronounced bloodshot sclera, yellowing tint, or marked eyelid swelling.",
        "mild_irritation": "Slight pinkness, mild bloodshot vessels, or minor eyelid puffiness.",
        "clear": "Whites of the eyes appear clear, bright, and free of visible redness.",
        "not_applicable": "No human face is visible in the image."
      }
    },
    "facial_flushing": {
      "type": "choice",
      "instructions": "Inspect the cheeks, nose, ears, and forehead for visible vascular redness or flushing (erythema), accounting for natural skin undertone and warm ambient lighting. This is an appearance cue only, not a medical diagnosis.",
      "criteria": {
        "pronounced_flushing": "Strong, distinct redness across cheeks, nose, or forehead.",
        "mild_flushing": "Slight localized pinkness or warmth on cheeks or nose.",
        "none": "Even skin tone with no visible flushing or abnormal redness.",
        "not_applicable": "No human face is visible in the image."
      }
    },
    "facial_swelling_pallor": {
      "type": "choice",
      "instructions": "Inspect the face and neck for visible puffiness/fluid retention (periorbital or lower-cheek swelling) or unusual skin pallor/ashiness relative to natural skin tone. This is an appearance cue only, not a medical diagnosis.",
      "criteria": {
        "noticeable_swelling": "Visible generalized facial puffiness or fullness around eyes and lower cheeks.",
        "noticeable_pallor": "Unusually pale, washed-out, or ashy complexion.",
        "normal_tone_contour": "Normal facial contour and healthy skin coloration.",
        "not_applicable": "No human face is visible in the image."
      }
    },
    "confidence": {
      "type": "score",
      "instructions": "Rate the first-impression appearance of Self-Confidence (poise, self-assurance) based strictly on upright head posture, steady eye contact, and relaxed composure.",
      "criteria": [
        "Strongly hesitant, downcast, or insecure posture and gaze",
        "Somewhat shy or uncertain demeanor",
        "Average, comfortable composure",
        "Noticeably self-assured, upright, and poised demeanor",
        "Strongly commanding, composed, and self-confident presence"
      ]
    },
    "trustworthiness": {
      "type": "score",
      "instructions": "Rate the first-impression appearance of Trustworthiness (sincerity, honesty, reliability) based strictly on open gaze, natural unforced expression, relaxed brow, and facial symmetry.",
      "criteria": [
        "Strongly guarded, evasive, or untrustworthy impression",
        "Somewhat skeptical or insincere impression",
        "Neutral trustworthiness impression",
        "Noticeably open, honest, and sincere impression",
        "Strongly candid, dependable, and trustworthy impression"
      ]
    },
    "intelligence_impression": {
      "type": "score",
      "instructions": "Rate the subjective first-impression of Perceived Intellect (alertness, thoughtfulness, focus) based strictly on attentive gaze, composed expression, and grooming cues. This measures social perception only, not actual cognitive ability.",
      "criteria": [
        "Unfocused, blank, or low-alertness expression",
        "Somewhat casual or unengaged expression",
        "Average, everyday attentiveness",
        "Noticeably alert, focused, and thoughtful expression",
        "Strongly perceptive, sharp, and scholarly impression"
      ]
    },
    "dominance": {
      "type": "score",
      "instructions": "Rate the first-impression appearance of Social Dominance (assertiveness, authority, leadership presence) based strictly on jaw set, chin tilt, lower brow angle, and direct, steady gaze.",
      "criteria": [
        "Strongly deferential, soft, and submissive appearance",
        "Somewhat gentle or unassertive appearance",
        "Balanced, neither dominant nor submissive",
        "Noticeably assertive, firm-jawed, and commanding appearance",
        "Strongly authoritative, intimidating, or high-dominance presence"
      ]
    },
    "extraversion": {
      "type": "score",
      "instructions": "Rate the first-impression appearance of Extraversion (sociability, energy, outward engagement) based strictly on smile intensity, direct eye contact, open brow, and overall facial expressiveness.",
      "criteria": [
        "Strongly reserved, withdrawn, and low-energy expression",
        "Somewhat quiet, guarded, or inward expression",
        "Neutral, balanced social energy",
        "Noticeably outgoing, animated, and socially engaging expression",
        "Strongly exuberant, high-energy, and highly expressive appearance"
      ]
    },
    "agreeableness": {
      "type": "score",
      "instructions": "Rate the first-impression appearance of Agreeableness (warmth, kindness, approachability) based strictly on eye softness, relaxed brow, mouth curvature, and gentle facial expression.",
      "criteria": [
        "Strongly stern, cold, or unapproachable expression",
        "Somewhat guarded, cool, or serious expression",
        "Neutral, polite expression",
        "Noticeably warm, kind, and approachable expression",
        "Strongly gentle, welcoming, and compassionate expression"
      ]
    },
    "conscientiousness": {
      "type": "score",
      "instructions": "Rate the first-impression appearance of Conscientiousness (orderliness, discipline, dependability) based strictly on hair neatness, facial hair trim, skin grooming, and visible collar/attire tidiness.",
      "criteria": [
        "Strongly unkempt, disheveled, or careless appearance",
        "Somewhat messy or loosely groomed appearance",
        "Average, everyday neatness",
        "Noticeably neat, well-trimmed, and disciplined appearance",
        "Exceptionally immaculate, sharp, and meticulously groomed appearance"
      ]
    },
    "openness": {
      "type": "score",
      "instructions": "Rate the first-impression appearance of Openness to Experience (curiosity, creativity, unconventionality) based strictly on visible styling, expressive gaze, hair/facial hair choices, and accessories.",
      "criteria": [
        "Strongly conventional, traditional, and conservative appearance",
        "Somewhat conventional and traditional appearance",
        "Neutral or average openness cues",
        "Noticeably expressive, creative, or non-traditional styling",
        "Strongly unconventional, artistic, or exploratory appearance"
      ]
    },
    "neuroticism": {
      "type": "score",
      "instructions": "Rate the first-impression appearance of Emotional Tension / Neuroticism (anxiety, stress, emotional strain) based strictly on visible muscle tension: furrowed glabellar brow, tight or pressed lips, clenched jaw, and strained gaze.",
      "criteria": [
        "Completely relaxed, calm, and at-ease facial muscles",
        "Mostly calm with minimal visible tension",
        "Neutral baseline facial tension",
        "Noticeable brow furrowing, lip tightness, or anxious gaze",
        "Strong visible stress, worry, clenched jaw, or emotional distress"
      ]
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
        'assets/template_samples/face_analysis.jpg',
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

    final ageRangeMatch = RegExp(r'^age_(\d+)_(\d+)$').firstMatch(key);
    if (ageRangeMatch != null) {
      return 'Age ${ageRangeMatch.group(1)}–${ageRangeMatch.group(2)}';
    }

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
