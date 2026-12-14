import '../models/decision_template.dart';
import 'starter_template_builder.dart';

/// Nine text-based preloaded starter templates covering DM/text tone checks,
/// interview self-introductions, resume/LinkedIn bios, startup pitch judging,
/// red/green flag checks, excuses, work emails/Slack polish, story/dream
/// ratings, and purchase regret checks.
class StarterTextTemplates {
  StarterTextTemplates._();

  static List<DecisionTemplate> buildAll({required DateTime baseTimestamp}) {
    return <DecisionTemplate>[
      _buildInterviewSelfIntro(
        baseTimestamp.subtract(const Duration(seconds: 40)),
      ),
      _buildDmToneChecker(baseTimestamp.subtract(const Duration(seconds: 35))),
      _buildResumeBioGrader(
        baseTimestamp.subtract(const Duration(seconds: 30)),
      ),
      _buildStartupPitchJudge(
        baseTimestamp.subtract(const Duration(seconds: 25)),
      ),
      _buildRedGreenFlagCheck(
        baseTimestamp.subtract(const Duration(seconds: 20)),
      ),
      _buildExcuseApologyDetector(
        baseTimestamp.subtract(const Duration(seconds: 15)),
      ),
      _buildWorkMessagePolish(
        baseTimestamp.subtract(const Duration(seconds: 10)),
      ),
      _buildStoryDreamRater(baseTimestamp.subtract(const Duration(seconds: 5))),
      _buildPurchaseRegretPredictor(baseTimestamp),
    ];
  }

  static DecisionTemplate _buildInterviewSelfIntro(DateTime timestamp) {
    return StarterTemplateBuilder.fromRawJson(
      id: 'starter_interview_self_intro',
      name: 'Interview Self-Intro Coach',
      description:
          'Write or paste your "Tell me about yourself" interview intro — scores structure, clarity, confidence, value proposition, storytelling, authenticity, and gives a hiring-manager verdict + #1 fix.',
      mediaType: MediaType.text,
      timestamp: timestamp,
      questionTitleOverrides: const <String, String>{
        'clarity_and_conciseness_score': 'Clarity & Conciseness Score',
        'confidence_and_poise_score': 'Confidence & Poise Score',
        'relevance_and_value_proposition_score':
            'Relevance & Value Proposition',
        'storytelling_and_engagement_score': 'Storytelling & Engagement Score',
        'authenticity_vs_rehearsed_score': 'Authenticity vs Rehearsed Score',
      },
      choiceLabelOverrides: const <String, String>{
        'prepared_standout_hire': 'Prepared Standout Hire',
        'warm_and_likable_team_player': 'Warm & Likable Team Player',
        'capable_but_too_humble': 'Capable but Too Humble',
        'rehearsed_textbook_script': 'Rehearsed Textbook Script',
        'rambling_unfocused_pitch': 'Rambling / Unfocused Pitch',
        'strong_yes_instant_momentum': 'Strong Yes (Instant Momentum)',
        'solid_start_needs_more_proof': 'Solid Start (Needs More Proof)',
        'lukewarm_forgettable_opener': 'Lukewarm / Forgettable Opener',
        'needs_major_polish': 'Needs Major Polish',
        'add_one_standout_achievement': 'Add One Standout Achievement',
        'tighten_present_past_future_arc': 'Tighten Present → Past → Future Arc',
        'trim_fluff_and_stay_crisp': 'Trim Fluff & Stay Crisp',
        'sound_more_confident_and_direct': 'Sound More Confident & Direct',
        'end_with_forward_looking_hook': 'End with a Forward-Looking Hook',
        'ready_for_the_interview': 'Ready for the Interview',
      },
      rawJson: r'''
{
  "questions": {
    "has_clear_structure": {
      "type": "noul",
      "instructions": "Does the self-introduction follow a clear, logical arc (such as Present → Past → Future, or role/background → key highlights → goals) rather than jumping randomly between topics?"
    },
    "includes_concrete_achievements": {
      "type": "noul",
      "instructions": "Does the candidate back up their introduction with at least one specific project, measurable outcome, milestone, or concrete example rather than only generic adjectives?"
    },
    "clarity_and_conciseness_score": {
      "type": "score",
      "instructions": "Rate how clear, focused, and well-paced the introduction is for a 60–90 second interview opener.",
      "criteria": [
        "Rambling or overly bare (1–2): scattered wall of life history or a flat one-liner",
        "Slightly unfocused (3–4): drifts into unnecessary tangents or repeats points",
        "Clear everyday intro (5–6): understandable flow with minor padding",
        "Crisp and well-paced (7–8): tight, structured, and easy for an interviewer to follow",
        "Elevator-pitch perfection (9–10): every sentence lands cleanly with zero wasted words"
      ]
    },
    "confidence_and_poise_score": {
      "type": "score",
      "instructions": "Rate the tone of self-assurance, ownership, and professional composure projected by the wording.",
      "criteria": [
        "Hesitant or self-undermining (1–2): overly apologetic, uncertain, or dismissive of own skills",
        "Cautious / modest (3–4): understated tone that undersells real strengths",
        "Balanced everyday tone (5–6): polite, comfortable, and steady",
        "Assured and articulate (7–8): clear ownership, grounded pride, and calm poise",
        "Executive-level presence (9–10): magnetic, humble-yet-commanding confidence"
      ]
    },
    "relevance_and_value_proposition_score": {
      "type": "score",
      "instructions": "Rate how clearly the candidate communicates their core strengths, unique value, and what they bring to a team or opportunity.",
      "criteria": [
        "Unclear value (1–2): leaves the interviewer wondering what the candidate actually does well",
        "Generic background only (3–4): lists basic bio facts without highlighting strengths",
        "Decent positioning (5–6): communicates domain and general capabilities",
        "Compelling value pitch (7–8): clearly connects skills and past work to real impact",
        "Unmistakable differentiator (9–10): crystal-clear specialty, proof, and immediate team value"
      ]
    },
    "storytelling_and_engagement_score": {
      "type": "score",
      "instructions": "Rate how memorable, human, and engaging the introduction reads — would an interviewer lean in and ask follow-up questions?",
      "criteria": [
        "Dry resume recitation (1–2): monotone list of dates, degrees, and job titles",
        "Safe and forgettable (3–4): polite but lacks spark or memorable hooks",
        "Pleasant conversation starter (5–6): likable and reasonably engaging",
        "Memorable and vivid (7–8): strong narrative thread with natural hooks for follow-up",
        "Captivating storyteller (9–10): warm, vivid, and instantly memorable among dozens of candidates"
      ]
    },
    "authenticity_vs_rehearsed_score": {
      "type": "score",
      "instructions": "Rate how genuinely natural and personal the introduction feels versus stiff, robotic, or copied from a cliché interview template.",
      "criteria": [
        "Robotic template script (1–2): stuffed with stiff clichés ('passionate hardworking team player')",
        "Slightly over-rehearsed (3–4): sounds memorized or overly formal",
        "Standard interview polish (5–6): professional with a touch of personality",
        "Natural and genuine (7–8): sounds like a real, thoughtful human speaking comfortably",
        "Effortlessly authentic (9–10): sincere, distinctive voice that builds immediate trust"
      ]
    },
    "interview_impression_archetype": {
      "type": "choice",
      "instructions": "Identify the primary impression this self-introduction leaves on an interviewer.",
      "criteria": {
        "prepared_standout_hire": "Sharp, confident, well-structured, and backed by proof — builds immediate credibility.",
        "warm_and_likable_team_player": "Genuine, approachable, and easy to root for, even if slightly light on hard metrics.",
        "capable_but_too_humble": "Clearly has solid skills, but undersells accomplishments or hedges too much.",
        "rehearsed_textbook_script": "Polite and safe, but sounds overly memorized or packed with generic buzzwords.",
        "rambling_unfocused_pitch": "Covers too many unrelated details without landing a clear takeaway."
      }
    },
    "hiring_manager_verdict": {
      "type": "choice",
      "instructions": "Predict the interviewer's immediate gut reaction right after hearing this opening introduction.",
      "criteria": {
        "strong_yes_instant_momentum": "Sets a fantastic tone right away — interviewer is eager to explore deeper.",
        "solid_start_needs_more_proof": "Good baseline impression; interviewer will probe for concrete wins next.",
        "lukewarm_forgettable_opener": "Doesn't hurt the candidate, but doesn't make them stand out yet.",
        "needs_major_polish": "Unclear focus, weak confidence, or off-topic — needs a tighter rewrite before the real interview."
      }
    },
    "biggest_upgrade_tip": {
      "type": "choice",
      "instructions": "Choose the single highest-impact improvement to make this interview introduction significantly stronger.",
      "criteria": {
        "add_one_standout_achievement": "Weave in one specific project, result, or metric so your strengths are proven.",
        "tighten_present_past_future_arc": "Organize cleanly into who you are now, key past highlights, and what you want to build next.",
        "trim_fluff_and_stay_crisp": "Cut filler or unrelated backstory to keep the opener punchy and under 90 seconds.",
        "sound_more_confident_and_direct": "Swap hesitant phrasing for clear, grounded ownership of your work.",
        "end_with_forward_looking_hook": "Close by tying your story directly to the impact you want to make next.",
        "ready_for_the_interview": "Already clear, authentic, and compelling — ready to deliver with confidence."
      }
    }
  }
}
''',
    );
  }

