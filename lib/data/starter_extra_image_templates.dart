import '../models/decision_template.dart';
import 'starter_template_builder.dart';

/// Nine additional image-based preloaded starter templates covering desk setups,
/// dating profiles, vehicles, handwriting, haircuts, sneakers/watches,
/// photography, home cooking/fridges, and houseplants.
class StarterExtraImageTemplates {
  StarterExtraImageTemplates._();

  static List<DecisionTemplate> buildAll({required DateTime baseTimestamp}) {
    return <DecisionTemplate>[
      _buildDeskSetupRoast(baseTimestamp.subtract(const Duration(seconds: 40))),
      _buildDatingProfileAudit(
        baseTimestamp.subtract(const Duration(seconds: 35)),
      ),
      _buildCarBikeVibe(baseTimestamp.subtract(const Duration(seconds: 30))),
      _buildHandwritingDecoder(
        baseTimestamp.subtract(const Duration(seconds: 25)),
      ),
      _buildHaircutGlowUp(baseTimestamp.subtract(const Duration(seconds: 20))),
      _buildSneakerWatchFlex(
        baseTimestamp.subtract(const Duration(seconds: 15)),
      ),
      _buildPhotographyCritic(
        baseTimestamp.subtract(const Duration(seconds: 10)),
      ),
      _buildHomeChefFridge(baseTimestamp.subtract(const Duration(seconds: 5))),
      _buildHouseplantDoctor(baseTimestamp),
    ];
  }

  static DecisionTemplate _buildDeskSetupRoast(DateTime timestamp) {
    return StarterTemplateBuilder.fromRawJson(
      id: 'starter_desk_setup_roast',
      name: 'Desk & Room Setup Roast',
      description:
          'Snap your workspace, gaming desk, or bedroom corner — rates cable management, lighting, ergonomics, clutter chaos, and assigns your official desk archetype.',
      mediaType: MediaType.image,
      timestamp: timestamp,
      questionTitleOverrides: const <String, String>{
        'ergonomics_and_lighting_score': 'Ergonomics & Lighting Score',
        'minimalism_vs_chaos_score': 'Minimalism vs Chaos Score',
      },
      choiceLabelOverrides: const <String, String>{
        'minimalist_ceo_aesthetic': 'Minimalist CEO Aesthetic',
        '3am_gamer_rgb_cavern': '3 AM Gamer RGB Cavern',
        'creative_controlled_chaos': 'Creative Controlled Chaos',
        'student_exam_survival_bunker': 'Student Exam Survival Bunker',
        'cozy_lofi_study_nook': 'Cozy Lo-Fi Study Nook',
        'hiding_spaghetti_under_desk': 'Hiding Spaghetti Under the Desk',
        'deep_work_machine': 'Deep-Work Machine',
        'scroll_tiktok_every_10_mins': 'Scrolls Socials Every 10 Mins',
      },
      rawJson: r'''
{
  "questions": {
    "has_workspace_or_room": {
      "type": "noul",
      "instructions": "Does the image clearly show a desk, workstation, gaming setup, study table, or indoor room area as a primary subject?"
    },
    "setup_clearly_visible": {
      "type": "noul",
      "instructions": "Is the workspace well-lit and framed wide enough to inspect the monitor/laptop, surface clutter, lighting, and cable routing?"
    },
    "has_visible_cable_clutter": {
      "type": "noul",
      "instructions": "Are tangled charging cords, power strips, or loose wires visibly hanging or sprawled across the desk or floor?"
    },
    "cable_management_score": {
      "type": "score",
      "instructions": "Rate how cleanly cables, chargers, and peripherals are hidden or routed.",
      "criteria": [
        "Spaghetti explosion (1–2): tangled nest of wires everywhere",
        "Loose and messy (3–4): several visible chargers and drooping cords",
        "Acceptable everyday setup (5–6): minor cords visible around devices",
        "Clean and intentional (7–8): neatly routed wires with minimal distractions",
        "Wireless showroom perfection (9–10): zero visible cables, spotless routing"
      ]
    },
    "ergonomics_and_lighting_score": {
      "type": "score",
      "instructions": "Evaluate monitor height, seating/desk posture comfort, ambient light balance, and eye-strain friendliness.",
      "criteria": [
        "Back-pain simulator (1–2): hunched laptop setup, harsh glare, or dark cave",
        "Basic starter desk (3–4): cramped surface or uneven lighting",
        "Comfortable everyday desk (5–6): functional height and decent light",
        "Well-tuned workspace (7–8): solid screen alignment, lamp/daylight, and clean posture",
        "Executive ergonomic studio (9–10): ideal monitor elevation, soft bias lighting, and dream comfort"
      ]
    },
    "minimalism_vs_chaos_score": {
      "type": "score",
      "instructions": "Rate overall desk tidiness and visual calm (1 = total clutter chaos, 5 = ultra-clean zen minimalism).",
      "criteria": [
        "Disaster zone (1–2): stacked mugs, papers, snacks, and zero free surface",
        "Lived-in clutter (3–4): scattered notebooks, gadgets, and random items",
        "Balanced everyday desk (5–6): functional tools with light personal items",
        "Clean and curated (7–8): intentional decor, clear mat, and tidy zones",
        "Zen architectural minimalism (9–10): spotless surface where every object earns its place"
      ]
    },
    "focus_readiness_score": {
      "type": "score",
      "instructions": "Rate how easy it would be to sit down right now and finish 2 hours of deep, focused work here.",
      "criteria": [
        "Instant distraction trap (1–2): cluttered or gaming-heavy with zero work space",
        "Mildly distracting (3–4): needs a 10-minute cleanup before starting",
        "Workable everyday spot (5–6): gets the job done",
        "High-focus zone (7–8): inviting, organized, and primed for productivity",
        "Peak flow-state cockpit (9–10): built for effortless deep work"
      ]
    },
    "desk_archetype": {
      "type": "choice",
      "instructions": "Assign the closest workspace personality archetype based on lighting, gear, and decor. Return 'not_applicable' if no workspace is visible.",
      "criteria": {
        "minimalist_ceo_aesthetic": "Clean wood/white desk, muted tones, sleek laptop or ultrawide monitor, zero clutter.",
        "3am_gamer_rgb_cavern": "RGB LEDs, dual monitors, gaming chair/peripherals, and late-night battle-station energy.",
        "creative_controlled_chaos": "Sketches, cameras, sticky notes, plants, and artistic personality everywhere.",
        "student_exam_survival_bunker": "Open textbooks, notebooks, coffee/tea mugs, and deadline adrenaline.",
        "cozy_lofi_study_nook": "Warm desk lamp, soft decor, plants, and chill rainy-day study vibes.",
        "not_applicable": "No workspace or desk setup is visible."
      }
    },
    "productivity_prediction": {
      "type": "choice",
      "instructions": "Playfully predict what actually happens when the owner sits at this desk. Return 'not_applicable' if no workspace is visible.",
      "criteria": {
        "deep_work_machine": "Ships major projects and clears to-do lists before noon.",
        "hiding_spaghetti_under_desk": "Looks immaculate on camera, suspiciously chaotic below desk level.",
        "scroll_tiktok_every_10_mins": "Starts with big goals, ends up 30 browser tabs deep in distractions.",
        "late_night_genius_bursts": "Quiet all day, unstoppable burst of brilliance between midnight and 3 AM.",
        "not_applicable": "No workspace or desk setup is visible."
      }
    },
    "mug_and_snack_vibe": {
      "type": "choice",
      "instructions": "Infer the desk's beverage/snack ecosystem from visible cups, bottles, or overall setup mood. Return 'not_applicable' if no workspace is visible.",
      "criteria": {
        "hydrated_minimalist": "Single clean water bottle or spotless desk with zero food crumbs.",
        "caffeine_fueled": "Coffee mug, iced cup, or chai glass right next to the keyboard.",
        "goblin_snack_hoarder": "Multiple cups, wrappers, or emergency midnight snacks within arm's reach.",
        "not_applicable": "No workspace or desk setup is visible."
      }
    }
  }
}
''',
    );
  }