  static DecisionTemplate _buildDmToneChecker(DateTime timestamp) {
    return StarterTemplateBuilder.fromRawJson(
      id: 'starter_dm_tone_checker',
      name: 'Text / DM Tone & Reply Checker',
      description:
          'Paste a received text or your draft reply — decodes warmth, passive-aggression, flirting signals, overthinking risk, hidden subtext, and the smartest next move.',
      mediaType: MediaType.text,
      timestamp: timestamp,
      questionTitleOverrides: const <String, String>{
        'passive_aggression_level': 'Passive-Aggression Level',
        'flirt_and_interest_signal': 'Flirt & Interest Signal',
      },
      choiceLabelOverrides: const <String, String>{
        'genuinely_warm_and_interested': 'Genuinely Warm & Interested',
        'subtle_flirting': 'Subtle Flirting',
        'genuinely_busy_no_drama': 'Genuinely Busy (No Drama)',
        'mildly_annoyed_or_distant': 'Mildly Annoyed or Distant',
        'polite_brush_off': 'Polite Brush-Off',
        'send_as_is': 'Send As-Is',
        'shorten_and_keep_cool': 'Shorten & Keep It Cool',
        'rewrite_warmer': 'Rewrite Warmer',
        'wait_and_dont_double_text': 'Wait & Don\'t Double-Text',
        'ask_one_direct_question': 'Ask One Direct Question',
      },
      rawJson: r'''
{
  "questions": {
    "sounds_friendly_and_safe": {
      "type": "noul",
      "instructions": "Does the message come across as friendly, respectful, and unlikely to cause accidental tension or misunderstanding?"
    },
    "contains_hidden_tension": {
      "type": "noul",
      "instructions": "Are there subtle signs of defensiveness, coldness, sarcasm, or unspoken annoyance in the wording or punctuation?"
    },
    "warmth_score": {
      "type": "score",
      "instructions": "Rate the emotional warmth and openness conveyed by the text.",
      "criteria": [
        "Ice cold (1–2): curt, dismissive, or noticeably distant",
        "Cool and guarded (3–4): polite but stiff or closed off",
        "Neutral everyday tone (5–6): normal casual texting",
        "Warm and engaging (7–8): friendly, upbeat, and welcoming",
        "Glowing warmth (9–10): enthusiastic, affectionate, and deeply inviting"
      ]
    },
    "clarity_score": {
      "type": "score",
      "instructions": "Rate how clear and unambiguous the intent of the message is without requiring mind-reading.",
      "criteria": [
        "Cryptic riddle (1–2): vague, mixed signals, or confusing intent",
        "Slightly unclear (3–4): leaves room for awkward misinterpretation",
        "Reasonably clear (5–6): standard everyday clarity",
        "Direct and clear (7–8): easy to understand with smooth tone",
        "Crystal clear (9–10): unmistakable intent with zero awkwardness"
      ]
    },
    "passive_aggression_level": {
      "type": "score",
      "instructions": "Rate the level of passive-aggressive subtext (cold periods, 'fine', 'no worries at all', guilt-tripping, or veiled sarcasm).",
      "criteria": [
        "Zero passive-aggression: completely straightforward and sincere",
        "Very faint edge: tiny hint of formality or tiredness",
        "Mildly sharp: subtle bite that could be read two ways",
        "Clearly passive-aggressive: unmistakable frostiness under polite words",
        "Weaponized politeness: peak passive-aggressive tension"
      ]
    },
    "flirt_and_interest_signal": {
      "type": "score",
      "instructions": "Rate how much playful charm, romantic curiosity, or enthusiastic interest is present in the message.",
      "criteria": [
        "Strictly dry / zero interest: flat, closed-ended, or purely transactional",
        "Polite platonic only: friendly with zero romantic spark",
        "Warm curiosity: engaging and keeping the conversation alive",
        "Playful spark: teasing, compliments, or clear flirty undertone",
        "Unmistakably smitten: bold charm and strong romantic momentum"
      ]
    },
    "overthinking_risk_score": {
      "type": "score",
      "instructions": "Rate how likely this message is to make the reader (or sender) spiral into over-analyzing every word and punctuation mark.",
      "criteria": [
        "Zero overthinking: simple, transparent, zero ambiguity",
        "Low risk: easy to read at face value",
        "Moderate risk: slightly open to interpretation",
        "High spiral potential: loaded phrasing or suspicious brevity",
        "3 AM screenshot-to-group-chat alert: guaranteed over-analysis"
      ]
    },
    "subtext_translation": {
      "type": "choice",
      "instructions": "Translate the most likely real subtext behind the message.",
      "criteria": {
        "genuinely_warm_and_interested": "They genuinely enjoy talking and want the conversation to continue.",
        "subtle_flirting": "Playful teasing or low-key romantic interest hidden in casual words.",
        "genuinely_busy_no_drama": "Short or plain purely because they are busy — nothing personal.",
        "mildly_annoyed_or_distant": "Something feels off, rushed, or quietly irritated.",
        "polite_brush_off": "Courteous phrasing gently wrapping up or declining without confrontation."
      }
    },
    "best_next_move": {
      "type": "choice",
      "instructions": "Recommend the smartest next step for sending or replying to this text.",
      "criteria": {
        "send_as_is": "Tone is spot-on — hit send without overthinking.",
        "shorten_and_keep_cool": "Trim the extra explanation and keep it crisp and effortless.",
        "rewrite_warmer": "Soften the phrasing slightly so it doesn't read colder than intended.",
        "wait_and_dont_double_text": "Give it breathing room before sending anything else.",
        "ask_one_direct_question": "Cut through the ambiguity with one clear, friendly question."
      }
    }
  }
}
''',
    );
  }