  static DecisionTemplate _buildDatingProfileAudit(DateTime timestamp) {
    return StarterTemplateBuilder.fromRawJson(
      id: 'starter_dating_profile_audit',
      name: 'Dating Profile Photo Audit',
      description:
          'Test any potential dating-app photo before posting — scores right-swipe appeal, warmth, authenticity, lighting, best profile slot, and green-flag vs red-flag cues.',
      sampleImageAssets: const <String>[
        'assets/template_samples/dating_profile.jpg',
      ],
      mediaType: MediaType.image,
      timestamp: timestamp,
      questionTitleOverrides: const <String, String>{
        'lighting_and_framing_score': 'Lighting & Framing Score',
        'authenticity_vs_posed_score': 'Authenticity vs Over-Posed Score',
        'right_swipe_appeal_score': 'Right-Swipe Appeal Score',
      },
      choiceLabelOverrides: const <String, String>{
        'slot_1_main_photo': 'Slot 1 (Main Photo)',
        'slot_2_or_3_strong_support': 'Slot 2 or 3 (Strong Support)',
        'slot_4_plus_fun_bonus': 'Slot 4+ (Fun Bonus)',
        'replace_immediately': 'Replace Immediately',
        'golden_retriever_warmth': 'Golden Retriever Warmth',
        'mysterious_cool_adventurer': 'Mysterious Cool Adventurer',
        'polished_ambitious_catch': 'Polished Ambitious Catch',
        'trying_too_hard': 'Trying Too Hard',
        'accidental_blurry_selfie': 'Accidental Blurry Selfie',
        'genuine_smile_great_light': 'Genuine Smile & Great Light',
        'interesting_hobby_or_travel': 'Interesting Hobby or Travel Story',
        'sunglasses_or_hidden_face': 'Sunglasses or Hidden Face',
        'group_photo_guessing_game': 'Group-Photo Guessing Game',
        'awkward_bathroom_mirror': 'Awkward Bathroom Mirror',
      },
      rawJson: r'''
{
  "questions": {
    "has_clear_solo_subject": {
      "type": "noul",
      "instructions": "Does the image clearly show one primary person without making viewers guess which person owns the profile?"
    },
    "eyes_and_face_unobstructed": {
      "type": "noul",
      "instructions": "Are the subject's eyes and face clearly visible (no sunglasses, heavy filters, masks, or extreme distance)?"
    },
    "first_impression_warmth_score": {
      "type": "score",
      "instructions": "Rate how warm, friendly, and approachable the person appears at a 1-second glance.",
      "criteria": [
        "Cold or intimidating (1–2): stern glare, tense posture, or uninviting vibe",
        "Guarded or flat (3–4): blank stare or awkward expression",
        "Pleasant and polite (5–6): comfortable everyday look",
        "Warm and inviting (7–8): genuine smile, relaxed eyes, and welcoming energy",
        "Magnetic charm (9–10): effortless warmth that immediately makes people want to say hello"
      ]
    },
    "lighting_and_framing_score": {
      "type": "score",
      "instructions": "Evaluate camera angle, sharpness, natural lighting, and background cleanliness.",
      "criteria": [
        "Poor photo quality (1–2): blurry, harsh flash, unflattering low angle, or messy background",
        "Below average (3–4): dim lighting or awkward crop",
        "Decent casual shot (5–6): acceptable clarity and framing",
        "Flattering and crisp (7–8): clean lighting, sharp focus, and complementary backdrop",
        "Editorial portrait quality (9–10): golden-hour lighting, sharp depth, and flattering framing"
      ]
    },
    "authenticity_vs_posed_score": {
      "type": "score",
      "instructions": "Rate how candid, natural, and authentic the photo feels versus stiff, heavily filtered, or overly rehearsed.",
      "criteria": [
        "Heavily staged or filtered (1–2): unnatural pose, obvious heavy editing, or stiff smirk",
        "Slightly rehearsed (3–4): feels a bit forced for the camera",
        "Normal posed photo (5–6): standard camera-ready snapshot",
        "Natural and effortless (7–8): relaxed posture and believable candid energy",
        "Pure authentic magic (9–10): looks like a real great moment caught by a friend"
      ]
    },
    "right_swipe_appeal_score": {
      "type": "score",
      "instructions": "Rate overall dating-app effectiveness combining visual attractiveness, warmth, conversation-starter value, and photo quality.",
      "criteria": [
        "Likely left swipe (1–2): unflattering lighting, low effort, or confusing framing",
        "Below average impact (3–4): forgettable or too generic",
        "Solid usable photo (5–6): decent supporting picture",
        "Strong right-swipe winner (7–8): attractive, clear, and sparks curiosity",
        "Super-like / standout opener (9–10): instant stop-scrolling main-profile material"
      ]
    },
    "best_profile_slot": {
      "type": "choice",
      "instructions": "Recommend where this photo belongs in a 6-photo dating profile lineup. Return 'not_applicable' if no person is visible.",
      "criteria": {
        "slot_1_main_photo": "Clear face, great lighting, warm expression — belongs right at #1.",
        "slot_2_or_3_strong_support": "Great full-body, lifestyle, or candid shot to back up the main photo.",
        "slot_4_plus_fun_bonus": "Fun personality or activity shot best saved for later in the profile.",
        "replace_immediately": "Unflattering angle, blurry, cluttered, or confusing — swap this one out.",
        "not_applicable": "No person is clearly visible in the image."
      }
    },
    "vibe_projected": {
      "type": "choice",
      "instructions": "Identify the primary first-impression dating persona this photo projects. Return 'not_applicable' if no person is visible.",
      "criteria": {
        "golden_retriever_warmth": "Bright smile, friendly energy, and easygoing fun.",
        "mysterious_cool_adventurer": "Stylish, slightly aloof, intriguing travel or candid energy.",
        "polished_ambitious_catch": "Sharp grooming, put-together attire, and confident composure.",
        "trying_too_hard": "Over-posed flex, heavy filter, or overly dramatic stare.",
        "accidental_blurry_selfie": "Looks like it was taken in 2 seconds just to fill an empty slot.",
        "not_applicable": "No person is clearly visible in the image."
      }
    },
    "biggest_flag_cue": {
      "type": "choice",
      "instructions": "Pick the single strongest green-flag or yellow/red-flag visual cue viewers notice first. Return 'not_applicable' if no person is visible.",
      "criteria": {
        "genuine_smile_great_light": "Green flag: open smile, clear eyes, and flattering natural light.",
        "interesting_hobby_or_travel": "Green flag: built-in conversation starter showing real personality.",
        "sunglasses_or_hidden_face": "Yellow flag: hard to see eyes or true facial expression.",
        "group_photo_guessing_game": "Yellow flag: too many people in frame, unclear who the profile belongs to.",
        "awkward_bathroom_mirror": "Red/yellow flag: cluttered mirror selfie or harsh bathroom lighting.",
        "not_applicable": "No person is clearly visible in the image."
      }
    }
  }
}
''',
    );
  }

  static DecisionTemplate _buildCarBikeVibe(DateTime timestamp) {
    return StarterTemplateBuilder.fromRawJson(
      id: 'starter_car_bike_vibe',
      name: 'Car / Bike & Driver Vibe Check',
      description:
          'Snap any car, SUV, or motorcycle — scores exterior shine, road presence, customization taste, wash-day urgency, and your official driver archetype.',
      mediaType: MediaType.image,
      timestamp: timestamp,
      questionTitleOverrides: const <String, String>{
        'cleanliness_and_shine_score': 'Cleanliness & Shine Score',
        'customization_taste_score': 'Customization Taste Score',
      },
      choiceLabelOverrides: const <String, String>{
        'sedan_or_hatchback': 'Sedan or Hatchback',
        'suv_or_pickup_truck': 'SUV or Pickup Truck',
        'sports_or_supercar': 'Sports or Supercar',
        'motorcycle_or_scooter': 'Motorcycle or Scooter',
        'classic_vintage_ride': 'Classic / Vintage Ride',
        'speed_enthusiast': 'Speed Enthusiast',
        'practical_commuter': 'Practical Commuter',
        'weekend_show_off': 'Weekend Show-Off',
        'off_road_adventurer': 'Off-Road Adventurer',
        'classic_purist': 'Classic Purist',
        'showroom_spotless': 'Showroom Spotless',
        'light_road_dust': 'Light Road Dust',
        'needs_a_wash_this_weekend': 'Needs a Wash This Weekend',
        'write_wash_me_on_the_trunk': 'Write "Wash Me" on the Trunk',
      },
      rawJson: r'''
{
  "questions": {
    "has_vehicle": {
      "type": "noul",
      "instructions": "Does the image clearly show a real car, truck, SUV, motorcycle, or scooter as a primary subject?"
    },
    "vehicle_clearly_visible": {
      "type": "noul",
      "instructions": "Is the vehicle well-lit and framed clearly enough to judge body paint, wheels, cleanliness, and styling?"
    },
    "has_visible_mods": {
      "type": "noul",
      "instructions": "Does the vehicle appear to have aftermarket modifications (custom rims, body kit, spoiler, wrap, tinted headlights, or custom exhaust)?"
    },
    "cleanliness_and_shine_score": {
      "type": "score",
      "instructions": "Rate the exterior cleanliness, paint gloss, wheel condition, and detailing polish.",
      "criteria": [
        "Mud & dust covered (1–2): thick dirt, water spots, or neglected exterior",
        "Daily grime (3–4): noticeable road dust and dull wheels",
        "Decent everyday clean (5–6): reasonably tidy commuter condition",
        "Freshly washed & glossy (7–8): crisp reflections, clean rims, and sharp finish",
        "Ceramic-coated showroom shine (9–10): mirror-like detailing perfection"
      ]
    },
    "road_presence_score": {
      "type": "score",
      "instructions": "Rate how much head-turning authority, stance, and visual presence the vehicle commands.",
      "criteria": [
        "Invisible traffic NPC (1–2): blends completely into background traffic",
        "Modest everyday ride (3–4): humble, low-key presence",
        "Respectable street look (5–6): clean, modern, and sharp",
        "Head-turner (7–8): strong stance, sporty lines, or commanding size",
        "Showstopper presence (9–10): instant neck-breaker everywhere it parks"
      ]
    },
    "customization_taste_score": {
      "type": "score",
      "instructions": "Rate the visual harmony and taste of the styling, color spec, wheels, and any modifications (OEM clean counts positively).",
      "criteria": [
        "Questionable chaos (1–2): clashing stickers, awkward mods, or mismatched panels",
        "Slightly dated or busy (3–4): minor clashing trim or tired wear",
        "Clean factory stock (5–6): safe, cohesive OEM appearance",
        "Tastefully spec'd (7–8): great color, sharp rims, and cohesive OEM+ style",
        "Enthusiast perfection (9–10): timeless spec, flawless fitment, and zero bad choices"
      ]
    },
    "vehicle_category": {
      "type": "choice",
      "instructions": "Classify the primary vehicle shown. Return 'not_applicable' if no vehicle is visible.",
      "criteria": {
        "sedan_or_hatchback": "Four-door sedan, compact hatchback, or practical city car.",
        "suv_or_pickup_truck": "SUV, crossover, 4x4, or pickup truck.",
        "sports_or_supercar": "Coupe, roadster, muscle car, or high-performance sports car.",
        "motorcycle_or_scooter": "Sportbike, cruiser, touring bike, or urban scooter.",
        "classic_vintage_ride": "Retro, classic, or collector-era vehicle.",
        "not_applicable": "No vehicle is visible in the image."
      }
    },
    "driver_archetype": {
      "type": "choice",
      "instructions": "Playfully assign a driver personality archetype based on the ride's style and condition. Return 'not_applicable' if no vehicle is visible.",
      "criteria": {
        "speed_enthusiast": "Knows every horsepower figure and takes the long scenic route home.",
        "practical_commuter": "Values reliability, fuel economy, and stress-free daily drives.",
        "weekend_show_off": "Parks at the back of the lot and looks back twice after locking it.",
        "off_road_adventurer": "Always ready for mountains, dirt trails, and road trips.",
        "classic_purist": "Appreciates timeless design and keeps everything spotless.",
        "not_applicable": "No vehicle is visible in the image."
      }
    },
    "wash_day_urgency": {
      "type": "choice",
      "instructions": "Judge how urgently this ride needs a car wash. Return 'not_applicable' if no vehicle is visible.",
      "criteria": {
        "showroom_spotless": "Just detailed — do not even breathe near the paint.",
        "light_road_dust": "Looks fine from 5 feet away; a quick rinse will do.",
        "needs_a_wash_this_weekend": "Noticeable dust or wheel grime — book the car wash soon.",
        "write_wash_me_on_the_trunk": "Urgent intervention needed — heavy dust or mud buildup.",
        "not_applicable": "No vehicle is visible in the image."
      }
    }
  }
}
''',
    );
  }