  static DecisionTemplate _buildResumeBioGrader(DateTime timestamp) {
    return StarterTemplateBuilder.fromRawJson(
      id: 'starter_resume_bio_grader',
      name: 'Resume & LinkedIn Bio Grader',
      description:
          'Paste a resume bullet, summary, or LinkedIn bio — scores measurable impact, recruiter hook, buzzword bloat, seniority presence, and the #1 fix to stand out.',
      mediaType: MediaType.text,
      timestamp: timestamp,
      questionTitleOverrides: const <String, String>{
        'impact_and_specificity_score': 'Impact & Specificity Score',
      },
      choiceLabelOverrides: const <String, String>{
        'instant_interview_invite': 'Instant Interview Invite',
        'strong_shortlist_candidate': 'Strong Shortlist Candidate',
        'skimmed_in_4_seconds': 'Skimmed in 4 Seconds',
        'lost_in_buzzword_soup': 'Lost in Buzzword Soup',
        'add_hard_metrics': 'Add Hard Metrics & Outcomes',
        'cut_generic_fluff': 'Cut Generic Fluff & Buzzwords',
        'sharpen_opening_hook': 'Sharpen the Opening Hook',
        'clarify_scope_and_ownership': 'Clarify Scope & Ownership',
        'ready_to_publish': 'Ready to Publish As-Is',
      },
      rawJson: r'''
{
  "questions": {
    "has_quantifiable_proof": {
      "type": "noul",
      "instructions": "Does the text include concrete numbers, percentages, scale, or verifiable outcomes rather than vague responsibilities?"
    },
    "free_of_empty_buzzwords": {
      "type": "noul",
      "instructions": "Is the copy mostly free of generic clichés ('results-driven', 'passionate self-starter', 'synergy', 'team player') without proof?"
    },
    "impact_and_specificity_score": {
      "type": "score",
      "instructions": "Rate how clearly the text demonstrates real achievements, business outcomes, and concrete skills.",
      "criteria": [
        "Vague duty list (1–2): generic job description with zero proof of results",
        "Light specifics (3–4): mentions tools or tasks but lacks measurable impact",
        "Solid competence (5–6): clear role scope with some tangible outcomes",
        "High-impact writing (7–8): crisp action verbs, clear ownership, and real metrics",
        "Top-1% standout proof (9–10): undeniable quantified impact that commands immediate attention"
      ]
    },
    "recruiter_hook_score": {
      "type": "score",
      "instructions": "Rate how quickly the opening line grabs a busy recruiter's or hiring manager's attention in a 6-second scan.",
      "criteria": [
        "Instant snooze (1–2): bland, buried lead, or dense wall of text",
        "Forgettable opener (3–4): blends in with hundreds of identical profiles",
        "Clean and readable (5–6): decent structure and clear positioning",
        "Compelling hook (7–8): sharp positioning that makes readers want to learn more",
        "Magnetic opener (9–10): unforgettable value proposition in the very first sentence"
      ]
    },
    "buzzword_bloat_score": {
      "type": "score",
      "instructions": "Rate how bloated the text is with corporate jargon or empty filler (1 = crisp and zero fluff, 5 = drowning in buzzwords).",
      "criteria": [
        "Razor-sharp & zero fluff: every word earns its space",
        "Mostly crisp: clean plain English with minimal filler",
        "Moderate corporate speak: a few cliché phrases mixed in",
        "Heavy buzzword padding: inflated language masking thin specifics",
        "Peak corporate bingo: almost entirely empty jargon"
      ]
    },
    "seniority_presence_score": {
      "type": "score",
      "instructions": "Rate the level of ownership, strategic thinking, and professional authority projected by the writing.",
      "criteria": [
        "Passive helper tone (1–2): 'assisted with' / 'helped on' phrasing",
        "Early-career execution (3–4): focused purely on assigned tasks",
        "Solid mid-level owner (5–6): owns deliverables reliably",
        "Senior / lead authority (7–8): drives outcomes, architecture, or cross-team impact",
        "Executive / founder presence (9–10): crisp strategic leadership and unmistakable authority"
      ]
    },
    "recruiter_reaction": {
      "type": "choice",
      "instructions": "Predict the most likely reaction from a recruiter scanning this text.",
      "criteria": {
        "instant_interview_invite": "Crisp impact and clear positioning — straight to the top of the pile.",
        "strong_shortlist_candidate": "Credible, clear, and well-written — solidly makes the shortlist.",
        "skimmed_in_4_seconds": "Not bad, just too generic to stand out from other applicants.",
        "lost_in_buzzword_soup": "Too much fluff or unclear scope — needs a sharper rewrite."
      }
    },
    "biggest_fix_needed": {
      "type": "choice",
      "instructions": "Identify the single highest-leverage edit to make this resume bullet or bio much stronger.",
      "criteria": {
        "add_hard_metrics": "Include numbers, %, revenue, users, or time saved to prove impact.",
        "cut_generic_fluff": "Strip cliché adjectives and replace them with concrete verbs.",
        "sharpen_opening_hook": "Lead immediately with your strongest specialty and differentiator.",
        "clarify_scope_and_ownership": "Make clear what YOU personally built, led, or decided.",
        "ready_to_publish": "Already tight, specific, and persuasive — no major changes needed."
      }
    }
  }
}
''',
    );
  }