  static DecisionTemplate _buildHandwritingDecoder(DateTime timestamp) {
    return StarterTemplateBuilder.fromRawJson(
      id: 'starter_handwriting_decoder',
      name: 'Handwriting & Notebook Decoder',
      description:
          'Snap a handwritten page, study notes, or journal entry — scores neatness, legibility, writing speed, organization, and assigns your student/thinker archetype.',
      mediaType: MediaType.image,
      timestamp: timestamp,
      questionTitleOverrides: const <String, String>{
        'aesthetic_organization_score': 'Aesthetic Organization Score',
      },
      choiceLabelOverrides: const <String, String>{
        'color_coded_topper': 'Color-Coded Topper',
        'chaotic_genius': 'Chaotic Genius',
        'last_minute_crammer': 'Last-Minute Crammer',
        'aesthetic_journaler': 'Aesthetic Journaler',
        'minimalist_bullet_thinker': 'Minimalist Bullet Thinker',
        'exam_goldmine': 'Exam Goldmine',
        'readable_with_effort': 'Readable with Effort',
        'ancient_hieroglyphics': 'Ancient Hieroglyphics',
        'print_block': 'Print / Block',
        'connected_cursive': 'Connected Cursive',
        'hybrid_semi_cursive': 'Hybrid Semi-Cursive',
      },
      rawJson: r'''
{
  "questions": {
    "has_handwriting": {
      "type": "noul",
      "instructions": "Does the image clearly show handwritten notes, letters, equations, or journal text on paper or a tablet?"
    },
    "text_clearly_visible": {
      "type": "noul",
      "instructions": "Is the handwriting sharply in focus and well-lit enough to judge letter spacing, slant, and legibility?"
    },
    "has_visual_structure": {
      "type": "noul",
      "instructions": "Does the page include structured study aids such as headings, bullet points, underlines, diagrams, or color highlighting?"
    },
    "neatness_score": {
      "type": "score",
      "instructions": "Rate overall alignment, consistent letter sizing, clean margins, and absence of heavy scratch-outs.",
      "criteria": [
        "Chaotic scrawl (1–2): crooked lines, heavy cross-outs, and wildly uneven sizes",
        "Rushed and messy (3–4): hurried notes with inconsistent spacing",
        "Everyday decent (5–6): normal functional handwriting",
        "Clean and tidy (7–8): straight baselines, consistent sizing, and neat layout",
        "Font-like perfection (9–10): astonishingly uniform, magazine-neat penmanship"
      ]
    },
    "legibility_score": {
      "type": "score",
      "instructions": "Rate how effortlessly a stranger could read every word on the page without guessing.",
      "criteria": [
        "Doctor-prescription cipher (1–2): nearly impossible to decode",
        "Hard work to read (3–4): many words require context clues",
        "Mostly readable (5–6): clear enough with occasional squints",
        "Easy to read (7–8): crisp, clear letters with smooth flow",
        "Effortlessly crystal clear (9–10): reads as smoothly as printed text"
      ]
    },
    "writing_speed_impression": {
      "type": "score",
      "instructions": "Estimate how fast the writer was moving across the page (1 = slow careful lettering, 5 = frantic speed-writing).",
      "criteria": [
        "Slow and deliberate: carefully drawn letter by letter",
        "Unhurried and steady: relaxed journaling pace",
        "Normal natural pace: comfortable everyday writing speed",
        "Fast lecture pace: brisk strokes keeping up with rapid thoughts",
        "Frantic deadline sprint: slanted, trailing strokes racing the clock"
      ]
    },
    "aesthetic_organization_score": {
      "type": "score",
      "instructions": "Rate visual page layout, hierarchy, spacing, and study-note appeal.",
      "criteria": [
        "Wall of chaos (1–2): crammed edges, random doodles, and zero hierarchy",
        "Loose scratchpad (3–4): rough brain dump with minimal formatting",
        "Functional notes (5–6): clear enough for personal use",
        "Well-structured page (7–8): crisp headings, clean spacing, and easy scanning",
        "Studygram masterpiece (9–10): museum-grade layout, alignment, and visual clarity"
      ]
    },
    "writing_style": {
      "type": "choice",
      "instructions": "Classify the script style of the handwriting. Return 'not_applicable' if no handwriting is visible.",
      "criteria": {
        "print_block": "Mostly separated printed or block letters.",
        "connected_cursive": "Flowing connected cursive loops.",
        "hybrid_semi_cursive": "Natural mix of printed and joined letters.",
        "all_caps_architect": "Crisp uppercase block lettering.",
        "not_applicable": "No handwriting is visible in the image."
      }
    },
    "writer_archetype": {
      "type": "choice",
      "instructions": "Playfully assign a student/worker personality archetype based on the page. Return 'not_applicable' if no handwriting is visible.",
      "criteria": {
        "color_coded_topper": "Highlighters, rulers, and clean headings — everyone begs for these notes before exams.",
        "chaotic_genius": "Arrows, margin thoughts, and fast scribble — messy page, brilliant mind.",
        "last_minute_crammer": "High-speed survival notes written 12 hours before a deadline.",
        "aesthetic_journaler": "Calm, mindful penmanship with pleasing margins and gentle rhythm.",
        "minimalist_bullet_thinker": "Short, crisp bullet points with zero wasted words.",
        "not_applicable": "No handwriting is visible in the image."
      }
    },
    "exam_survivability_verdict": {
      "type": "choice",
      "instructions": "Playfully judge how useful these notes would be if you borrowed them the night before an exam. Return 'not_applicable' if no handwriting is visible.",
      "criteria": {
        "exam_goldmine": "Clear, structured, and lifesaving — instant A+ study material.",
        "readable_with_effort": "Helpful if you already attended class, mildly cryptic otherwise.",
        "ancient_hieroglyphics": "Only the original author (and maybe a cryptographer) can decode this.",
        "not_applicable": "No handwriting is visible in the image."
      }
    }
  }
}
''',
    );
  }