  static DecisionTemplate _buildStartupPitchJudge(DateTime timestamp) {
    return StarterTemplateBuilder.fromRawJson(
      id: 'starter_startup_pitch_judge',
      name: 'Startup Pitch Brutal Judge',
      description:
          'Paste a 2–3 sentence startup or side-project pitch — pressure-tests pain urgency, differentiation, monetization, weekend-MVP feasibility, and gives a VC verdict.',
      mediaType: MediaType.text,
      timestamp: timestamp,
      questionTitleOverrides: const <String, String>{
        'pain_point_urgency_score': 'Pain-Point Urgency Score',
        'weekend_mvp_feasibility_score': 'Weekend-MVP Feasibility Score',
      },
      choiceLabelOverrides: const <String, String>{
        'shut_up_take_my_seed_round': 'Shut Up & Take My Seed Round',
        'strong_indie_cashflow_play': 'Strong Indie / Cashflow Play',
        'cool_feature_not_a_company': 'Cool Feature, Not a Company',
        'already_50_clones_out_there': 'Already 50 Clones Out There',
        'solution_looking_for_a_problem': 'Solution Looking for a Problem',
        'talk_to_10_paying_users': 'Talk to 10 Target Users First',
        'ship_weekend_landing_page': 'Ship a Weekend Landing Page & Waitlist',
        'build_tiny_v1_and_charge': 'Build a Tiny V1 & Charge Day 1',
        'narrow_the_niche_sharply': 'Narrow the Niche Sharply',
        'pivot_the_core_angle': 'Pivot the Core Angle',
      },
      rawJson: r'''
{
  "questions": {
    "solves_hair_on_fire_problem": {
      "type": "noul",
      "instructions": "Does this idea solve a frequent, urgent, painful problem rather than a mild 'nice-to-have' vitamin?"
    },
    "target_customer_is_clear": {
      "type": "noul",
      "instructions": "Is it immediately obvious who the exact target buyer/user is and where to find them?"
    },
    "pain_point_urgency_score": {
      "type": "score",
      "instructions": "Rate how badly target users actually feel this pain today and would switch to fix it.",
      "criteria": [
        "Imaginary pain (1–2): nobody is actively looking for this",
        "Mild inconvenience (3–4): nice idea, low urgency to adopt",
        "Real recurring annoyance (5–6): meaningful pain for a specific group",
        "Acute workflow headache (7–8): costs users real time, money, or stress",
        "Hair-on-fire urgency (9–10): users are hacking together ugly workarounds right now"
      ]
    },
    "differentiation_score": {
      "type": "score",
      "instructions": "Rate how distinct and defensible the angle is compared to existing incumbents, spreadsheets, or free AI tools.",
      "criteria": [
        "Exact clone (1–2): indistinguishable from dozens of existing products",
        "Thin wrapper (3–4): easy for an incumbent to copy in an afternoon",
        "Clever niche angle (5–6): clear focus on an underserved segment",
        "Strong unique wedge (7–8): differentiated workflow, distribution, or UX insight",
        "Category-defining wedge (9–10): 10x better approach with genuine moat potential"
      ]
    },
    "monetization_clarity_score": {
      "type": "score",
      "instructions": "Rate how obvious and realistic it is to charge real money for this product.",
      "criteria": [
        "Zero willingness to pay (1–2): users expect this free forever",
        "Tough ad-only grind (3–4): requires massive viral scale to earn a dollar",
        "Plausible freemium / Pro tier (5–6): reasonable consumer or creator pricing",
        "Clear paid value (7–8): easy subscription or transaction value proposition",
        "No-brainer ROI (9–10): pays for itself immediately for buyers"
      ]
    },
    "weekend_mvp_feasibility_score": {
      "type": "score",
      "instructions": "Rate how realistically one builder could ship a testable MVP and validate demand in a weekend or two.",
      "criteria": [
        "Multi-year moonshot (1–2): heavy regulation, hardware, or massive two-sided marketplace",
        "Heavy build (3–4): months of engineering before first useful test",
        "Focused 2-week sprint (5–6): doable with tight scope cuts",
        "Fast weekend prototype (7–8): clean MVP testable within days",
        "Ship tonight (9–10): can validate with a tiny tool or concierge MVP immediately"
      ]
    },
    "investor_verdict": {
      "type": "choice",
      "instructions": "Deliver the blunt, memorable Shark-Tank / VC pitch verdict.",
      "criteria": {
        "shut_up_take_my_seed_round": "Sharp pain, clear buyer, strong wedge — high-conviction bet.",
        "strong_indie_cashflow_play": "Maybe not a billion-dollar VC rocket, but a killer profitable business.",
        "cool_feature_not_a_company": "Fun capability, but feels like a feature inside a bigger tool.",
        "already_50_clones_out_there": "Crowded red ocean — needs a much sharper niche or distribution hook.",
        "solution_looking_for_a_problem": "Clever tech, unclear who truly needs it enough to pay."
      }
    },
    "smartest_first_milestone": {
      "type": "choice",
      "instructions": "Choose the smartest immediate validation step before spending months building.",
      "criteria": {
        "talk_to_10_paying_users": "Interview 10 target buyers to confirm exact pain and willingness to pay.",
        "ship_weekend_landing_page": "Test messaging and demand with a crisp landing page + pre-order/waitlist.",
        "build_tiny_v1_and_charge": "Scope down to the core loop, ship in days, and ask for the first paid customer.",
        "narrow_the_niche_sharply": "Pick one hyper-specific audience instead of building for 'everyone'.",
        "pivot_the_core_angle": "Rethink the core problem or business model before writing code."
      }
    }
  }
}
''',
    );
  }