  static DecisionTemplate _buildHaircutGlowUp(DateTime timestamp) {
    return StarterTemplateBuilder.fromRawJson(
      id: 'starter_haircut_glowup',
      name: 'Haircut & Beard Glow-Up Check',
      description:
          'Fresh out of the barbershop or salon? Scores face-shape match, fade/line-up sharpness, hair volume, styling polish, and delivers the official barber-tip verdict.',
      mediaType: MediaType.image,
      timestamp: timestamp,
      questionTitleOverrides: const <String, String>{
        'face_shape_match_score': 'Face-Shape Match Score',
        'fade_and_lineup_sharpness': 'Fade & Line-Up Sharpness',
        'hair_health_and_volume_score': 'Hair Health & Volume Score',
      },
      choiceLabelOverrides: const <String, String>{
        'tip_50_never_switch': 'Tip 50% & Never Switch',
        'solid_clean_cut': 'Solid Clean Cut',
        'give_it_one_week_to_settle': 'Give It 1 Week to Settle',
        'time_to_find_a_new_barber': 'Time to Find a New Barber',
        'keep_it_exact_as_is': 'Keep It Exactly As Is',
        'tighten_the_sides': 'Tighten the Sides',
        'add_more_texture_or_volume': 'Add More Texture / Volume',
        'shape_the_beard_or_brows': 'Shape the Beard or Brows',
        'grow_out_the_top': 'Grow Out the Top',
      },
      rawJson: r'''
{
  "questions": {
    "has_visible_hairstyle": {
      "type": "noul",
      "instructions": "Does the image clearly show a person's hair and face (without hats, hoods, or headwear obscuring the hairstyle)?"
    },
    "hair_clearly_visible": {
      "type": "noul",
      "instructions": "Is the haircut, hairline, and any facial hair sharply in focus and well-lit enough to judge the cut and styling?"
    },
    "has_visible_facial_hair": {
      "type": "noul",
      "instructions": "Does the person have visible beard, stubble, or mustache styling in the photo?"
    },
    "face_shape_match_score": {
      "type": "score",
      "instructions": "Rate how well the hairstyle proportions (top volume, side width, length, and beard balance) flatter the person's face shape.",
      "criteria": [
        "Unflattering proportions (1–2): exaggerates imbalance or clashes with face shape",
        "Slightly awkward fit (3–4): feels overgrown or slightly mismatched",
        "Safe everyday match (5–6): clean and acceptable proportions",
        "Very flattering (7–8): frames the face and jawline nicely",
        "Tailored glow-up perfection (9–10): ideal silhouette that elevates every facial feature"
      ]
    },
    "fade_and_lineup_sharpness": {
      "type": "score",
      "instructions": "Rate the precision of the haircut edges, fade blending, layers, neckline, and beard trim.",
      "criteria": [
        "Rough or uneven (1–2): choppy lines, uneven lengths, or overgrown edges",
        "Needs a trim soon (3–4): grown-out sides or slightly fuzzy neckline",
        "Neat everyday trim (5–6): tidy and respectable",
        "Crisp barbershop finish (7–8): smooth blend and clean framing lines",
        "Laser-sharp master cut (9–10): seamless fade/layers and razor-crisp detailing"
      ]
    },
    "hair_health_and_volume_score": {
      "type": "score",
      "instructions": "Evaluate visible hair shine, hydration, natural movement, and absence of extreme frizz or greasy flatness.",
      "criteria": [
        "Dry, frizzy, or flat (1–2): visibly parched, limp, or weighed down",
        "Slightly dull (3–4): could use light conditioning or texture product",
        "Healthy everyday hair (5–6): normal texture and bounce",
        "Rich and well-styled (7–8): soft sheen, good volume, and clean texture",
        "Shampoo-commercial perfection (9–10): vibrant luster, effortless body, and ideal hold"
      ]
    },
    "styling_polish_score": {
      "type": "score",
      "instructions": "Rate the overall deliberate grooming finish and styling effort visible in the hair and beard.",
      "criteria": [
        "Zero styling / bedhead (1–2): uncombed or freshly rolled out of bed",
        "Minimal casual effort (3–4): basic finger-comb only",
        "Clean everyday look (5–6): tidy and presentable",
        "Sharp and intentional (7–8): well-shaped texture and cohesive finish",
        "Red-carpet ready (9–10): salon-level finish from every visible angle"
      ]
    },
    "barber_verdict": {
      "type": "choice",
      "instructions": "Deliver the playful post-haircut barber/stylist verdict. Return 'not_applicable' if no hairstyle is visible.",
      "criteria": {
        "tip_50_never_switch": "Absolute masterpiece — lock in this barber/stylist for life.",
        "solid_clean_cut": "Sharp, flattering, and confidence-boosting cut.",
        "give_it_one_week_to_settle": "A tiny bit fresh or tight right now — will look fire in 5–7 days.",
        "time_to_find_a_new_barber": "Uneven blend or unflattering shape — consider a new chair next time.",
        "not_applicable": "No hairstyle is clearly visible."
      }
    },
    "best_next_tweak": {
      "type": "choice",
      "instructions": "Suggest the single highest-impact tweak to level up this hairstyle even further. Return 'not_applicable' if no hairstyle is visible.",
      "criteria": {
        "keep_it_exact_as_is": "Already dialed in — just maintain it regularly.",
        "tighten_the_sides": "A cleaner taper or trim on the sides would sharpen the frame.",
        "add_more_texture_or_volume": "Light matte clay, sea-salt spray, or layered texture would elevate it.",
        "shape_the_beard_or_brows": "Crisper beard/brow detailing would tie the whole look together.",
        "grow_out_the_top": "A bit more length on top would unlock better proportions.",
        "not_applicable": "No hairstyle is clearly visible."
      }
    }
  }
}
''',
    );
  }

  static DecisionTemplate _buildSneakerWatchFlex(DateTime timestamp) {
    return StarterTemplateBuilder.fromRawJson(
      id: 'starter_sneaker_watch_flex',
      name: 'Sneaker, Watch & Accessory Flex',
      description:
          'Show off your kicks, wristwatch, bag, or sunglasses — scores freshness, design versatility, statement impact, collector archetype, and crease-fear level.',
      mediaType: MediaType.image,
      timestamp: timestamp,
      questionTitleOverrides: const <String, String>{
        'condition_and_freshness_score': 'Condition & Freshness Score',
        'craft_and_detail_score': 'Craft & Detail Score',
      },
      choiceLabelOverrides: const <String, String>{
        'sneakers_or_footwear': 'Sneakers / Footwear',
        'wristwatch_or_smartwatch': 'Wristwatch / Smartwatch',
        'bag_or_leather_goods': 'Bag / Leather Goods',
        'eyewear_or_jewelry': 'Eyewear / Jewelry',
        'hypebeast_drop_hunter': 'Hypebeast Drop Hunter',
        'quiet_luxury_connoisseur': 'Quiet Luxury Connoisseur',
        'daily_beater_loyalist': 'Daily Beater Loyalist',
        'vintage_thrift_curator': 'Vintage / Thrift Curator',
        'museum_glass_do_not_touch': 'Museum Glass (Do Not Touch)',
        'careful_sidewalk_dodger': 'Careful Sidewalk Dodger',
        'wear_your_gear_proudly': 'Wear Your Gear Proudly',
        'battle_scarred_legend': 'Battle-Scarred Legend',
      },
      rawJson: r'''
{
  "questions": {
    "has_fashion_accessory": {
      "type": "noul",
      "instructions": "Does the image clearly feature sneakers/shoes, a wristwatch, sunglasses, jewelry, or a fashion bag as a primary subject?"
    },
    "item_clearly_visible": {
      "type": "noul",
      "instructions": "Is the item sharply in focus and close enough to inspect materials, finish, wear/creasing, and design details?"
    },
    "condition_and_freshness_score": {
      "type": "score",
      "instructions": "Rate the visible condition, cleanliness, scratch/crease freedom, and freshness of the piece.",
      "criteria": [
        "Well-worn beater (1–2): heavy creases, scuffs, stains, or visible wear",
        "Lived-in daily wear (3–4): normal creases and light scratches from regular use",
        "Clean and maintained (5–6): tidy condition with minor signs of wear",
        "Near-mint fresh (7–8): crisp surfaces, clean soles/crystal, well cared for",
        "Deadstock / straight out of the box (9–10): immaculate, untouched showroom freshness"
      ]
    },
    "design_versatility_score": {
      "type": "score",
      "instructions": "Rate how easily this piece pairs across different outfits and occasions.",
      "criteria": [
        "Ultra-niche statement only (1–2): matches only one very specific outfit",
        "Occasion-specific (3–4): works for select looks or events",
        "Solid rotation piece (5–6): pairs comfortably with casual or smart outfits",
        "High versatility (7–8): elevates almost anything in the closet",
        "Timeless everyday grail (9–10): works effortlessly from casual coffee runs to dressed-up nights"
      ]
    },
    "statement_impact_score": {
      "type": "score",
      "instructions": "Rate how eye-catching, distinctive, and memorable the design looks in person.",
      "criteria": [
        "Plain utility item (1–2): strictly functional with zero visual spark",
        "Subtle background piece (3–4): safe, low-profile design",
        "Clean crowd-pleaser (5–6): recognizable and tastefully stylish",
        "Certified head-turner (7–8): strong silhouette, colorway, or dial presence",
        "Instant conversation starter (9–10): rare grail energy that enthusiasts spot across the room"
      ]
    },
    "craft_and_detail_score": {
      "type": "score",
      "instructions": "Rate perceived material quality, stitching/finishing crispness, and tactile craftsmanship visible in the photo.",
      "criteria": [
        "Budget / flimsy feel (1–2): rough edges, thin synthetics, or loose finishing",
        "Basic mass-market (3–4): standard everyday construction",
        "Solid mid-tier build (5–6): clean stitching, sturdy materials, reliable finish",
        "Premium craftsmanship (7–8): rich leather/suede, brushed steel, or crisp detailing",
        "Collector-grade luxury (9–10): impeccable finishing, depth, and unmistakable quality"
      ]
    },
    "item_category": {
      "type": "choice",
      "instructions": "Identify the primary accessory type shown. Return 'not_applicable' if no fashion accessory is visible.",
      "criteria": {
        "sneakers_or_footwear": "Sneakers, boots, loafers, or dress shoes.",
        "wristwatch_or_smartwatch": "Mechanical watch, quartz timepiece, or smartwatch.",
        "bag_or_leather_goods": "Backpack, tote, handbag, wallet, or belt.",
        "eyewear_or_jewelry": "Sunglasses, glasses, rings, chains, or bracelet.",
        "not_applicable": "No fashion accessory is visible."
      }
    },
    "collector_archetype": {
      "type": "choice",
      "instructions": "Playfully assign a collector personality based on the piece. Return 'not_applicable' if no fashion accessory is visible.",
      "criteria": {
        "hypebeast_drop_hunter": "Bold colorway, hype silhouette, and alarm set for limited drops.",
        "quiet_luxury_connoisseur": "Understated craftsmanship with zero loud logos — if you know, you know.",
        "daily_beater_loyalist": "Found one comfortable, reliable legend and wears it everywhere.",
        "vintage_thrift_curator": "Retro character, patina, and one-of-a-kind story.",
        "not_applicable": "No fashion accessory is visible."
      }
    },
    "crease_and_scratch_fear": {
      "type": "choice",
      "instructions": "Playfully predict how anxiously the owner protects this item from rain, puddles, or scratches. Return 'not_applicable' if no fashion accessory is visible.",
      "criteria": {
        "museum_glass_do_not_touch": "Walks like a penguin to avoid creases and checks the weather forecast hourly.",
        "careful_sidewalk_dodger": "Keeps it clean with wipes after every outing.",
        "wear_your_gear_proudly": "Takes decent care of it while actually enjoying wearing it.",
        "battle_scarred_legend": "Every scuff and crease adds character — built to survive anything.",
        "not_applicable": "No fashion accessory is visible."
      }
    }
  }
}
''',
    );
  }

  static DecisionTemplate _buildPhotographyCritic(DateTime timestamp) {
    return StarterTemplateBuilder.fromRawJson(
      id: 'starter_photo_composition_critic',
      name: 'Travel & Photography Critic',
      description:
          'Critique any landscape, sunset, street, or travel shot — scores composition, lighting drama, color grading, wallpaper worthiness, and camera-pro feel.',
      mediaType: MediaType.image,
      timestamp: timestamp,
      questionTitleOverrides: const <String, String>{
        'composition_and_framing_score': 'Composition & Framing Score',
        'lighting_and_drama_score': 'Lighting & Drama Score',
        'color_grading_and_tone_score': 'Color Grading & Tone Score',
      },
      choiceLabelOverrides: const <String, String>{
        'dslr_pro_photographer': 'DSLR Pro Photographer',
        'flagship_phone_wizard': 'Flagship Phone Wizard',
        'accidental_masterpiece': 'Accidental Masterpiece',
        'casual_travel_snapshot': 'Casual Travel Snapshot',
        'golden_hour_nostalgia': 'Golden-Hour Nostalgia',
        'moody_cinematic_drama': 'Moody Cinematic Drama',
        'vibrant_wanderlust': 'Vibrant Wanderlust',
        'serene_peaceful_escape': 'Serene Peaceful Escape',
        'raw_street_energy': 'Raw Street Energy',
        'poetic_one_liner': 'Poetic One-Liner',
        'no_caption_let_photo_speak': 'No Caption (Let Photo Speak)',
        'location_pin_only': 'Location Pin Only',
        'keep_in_camera_roll': 'Keep in Camera Roll',
      },
      rawJson: r'''
{
  "questions": {
    "has_scenic_or_artistic_subject": {
      "type": "noul",
      "instructions": "Does the image show a travel scene, landscape, sunset, architecture, street scene, or deliberate artistic photograph?"
    },
    "sharp_and_well_exposed": {
      "type": "noul",
      "instructions": "Is the main subject cleanly in focus with balanced exposure (neither heavily blown-out nor muddy dark)?"
    },
    "composition_and_framing_score": {
      "type": "score",
      "instructions": "Rate visual composition using rule of thirds, leading lines, horizon levelness, depth, and clean edges.",
      "criteria": [
        "Crooked or cluttered (1–2): tilted horizon, distracting poles/thumbs, or no focal point",
        "Basic point-and-shoot (3–4): centered snapshot with average framing",
        "Solid framing (5–6): clean subject placement and level horizon",
        "Strong visual composition (7–8): compelling depth, leading lines, and balanced negative space",
        "Gallery-worthy framing (9–10): masterful geometry, storytelling layers, and magnetic focal point"
      ]
    },
    "lighting_and_drama_score": {
      "type": "score",
      "instructions": "Evaluate light quality, shadows, golden/blue-hour atmosphere, and contrast.",
      "criteria": [
        "Flat or harsh light (1–2): washed-out midday glare or muddy low light",
        "Ordinary lighting (3–4): serviceable everyday daylight",
        "Pleasant natural light (5–6): soft, clean illumination",
        "Rich atmospheric light (7–8): glowing highlights, crisp shadows, and clear mood",
        "Cinematic magic hour (9–10): breathtaking light rays, drama, and unforgettable atmosphere"
      ]
    },
    "color_grading_and_tone_score": {
      "type": "score",
      "instructions": "Rate color harmony, white balance, saturation restraint, and tonal richness.",
      "criteria": [
        "Over-edited or dull (1–2): radioactive oversaturation, muddy tint, or heavy filter",
        "Unbalanced tones (3–4): slightly flat or mismatched white balance",
        "Natural everyday color (5–6): true-to-life, pleasant colors",
        "Cohesive color palette (7–8): tasteful contrast and rich, harmonious tones",
        "Film-grade color perfection (9–10): cinematic palette worthy of a print magazine"
      ]
    },
    "wallpaper_worthiness_score": {
      "type": "score",
      "instructions": "Rate how worthy this shot is of becoming a phone lockscreen, desktop wallpaper, or framed wall print.",
      "criteria": [
        "Camera-roll filler (1–2): nice memory, not a display piece",
        "Story-worthy only (3–4): fun for a 24-hour story update",
        "Grid-worthy post (5–6): solid photo for the main feed",
        "Lockscreen material (7–8): crisp, gorgeous, and worth revisiting daily",
        "National Geographic print (9–10): frame it on the wall immediately"
      ]
    },
    "camera_feel": {
      "type": "choice",
      "instructions": "Judge what level of photography gear and skill this photo feels like. Return 'not_applicable' if the image is not a photograph.",
      "criteria": {
        "dslr_pro_photographer": "Looks shot on a dedicated camera with intentional aperture and color grade.",
        "flagship_phone_wizard": "Crisp computational dynamic range paired with a great eye for framing.",
        "accidental_masterpiece": "Lucky lighting and timing aligned to create pure magic.",
        "casual_travel_snapshot": "Quick tourist memory shot without much compositional planning.",
        "not_applicable": "Image is not a photograph."
      }
    },
    "photo_mood": {
      "type": "choice",
      "instructions": "Identify the dominant emotional mood of the photograph. Return 'not_applicable' if not a photograph.",
      "criteria": {
        "golden_hour_nostalgia": "Warm amber tones and peaceful sunset nostalgia.",
        "moody_cinematic_drama": "Deep shadows, storms, neon, or dramatic movie-still atmosphere.",
        "vibrant_wanderlust": "Bright skies, vivid colors, and joyful adventure energy.",
        "serene_peaceful_escape": "Calm water, mountains, minimalism, and deep breath stillness.",
        "raw_street_energy": "Candid urban motion, architecture, and gritty character.",
        "not_applicable": "Image is not a photograph."
      }
    },
    "caption_energy": {
      "type": "choice",
      "instructions": "Playfully recommend the ideal posting caption style for this photo. Return 'not_applicable' if not a photograph.",
      "criteria": {
        "no_caption_let_photo_speak": "So good that words would ruin it — post with a single emoji or blank caption.",
        "poetic_one_liner": "Calls for a short, thoughtful quote or lyric.",
        "location_pin_only": "Just drop the city or landmark pin and let everyone get jealous.",
        "keep_in_camera_roll": "Sweet personal memory best saved for private albums.",
        "not_applicable": "Image is not a photograph."
      }
    }
  }
}
''',
    );
  }