  static DecisionTemplate _buildRedGreenFlagCheck(DateTime timestamp) {
    return StarterTemplateBuilder.fromRawJson(
      id: 'starter_red_green_flag',
      name: 'Red Flag vs Green Flag Check',
      description:
          'Describe any dating, friendship, or workplace situation — scores healthy boundaries, communication maturity, drama risk, and delivers the official flag color verdict.',
      mediaType: MediaType.text,
      timestamp: timestamp,
      choiceLabelOverrides: const <String, String>{
        'pure_green_flag': 'Pure Green Flag',
        'harmless_beige_flag': 'Harmless Beige Flag',
        'yellow_caution_flag': 'Yellow Caution Flag',
        'bright_red_flag': 'Bright Red Flag',
        'sprint_the_other_way': 'Sprint the Other Way',
        'lean_in_and_appreciate': 'Lean In & Appreciate It',
        'have_one_calm_honest_talk': 'Have One Calm, Honest Talk',
        'set_a_firm_boundary_now': 'Set a Firm Boundary Now',
        'observe_patterns_before_trusting': 'Observe Patterns Before Trusting',
        'walk_away_cleanly': 'Walk Away Cleanly',
      },
      rawJson: r'''
{
  "questions": {
    "shows_basic_respect": {
      "type": "noul",
      "instructions": "Does the behavior described show genuine respect for the other person's time, feelings, and autonomy?"
    },
    "healthy_long_term_sign": {
      "type": "noul",
      "instructions": "If this exact behavior repeated regularly over the next year, would it make the relationship healthier and safer?"
    },
    "healthy_boundary_score": {
      "type": "score",
      "instructions": "Rate how respectful and healthy the personal boundaries are in this situation.",
      "criteria": [
        "Major boundary violation (1–2): controlling, manipulative, or dismissive of consent/limits",
        "Poor boundaries (3–4): pushy, guilt-tripping, or inconsiderate",
        "Mixed / messy human moment (5–6): slightly clumsy but repairable",
        "Respectful boundaries (7–8): considerate, clear, and mutually respectful",
        "Gold-standard boundaries (9–10): deeply respectful, safe, and emotionally secure"
      ]
    },
    "communication_maturity_score": {
      "type": "score",
      "instructions": "Rate the honesty, directness, empathy, and accountability shown in how the situation was handled.",
      "criteria": [
        "Toxic or evasive (1–2): gaslighting, stonewalling, lying, or hostile blame",
        "Immature handling (3–4): passive-aggressive, defensive, or hot-and-cold",
        "Average everyday communication (5–6): imperfect but well-meaning",
        "Mature and thoughtful (7–8): listens, owns mistakes, and communicates clearly",
        "Emotionally fluent (9–10): rare empathy, accountability, and calm clarity"
      ]
    },
    "long_term_compatibility_score": {
      "type": "score",
      "instructions": "Rate how promising this dynamic looks for trust and peace of mind over the long run.",
      "criteria": [
        "Guaranteed heartbreak or burnout (1–2): unsustainable and draining",
        "Rocky odds (3–4): requires major change to work",
        "Uncertain / depends on follow-through (5–6): needs more evidence",
        "Strong foundation (7–8): encouraging signs of reliability and care",
        "Keeper material (9–10): peaceful, supportive, and built to last"
      ]
    },
    "drama_risk_score": {
      "type": "score",
      "instructions": "Rate how likely this pattern is to spiral into unnecessary stress, confusion, or recurring drama (1 = pure peace, 5 = maximum chaos).",
      "criteria": [
        "Zero drama: calm, grounded, and drama-free",
        "Low risk: minor misunderstanding easily cleared up",
        "Moderate friction: could escalate if left unspoken",
        "High drama risk: recurring mind games or volatility",
        "Five-alarm chaos: constant stress and emotional whiplash"
      ]
    },
    "flag_verdict": {
      "type": "choice",
      "instructions": "Assign the official color-coded flag verdict for this situation.",
      "criteria": {
        "pure_green_flag": "Thoughtful, consistent, emotionally mature behavior — rare and healthy.",
        "harmless_beige_flag": "Mildly quirky or funny habit, completely harmless.",
        "yellow_caution_flag": "Not an instant dealbreaker, but definitely worth talking about and watching.",
        "bright_red_flag": "Clear warning sign of disrespect, manipulation, or poor character.",
        "sprint_the_other_way": "Non-negotiable dealbreaker — protect your peace immediately."
      }
    },
    "recommended_response": {
      "type": "choice",
      "instructions": "Pick the wisest next move for handling this situation.",
      "criteria": {
        "lean_in_and_appreciate": "Acknowledge the green flag and reciprocate the good energy.",
        "have_one_calm_honest_talk": "Address it directly and kindly without assuming the worst.",
        "set_a_firm_boundary_now": "State your limit clearly and judge them by how they react.",
        "observe_patterns_before_trusting": "Don't overreact yet, but watch actions closely over words.",
        "walk_away_cleanly": "Step back and invest your energy elsewhere."
      }
    }
  }
}
''',
    );
  }