  static DecisionTemplate _buildHomeChefFridge(DateTime timestamp) {
    return StarterTemplateBuilder.fromRawJson(
      id: 'starter_home_chef_fridge',
      name: 'Home Chef & Fridge Inspection',
      description:
          'Show off your home-cooked dish or open fridge — rates cooking technique, plating effort, fridge stock discipline, Gordon Ramsay approval, and kitchen archetype.',
      mediaType: MediaType.image,
      timestamp: timestamp,
      questionTitleOverrides: const <String, String>{
        'cooking_technique_score': 'Cooking Technique Score',
        'plating_and_presentation_score': 'Plating & Presentation Score',
        'meal_prep_readiness_score': 'Meal-Prep Readiness Score',
      },
      choiceLabelOverrides: const <String, String>{
        'gordon_ramsay_approves': 'Gordon Ramsay Approves',
        'solid_home_cook': 'Solid Home Cook',
        'midnight_survival_meal': 'Midnight Survival Meal',
        'call_delivery_immediately': 'Call Delivery Immediately',
        'meal_prep_athlete': 'Meal-Prep Athlete',
        'gourmet_home_chef': 'Gourmet Home Chef',
        'condiments_and_leftovers_only': 'Condiments & Leftovers Only',
        'student_survival_mode': 'Student Survival Mode',
        'home_cooked_dish': 'Home-Cooked Dish',
        'open_fridge_or_pantry': 'Open Fridge or Pantry',
        'meal_prep_containers': 'Meal-Prep Containers',
      },
      rawJson: r'''
{
  "questions": {
    "has_home_cooking_or_fridge": {
      "type": "noul",
      "instructions": "Does the image clearly show a home-cooked meal, cooking pan, meal-prep containers, or an open refrigerator/pantry?"
    },
    "kitchen_subject_clearly_visible": {
      "type": "noul",
      "instructions": "Are the ingredients, doneness/sear, or shelf contents clearly lit and easy to inspect?"
    },
    "cooking_technique_score": {
      "type": "score",
      "instructions": "Rate apparent cooking execution (sear, caramelization, sauce consistency, veggie crispness, or ingredient freshness if inspecting a fridge).",
      "criteria": [
        "Kitchen crime scene (1–2): burnt, raw, watery, or expired-looking chaos",
        "Rookie attempt (3–4): edible survival cooking with rough texture",
        "Honest home cooking (5–6): properly cooked, comforting, and reliable",
        "Skilled home chef (7–8): great sear/color, fresh garnishes, and confident technique",
        "Michelin-at-home mastery (9–10): restaurant-level browning, gloss, and precision"
      ]
    },
    "plating_and_presentation_score": {
      "type": "score",
      "instructions": "Rate plating neatness, garnish care, or fridge shelf organization.",
      "criteria": [
        "Slapped on a plate (1–2): messy edges, chaotic piles, or cluttered shelves",
        "No-frills practical (3–4): functional everyday setup with zero styling",
        "Clean and tidy (5–6): neat plating or reasonably organized shelves",
        "Thoughtful presentation (7–8): clean rim, color contrast, or tidy labeled bins",
        "Chef's table perfection (9–10): immaculate plating or color-coded fridge bliss"
      ]
    },
    "meal_prep_readiness_score": {
      "type": "score",
      "instructions": "Rate how organized, nutritious, and ready-for-the-week this meal or fridge stock looks.",
      "criteria": [
        "Zero planning (1–2): bare shelves, random condiments, or instant noodles",
        "Wing-it mode (3–4): enough for one meal, no plan for tomorrow",
        "Decent weekday stock (5–6): reliable staples and everyday balance",
        "Strong weekly prep (7–8): fresh produce, solid proteins, and smart planning",
        "Elite adulting level (9–10): spotless meal prep and balanced whole ingredients"
      ]
    },
    "subject_type": {
      "type": "choice",
      "instructions": "Identify whether the photo shows a cooked dish, an open fridge/pantry, or meal-prep containers. Return 'not_applicable' if neither is visible.",
      "criteria": {
        "home_cooked_dish": "A plated home-cooked meal or dish in a pan/pot.",
        "open_fridge_or_pantry": "An open refrigerator, freezer, or pantry shelf inspection.",
        "meal_prep_containers": "Portioned meal-prep boxes lined up for the week.",
        "not_applicable": "No home cooking or fridge is visible."
      }
    },
    "chef_verdict": {
      "type": "choice",
      "instructions": "Deliver a playful culinary verdict on the cooking skill or fridge stock shown. Return 'not_applicable' if no kitchen subject is visible.",
      "criteria": {
        "gordon_ramsay_approves": "Proper seasoning, crisp execution, and fresh ingredients — finally some good food.",
        "solid_home_cook": "Hearty, tasty, and made with real effort — would happily ask for seconds.",
        "midnight_survival_meal": "Creative struggle-meal energy that somehow gets the job done at 1 AM.",
        "call_delivery_immediately": "Bare fridge or chaotic pan — put down the spatula and open a food app.",
        "not_applicable": "No home cooking or fridge is visible."
      }
    },
    "kitchen_personality": {
      "type": "choice",
      "instructions": "Assign a playful kitchen/fridge personality archetype. Return 'not_applicable' if no kitchen subject is visible.",
      "criteria": {
        "meal_prep_athlete": "High-protein staples, fresh veggies, and disciplined containers.",
        "gourmet_home_chef": "Fresh herbs, quality sauces, and genuine love for cooking from scratch.",
        "condiments_and_leftovers_only": "14 half-empty sauce jars, 2 takeout boxes, and mysterious Tupperware.",
        "student_survival_mode": "Eggs, bread, instant packs, and pure improvisation.",
        "not_applicable": "No home cooking or fridge is visible."
      }
    }
  }
}
''',
    );
  }