  static DecisionTemplate _buildExcuseApologyDetector(DateTime timestamp) {
    return StarterTemplateBuilder.fromRawJson(
      id: 'starter_excuse_apology_detector',
      name: 'Excuse & Apology Detector',
      description:
          'Paste any excuse, late-cancel text, or apology — runs a playful lie-detector on sincerity, believability, real accountability, and forgiveness odds.',
      mediaType: MediaType.text,
      timestamp: timestamp,
      choiceLabelOverrides: const <String, String>{
        '100_percent_genuine': '100% Genuine',
        'probably_true_slightly_embellished':
            'Probably True (Slightly Embellished)',
        'suspiciously_detailed': 'Suspiciously Detailed',
        'classic_stall_tactic': 'Classic Stall Tactic',
        'pure_creative_fiction': 'Pure Creative Fiction',
        'instant_forgiveness': 'Instant Forgiveness',
        'forgive_with_playful_teasing': 'Forgive with Playful Teasing',
        'needs_better_follow_through': 'Needs Better Follow-Through',
        'hold_the_receipts': 'Hold the Receipts (Not Buying It)',
      },
      rawJson: r'''
{
  "questions": {
    "takes_real_accountability": {
      "type": "noul",
      "instructions": "Does the message own the mistake clearly without shifting blame, making excuses, or saying 'I'm sorry you felt that way'?"
    },
    "sounds_believable": {
      "type": "noul",
      "instructions": "Does the explanation sound plausible and natural rather than overly convoluted or convenient?"
    },
    "sincerity_score": {
      "type": "score",
      "instructions": "Rate how emotionally genuine and heartfelt the apology or explanation feels.",
      "criteria": [
        "Completely hollow (1–2): copy-paste non-apology or zero remorse",
        "Half-hearted (3–4): reluctant or rushed acknowledgment",
        "Reasonably polite (5–6): standard everyday apology",
        "Genuinely remorseful (7–8): warm, personal, and owns the impact",
        "Deeply sincere (9–10): vulnerable, accountable, and backed by action"
      ]
    },
    "believability_score": {
      "type": "score",
      "instructions": "Rate how convincing the story or excuse sounds on a realism check.",
      "criteria": [
        "Dog ate my Wi-Fi (1–2): wildly implausible or full of holes",
        "Stretching the truth (3–4): sounds suspiciously convenient",
        "Plausible enough (5–6): could realistically happen",
        "Very believable (7–8): natural, grounded, and consistent",
        "100% airtight truth (9–10): completely transparent and believable"
      ]
    },
    "accountability_score": {
      "type": "score",
      "instructions": "Rate how directly the sender accepts responsibility and offers a concrete fix or reschedule.",
      "criteria": [
        "Zero ownership (1–2): blames traffic, fate, or the recipient",
        "Deflecting (3–4): 'sorry, BUT...' heavy justification",
        "Partial ownership (5–6): says sorry but vague on next steps",
        "Strong ownership (7–8): owns the slip cleanly and offers a solution",
        "Exemplary accountability (9–10): zero excuses, clear repair plan, respects your time"
      ]
    },
    "lie_detector_verdict": {
      "type": "choice",
      "instructions": "Deliver the playful lie-detector verdict on this excuse or apology.",
      "criteria": {
        "100_percent_genuine": "Honest, grounded, and sincere — no cap detected.",
        "probably_true_slightly_embellished": "Core story is real, maybe dramatized by 15%.",
        "suspiciously_detailed": "Way too many unrequested side details — classic over-explaining.",
        "classic_stall_tactic": "Polite delay move buying time rather than giving the real reason.",
        "pure_creative_fiction": "Award-winning storytelling, zero resemblance to reality."
      }
    },
    "forgiveness_odds": {
      "type": "choice",
      "instructions": "Judge how easily the recipient should forgive this message.",
      "criteria": {
        "instant_forgiveness": "Clear, respectful, and sincere — let it go immediately.",
        "forgive_with_playful_teasing": "Forgive them, but they definitely owe you coffee next time.",
        "needs_better_follow_through": "Accept politely, then watch whether their actions actually match.",
        "hold_the_receipts": "Weak non-apology or blatant fib — do not let this slide unaddressed."
      }
    }
  }
}
''',
    );
  }

  static DecisionTemplate _buildWorkMessagePolish(DateTime timestamp) {
    return StarterTemplateBuilder.fromRawJson(
      id: 'starter_work_message_polish',
      name: 'Work Email & Slack Polish Check',
      description:
          'Paste a draft email or Slack message before hitting send — scores clarity, conciseness, diplomacy, perceived tone, and catches accidental bluntness.',
      mediaType: MediaType.text,
      timestamp: timestamp,
      choiceLabelOverrides: const <String, String>{
        'safe_to_send_now': 'Safe to Send Now',
        'reads_too_blunt': 'Reads Too Blunt / Cold',
        'could_be_one_sentence': 'Could Have Been One Sentence',
        'too_apologetic_or_soft': 'Too Apologetic / Soft',
        'missing_clear_ask': 'Missing a Clear Ask or Deadline',
        'confident_and_helpful': 'Confident & Helpful',
        'crisp_and_assertive': 'Crisp & Assertive',
        'defensive_or_tense': 'Defensive or Tense',
        'overly_stiff_corporate': 'Overly Stiff / Corporate',
        'uncertain_and_hesitant': 'Uncertain & Hesitant',
      },
      rawJson: r'''
{
  "questions": {
    "ready_to_send_safely": {
      "type": "noul",
      "instructions": "Is this draft professional, clear, and safe to send to a colleague, manager, or client without risking misunderstandings?"
    },
    "has_clear_next_step": {
      "type": "noul",
      "instructions": "Will the reader immediately know what action, decision, or reply is expected from them after reading?"
    },
    "clarity_score": {
      "type": "score",
      "instructions": "Rate how quickly a busy coworker can grasp the main point on a single skim.",
      "criteria": [
        "Confusing tangle (1–2): buried point, unclear ask, or muddled structure",
        "Rambling (3–4): makes the reader work too hard to find the point",
        "Clear enough (5–6): understandable everyday work message",
        "Sharp and scannable (7–8): structured, direct, and effortless to read",
        "Executive clarity (9–10): crystal-clear point, context, and action item"
      ]
    },
    "conciseness_score": {
      "type": "score",
      "instructions": "Rate how tight and respectful of the reader's time the message is.",
      "criteria": [
        "Essay that should be a bullet (1–2): massive wall of text",
        "Wordy (3–4): noticeable throat-clearing and repetition",
        "Reasonable length (5–6): normal work message density",
        "Tight and punchy (7–8): zero wasted paragraphs",
        "Surgical precision (9–10): maximum clarity in minimum words"
      ]
    },
    "diplomacy_and_tone_score": {
      "type": "score",
      "instructions": "Rate how collaborative, respectful, and emotionally intelligent the message sounds.",
      "criteria": [
        "HR-meeting hazard (1–2): hostile, blaming, or visibly irritated",
        "Frosty or curt (3–4): could easily sound passive-aggressive in text",
        "Neutral business tone (5–6): standard professional politeness",
        "Constructive and tactful (7–8): firm yet respectful and collaborative",
        "Masterclass diplomacy (9–10): builds trust even when delivering tough feedback"
      ]
    },
    "send_risk_verdict": {
      "type": "choice",
      "instructions": "Give the pre-send risk verdict for this work email or Slack draft.",
      "criteria": {
        "safe_to_send_now": "Clean, clear, and professional — hit send with confidence.",
        "reads_too_blunt": "Good point, but add a touch of warmth so it doesn't feel harsh.",
        "could_be_one_sentence": "Cut 50% of the words and lead straight with the bottom line.",
        "too_apologetic_or_soft": "Drop unnecessary 'just checking / sorry to bother' filler and sound more assured.",
        "missing_clear_ask": "Add an explicit next step, owner, or target timeline before sending."
      }
    },
    "perceived_tone": {
      "type": "choice",
      "instructions": "Predict how the recipient will perceive the sender's tone.",
      "criteria": {
        "confident_and_helpful": "Organized, proactive, and easy to work with.",
        "crisp_and_assertive": "Direct, decisive, and focused on results.",
        "defensive_or_tense": "Reads slightly frustrated, guarded, or finger-pointing.",
        "overly_stiff_corporate": "Sounds robotic or overloaded with formal templates.",
        "uncertain_and_hesitant": "Hedged language makes the sender sound unsure of themselves."
      }
    }
  }
}
''',
    );
  }

  static DecisionTemplate _buildStoryDreamRater(DateTime timestamp) {
    return StarterTemplateBuilder.fromRawJson(
      id: 'starter_story_dream_rater',
      name: 'Dream, Story & Movie Concept Rater',
      description:
          'Paste a bizarre dream, short story hook, or video script idea — scores originality, emotional hook, binge/viral potential, genre match, and Hollywood greenlight odds.',
      mediaType: MediaType.text,
      timestamp: timestamp,
      questionTitleOverrides: const <String, String>{
        'binge_and_viral_potential_score': 'Binge & Viral Potential Score',
      },
      choiceLabelOverrides: const <String, String>{
        'sci_fi_mind_bender': 'Sci-Fi Mind-Bender',
        'a24_indie_drama': 'A24 Indie / Surreal Drama',
        'blockbuster_thriller': 'Blockbuster Thriller / Mystery',
        'unhinged_comedy_chaos': 'Unhinged Comedy Chaos',
        'cozy_romance_or_fantasy': 'Cozy Romance or Fantasy',
        'greenlight_100m_budget': 'Greenlight (\$100M Budget)',
        'cult_classic_mini_series': 'Cult-Classic Mini-Series',
        'viral_short_film_or_reel': 'Viral Short Film or Reel',
        'needs_stronger_ending_twist': 'Needs a Stronger Ending Twist',
        'strictly_for_the_dream_journal': 'Strictly for the Dream Journal',
      },
      rawJson: r'''
{
  "questions": {
    "has_memorable_hook": {
      "type": "noul",
      "instructions": "Does the concept contain a fresh image, twist, conflict, or 'what-if' premise that immediately grabs curiosity?"
    },
    "could_sustain_full_story": {
      "type": "noul",
      "instructions": "Does the premise have enough stakes and momentum to expand beyond a single scene into a full story or episode?"
    },
    "originality_score": {
      "type": "score",
      "instructions": "Rate how fresh, unexpected, and imaginative the concept feels compared to recycled tropes.",
      "criteria": [
        "Seen it 100 times (1–2): completely predictable cliché",
        "Familiar remix (3–4): minor twist on a very common trope",
        "Interesting spin (5–6): recognizable genre with a fun angle",
        "Fresh and inventive (7–8): standout premise that makes people say 'wait, tell me more'",
        "Wildly original (9–10): unforgettable, lightning-in-a-bottle concept"
      ]
    },
    "emotional_hook_score": {
      "type": "score",
      "instructions": "Rate how strongly the idea sparks curiosity, humor, suspense, awe, or emotional investment.",
      "criteria": [
        "Flat stakes (1–2): hard to care what happens next",
        "Mild intrigue (3–4): mildly amusing or curious",
        "Solid engagement (5–6): fun to read and follow",
        "Compelling pull (7–8): strong stakes, vibe, or emotional resonance",
        "Impossible to look away (9–10): instant chills, laughs, or heartbreak"
      ]
    },
    "binge_and_viral_potential_score": {
      "type": "score",
      "instructions": "Rate how shareable or binge-worthy this concept would be as a movie, show, book, or viral short.",
      "criteria": [
        "Niche personal journal only (1–2): mostly only funny if you were there",
        "Small cult audience (3–4): appeals to a specific subculture",
        "Fun crowd-pleaser (5–6): solid entertainment appeal",
        "High word-of-mouth hit (7–8): people would immediately text friends about it",
        "Cultural phenomenon (9–10): instant trending topic and fan theories everywhere"
      ]
    },
    "coherence_score": {
      "type": "score",
      "instructions": "Rate how cleanly the logic and narrative flow hang together (even within surreal dream rules).",
      "criteria": [
        "Pure fever-dream chaos (1–2): zero continuity, total surreal randomness",
        "Loose dream logic (3–4): jumping scenes held together by vibes",
        "Workable rough draft (5–6): clear core thread needing polish",
        "Well-structured narrative (7–8): clear setup, escalation, and payoff",
        "Screenplay-ready tight (9–10): crisp structure and cohesive world rules"
      ]
    },
    "genre_match": {
      "type": "choice",
      "instructions": "Pick the closest film/TV genre that fits this dream or story concept.",
      "criteria": {
        "sci_fi_mind_bender": "Christopher Nolan / Black Mirror style high-concept twist.",
        "a24_indie_drama": "Atmospheric, surreal, poetic, or deeply psychological character piece.",
        "blockbuster_thriller": "High-stakes suspense, heist, mystery, or edge-of-your-seat action.",
        "unhinged_comedy_chaos": "Absurd, hilarious escalation that belongs in a cult comedy.",
        "cozy_romance_or_fantasy": "Heartwarming, magical, nostalgic, or feel-good adventure."
      }
    },
    "hollywood_greenlight_verdict": {
      "type": "choice",
      "instructions": "Deliver the studio executive greenlight verdict.",
      "criteria": {
        "greenlight_100m_budget": "Call the director right now — theatrical blockbuster potential.",
        "cult_classic_mini_series": "Perfect 6-episode streaming obsession with huge replay value.",
        "viral_short_film_or_reel": "Punchy, clever premise ideal for a 60-second short or anthology episode.",
        "needs_stronger_ending_twist": "Great setup and vibe, just needs a sharper payoff to stick the landing.",
        "strictly_for_the_dream_journal": "Hilariously weird personal brain-movie — treasure it, don't pitch Netflix."
      }
    }
  }
}
''',
    );
  }