  static DecisionTemplate _buildHouseplantDoctor(DateTime timestamp) {
    return StarterTemplateBuilder.fromRawJson(
      id: 'starter_houseplant_doctor',
      name: 'Houseplant & Garden Health Check',
      description:
          'Snap your indoor plant, succulent, or balcony garden — rates leaf vibrancy, hydration cues, growth fullness, pot aesthetic, watering urgency, and plant-parent status.',
      mediaType: MediaType.image,
      timestamp: timestamp,
      questionTitleOverrides: const <String, String>{
        'leaf_vibrancy_score': 'Leaf Vibrancy Score',
        'hydration_and_soil_cues_score': 'Hydration & Soil Cues Score',
        'pot_and_styling_score': 'Pot & Styling Score',
      },
      choiceLabelOverrides: const <String, String>{
        'certified_green_thumb': 'Certified Green Thumb',
        'doing_pretty_well': 'Doing Pretty Well',
        'hanging_on_by_a_prayer': 'Hanging On by a Prayer',
        'buy_a_plastic_plant_next': 'Buy a Plastic Plant Next',
        'water_right_now': 'Water Right Now',
        'check_soil_in_2_days': 'Check Soil in 2 Days',
        'hold_off_might_be_overwatered': 'Hold Off (Might Be Overwatered)',
        'thriving_keep_routine': 'Thriving — Keep Routine',
        'tropical_foliage': 'Tropical Foliage',
        'succulent_or_cactus': 'Succulent or Cactus',
        'flowering_or_herb': 'Flowering Plant or Herb',
        'trailing_vine_or_fern': 'Trailing Vine or Fern',
      },
      rawJson: r'''
{
  "questions": {
    "has_live_plant": {
      "type": "noul",
      "instructions": "Does the image clearly show at least one real potted houseplant, succulent, herb, or garden plant as a primary subject?"
    },
    "foliage_clearly_visible": {
      "type": "noul",
      "instructions": "Are the leaves, stems, and pot well-lit and sharp enough to inspect color, drooping, browning, or new growth?"
    },
    "shows_leaf_stress": {
      "type": "noul",
      "instructions": "Are there visible signs of plant stress such as yellowing leaves, crispy brown tips, wilting stems, or leaf drop?"
    },
    "leaf_vibrancy_score": {
      "type": "score",
      "instructions": "Rate the richness of green/variegated coloration, leaf sheen, and healthy turgor.",
      "criteria": [
        "Critical distress (1–2): mostly brown, shriveled, or severely yellowed foliage",
        "Struggling (3–4): pale leaves, several crispy tips, or drooping posture",
        "Average survivor (5–6): mostly green with minor blemishes",
        "Healthy and vibrant (7–8): rich color, firm stems, and clean leaves",
        "Botanical-garden thriving (9–10): lush, glossy, vibrant foliage bursting with new growth"
      ]
    },
    "hydration_and_soil_cues_score": {
      "type": "score",
      "instructions": "Rate visible hydration balance based on upright leaf firmness versus wilting droop, shriveled pads, or soggy yellowing.",
      "criteria": [
        "Severely dehydrated or waterlogged (1–2): collapsed stems or mushy yellow leaves",
        "Visibly thirsty or stressed (3–4): mild droop, curled leaves, or parched soil",
        "Acceptable balance (5–6): stable everyday hydration",
        "Well-hydrated and perky (7–8): crisp, upright foliage with healthy turgor",
        "Peak moisture balance (9–10): plump, radiant leaves showing ideal watering rhythm"
      ]
    },
    "growth_fullness_score": {
      "type": "score",
      "instructions": "Evaluate overall canopy density, stem strength, and healthy shape (versus leggy stretching toward light).",
      "criteria": [
        "Bare or ultra-leggy (1–2): sparse bare stems stretching desperately for sun",
        "Thinning out (3–4): patchy foliage with gaps",
        "Modest growth (5–6): decent everyday fullness",
        "Full and bushy (7–8): balanced, healthy canopy with strong stems",
        "Lush indoor jungle (9–10): overflowing, vigorous, picture-perfect fullness"
      ]
    },
    "pot_and_styling_score": {
      "type": "score",
      "instructions": "Rate the visual charm of the planter, placement, and surrounding plant-corner aesthetic.",
      "criteria": [
        "Battered nursery plastic (1–2): cracked plastic pot in a cluttered spot",
        "Basic functional pot (3–4): plain everyday planter",
        "Neat home corner (5–6): clean pot and decent natural light",
        "Stylish planter pairing (7–8): great ceramic/terracotta match and sunlit placement",
        "Architectural Digest plant corner (9–10): effortless botanical interior design"
      ]
    },
    "plant_type": {
      "type": "choice",
      "instructions": "Classify the primary type of plant shown. Return 'not_applicable' if no live plant is visible.",
      "criteria": {
        "tropical_foliage": "Monstera, fiddle-leaf fig, snake plant, peace lily, palm, or broadleaf indoor plant.",
        "succulent_or_cactus": "Aloe, jade, echeveria, cactus, or thick water-storing succulent.",
        "flowering_or_herb": "Blooming flower pot, orchid, rose, basil, mint, or kitchen herb.",
        "trailing_vine_or_fern": "Pothos, ivy, string of pearls, or feathery fern.",
        "not_applicable": "No live plant is visible."
      }
    },
    "watering_urgency": {
      "type": "choice",
      "instructions": "Suggest the best immediate watering action based strictly on visible leaf/soil cues. Return 'not_applicable' if no live plant is visible.",
      "criteria": {
        "water_right_now": "Wilting, curled leaves, or bone-dry soil — give it a thorough drink today.",
        "check_soil_in_2_days": "Looks stable; stick a finger in the soil in a couple of days.",
        "hold_off_might_be_overwatered": "Yellowing lower leaves or damp-looking soil — let it dry out first.",
        "thriving_keep_routine": "Perky, vibrant, and happy — don't change a thing.",
        "not_applicable": "No live plant is visible."
      }
    },
    "plant_parent_verdict": {
      "type": "choice",
      "instructions": "Assign a playful plant-parent rating based on the plant's condition. Return 'not_applicable' if no live plant is visible.",
      "criteria": {
        "certified_green_thumb": "Plants visibly love living here — pure botanical talent.",
        "doing_pretty_well": "Solid, caring plant parent keeping everyone happy and green.",
        "hanging_on_by_a_prayer": "This plant is fighting for its life — a little TLC can still save it.",
        "buy_a_plastic_plant_next": "Mostly crispy twigs — maybe try a faux plant next time.",
        "not_applicable": "No live plant is visible."
      }
    }
  }
}
''',
    );
  }
}