  static DecisionTemplate _buildPurchaseRegretPredictor(DateTime timestamp) {
    return StarterTemplateBuilder.fromRawJson(
      id: 'starter_purchase_regret_predictor',
      name: 'Big Purchase & Regret Predictor',
      description:
          'Describe something you are tempted to buy (item, price, and why) — scores practical value, cost-per-use, impulse risk, 6-month satisfaction, and whether to wait 48 hours.',
      mediaType: MediaType.text,
      timestamp: timestamp,
      questionTitleOverrides: const <String, String>{
        'cost_per_use_score': 'Cost-Per-Use Efficiency Score',
        'six_month_satisfaction_score': '6-Month Satisfaction Odds',
      },
      choiceLabelOverrides: const <String, String>{
        'smart_upgrade_buy_it': 'Smart Upgrade — Buy It',
        'wait_48_hours_first': 'Wait 48 Hours First',
        'look_for_cheaper_alternative': 'Look for a Smarter Alternative',
        'future_dust_collector_skip': 'Future Dust Collector — Skip It',
        'calculated_value_investor': 'Calculated Value Investor',
        'dopamine_midnight_shopper': 'Dopamine Midnight Shopper',
        'hobby_phase_optimist': 'Hobby-Phase Optimist',
        'buy_it_for_life_upgrader': 'Buy-It-For-Life Upgrader',
      },
      rawJson: r'''
{
  "questions": {
    "solves_real_daily_need": {
      "type": "noul",
      "instructions": "Does this purchase genuinely improve a frequent daily task, health, work, or quality of life rather than just satisfying a passing craving?"
    },
    "worth_buying_right_now": {
      "type": "noul",
      "instructions": "Weighing price, usefulness, timing, and regret risk, is buying this right now a smart move?"
    },
    "practical_value_score": {
      "type": "score",
      "instructions": "Rate the real-world utility and everyday usefulness of this item for the buyer.",
      "criteria": [
        "Pure novelty (1–2): fun for 10 minutes, zero practical use",
        "Occasional luxury (3–4): nice to have a few times a year",
        "Moderately useful (5–6): helpful in specific situations",
        "High everyday utility (7–8): used multiple times a week with clear benefits",
        "Daily life-changer (9–10): upgrades work, health, or comfort every single day"
      ]
    },
    "cost_per_use_score": {
      "type": "score",
      "instructions": "Rate the long-term value relative to its price and expected usage frequency.",
      "criteria": [
        "Painfully overpriced (1–2): steep price for rare usage or fast depreciation",
        "Poor value ratio (3–4): mostly paying for hype or branding",
        "Fair market value (5–6): reasonable price for what you get",
        "Strong value (7–8): durable and frequently used for the price",
        "Unbeatable ROI (9–10): low cost-per-use that pays for itself quickly"
      ]
    },
    "impulse_buy_risk_score": {
      "type": "score",
      "instructions": "Rate how much this decision feels driven by FOMO, late-night scrolling, sale hype, or emotional boredom (1 = deeply researched, 5 = pure impulse).",
      "criteria": [
        "Calm & researched: planned well in advance with clear need",
        "Mostly intentional: thought about it for weeks",
        "Slightly tempted: mix of genuine want and shiny-object appeal",
        "High impulse alert: fueled by ads, hype, or a 'limited-time' sale",
        "3 AM Add-to-Cart fever: pure dopamine craving — close the tab"
      ]
    },
    "six_month_satisfaction_score": {
      "type": "score",
      "instructions": "Predict how happy the buyer will still feel about owning this 6 months from today.",
      "criteria": [
        "Instant buyer's remorse (1–2): collecting dust in a closet within 2 weeks",
        "Fading novelty (3–4): excitement wears off quickly",
        "Mildly satisfied (5–6): fine purchase, neither thrilling nor regretted",
        "Glad you bought it (7–8): still regularly used and appreciated",
        "Zero-regret favorite (9–10): wish you had bought it a year earlier"
      ]
    },
    "purchase_verdict": {
      "type": "choice",
      "instructions": "Deliver the final buy-or-skip verdict.",
      "criteria": {
        "smart_upgrade_buy_it": "High value, low regret risk, clear use case — enjoy it guilt-free.",
        "wait_48_hours_first": "Park it in the cart for 2 days; if you still want it then, revisit.",
        "look_for_cheaper_alternative": "The need is real, but a better-value or pre-owned option makes more sense.",
        "future_dust_collector_skip": "Classic impulse trap — save your money for something you'll truly love."
      }
    },
    "buyer_archetype": {
      "type": "choice",
      "instructions": "Playfully identify the shopping psychology behind this purchase.",
      "criteria": {
        "calculated_value_investor": "Compared reviews, checked specs, and knows the exact ROI.",
        "dopamine_midnight_shopper": "Saw one slick review video and immediately felt a sudden 'need'.",
        "hobby_phase_optimist": "Buying pro-level gear for a brand-new hobby started 3 days ago.",
        "buy_it_for_life_upgrader": "Replacing a worn-out essential with something built to last years."
      }
    }
  }
}
''',
    );
  }
}
