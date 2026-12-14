import '../models/decision_template.dart';
import 'starter_template_builder.dart';

/// Flagship comprehensive text-writing analysis template — the text counterpart
/// to [StarterFaceAnalysisTemplate] (19 mixed noul / score / choice questions
/// judging genre, voice, clarity, emotional impact, human-vs-AI feel, writer
/// archetype, superpower, and editorial upgrades).
class StarterWritingAnalyzerTemplate {
  StarterWritingAnalyzerTemplate._();

  static const String templateId = 'starter_writing_analyzer';
  static const String templateName = 'Writing X-Ray & Style Critic';
  static const String templateDescription =
      'Paste any piece of writing — story, essay, poem, caption, email, or rant — to detect its genre, voice, tone, human-vs-AI feel, readability, writer archetype, and editorial superpower.';

  static const String rawJson = r'''
{
  "questions": {
    "is_coherent_writing": {
      "type": "noul",
      "instructions": "Does the input contain meaningful, coherent writing (a sentence, paragraph, poem, message, story, or article) rather than random gibberish or empty filler?"
    },
    "has_strong_opening_hook": {
      "type": "noul",
      "instructions": "Does the very first line or sentence immediately pull the reader in with curiosity, emotion, sharp clarity, or strong rhythm?"
    },
    "sounds_human_authored": {
      "type": "noul",
      "instructions": "Does the writing feel organically human — with authentic voice, specific details, and natural cadence — rather than generic formulaic AI prose?"
    },
    "overall_writing_quality": {
      "type": "score",
      "instructions": "Rate the overall craft and effectiveness of the writing based on voice, clarity, structure, word choice, and how well it accomplishes its apparent purpose.",
      "criteria": [
        "Rough draft / struggling (1–2): unclear, disjointed, or hard to follow",
        "Basic functional writing (3–4): gets a simple point across with plain phrasing",
        "Solid everyday writing (5–6): clean, readable, and competent",
        "Strong crafted writing (7–8): vivid, well-paced, engaging voice with sharp word choice",
        "Publish-worthy mastery (9–10): unforgettable voice, effortless rhythm, and standout craft"
      ]
    },
    "clarity_and_readability": {
      "type": "score",
      "instructions": "Rate how effortlessly a reader understands every sentence on the first pass without stumbling over awkward phrasing or tangled structure.",
      "criteria": [
        "Confusing or tangled (1–2): hard to parse without re-reading multiple times",
        "Clunky flow (3–4): wordy sentences or uneven transitions",
        "Readable everyday prose (5–6): clear enough with minor rough spots",
        "Crisp and smooth (7–8): effortless flow, clean phrasing, and strong transitions",
        "Glass-clear elegance (9–10): every sentence lands instantly with zero friction"
      ]
    },
    "emotional_resonance": {
      "type": "score",
      "instructions": "Rate how strongly the writing stirs a real emotional response (warmth, laughter, tension, awe, nostalgia, or empathy).",
      "criteria": [
        "Emotionally flat (1–2): sterile, dry, or purely mechanical",
        "Mild tone only (3–4): polite or factual with light personality",
        "Noticeable feeling (5–6): relatable human mood comes through",
        "Strongly evocative (7–8): genuinely moving, funny, gripping, or poignant",
        "Unforgettable emotional punch (9–10): lingers in the reader's mind long after finishing"
      ]
    },
    "originality_and_voice": {
      "type": "score",
      "instructions": "Rate how fresh, distinctive, and personal the writer's voice and phrasing feel compared to recycled clichés.",
      "criteria": [
        "Pure cliché / generic (1–2): sounds copied from a generic template",
        "Familiar phrasing (3–4): safe, predictable expressions",
        "Pleasant personal voice (5–6): natural tone with a few nice turns of phrase",
        "Distinctive and fresh (7–8): unmistakable voice, creative metaphors, or sharp perspective",
        "Iconic original voice (9–10): nobody else could have written this exact piece"
      ]
    },
    "hook_and_pacing": {
      "type": "score",
      "instructions": "Evaluate momentum from start to finish: opening grip, sentence-length rhythm, and how smoothly the piece builds to its ending.",
      "criteria": [
        "Stalls immediately (1–2): slow throat-clearing, flat pacing, or abrupt weak ending",
        "Uneven momentum (3–4): drags in the middle or rushes the payoff",
        "Steady everyday pace (5–6): holds attention comfortably",
        "Gripping flow (7–8): snappy cadence and satisfying arc from open to close",
        "Page-turner rhythm (9–10): impossible to stop reading with a mic-drop ending"
      ]
    },
    "persuasiveness_and_punch": {
      "type": "score",
      "instructions": "Rate how memorable, convincing, or quotable the core message feels.",
      "criteria": [
        "No clear takeaway (1–2): fades from memory seconds after reading",
        "Mild point (3–4): understandable but low punch",
        "Solid takeaway (5–6): makes its point cleanly",
        "Compelling and quotable (7–8): persuasive framing with lines worth highlighting",
        "Mic-drop impact (9–10): deeply convincing, sharp, and instantly shareable"
      ]
    },
    "writing_genre_type": {
      "type": "choice",
      "instructions": "Identify what type or genre of writing this text most closely represents.",
      "criteria": {
        "creative_story_fiction": "Short story, scene, narrative fiction, dialogue, or world-building.",
        "poetry_or_song_lyrics": "Poem, verse, spoken word, couplets, or song lyrics.",
        "personal_journal_reflection": "Diary entry, personal reflection, confession, or heartfelt life thoughts.",
        "essay_or_opinion_article": "Structured essay, blog post, commentary, or thought-leadership piece.",
        "social_post_or_caption": "Tweet/thread, Instagram caption, LinkedIn post, or punchy viral take.",
        "email_or_personal_message": "Email, DM, letter, apology, or direct interpersonal message.",
        "professional_bio_or_cover_letter": "Resume summary, interview intro, cover letter, or career profile.",
        "marketing_pitch_or_copy": "Startup pitch, ad copy, landing page, or persuasive sales writing.",
        "academic_or_technical_writing": "Research explanation, documentation, analysis, or formal study text.",
        "humor_satire_or_rant": "Comedic bit, roast, sarcastic rant, or playful hot take.",
        "other_mixed_writing": "Hybrid piece or format not captured by a single category."
      }
    },
    "primary_tone": {
      "type": "choice",
      "instructions": "Classify the dominant emotional and stylistic tone of the writing.",
      "criteria": {
        "warm_and_heartfelt": "Sincere, kind, tender, or deeply appreciative.",
        "witty_and_playful": "Clever, humorous, teasing, or lighthearted.",
        "bold_and_authoritative": "Confident, decisive, commanding, and direct.",
        "poetic_and_reflective": "Lyrical, nostalgic, philosophical, or dreamy.",
        "urgent_and_dramatic": "High-stakes, intense, suspenseful, or passionate.",
        "sarcastic_or_edgy": "Dry irony, sharp critique, or cheeky bite.",
        "analytical_and_objective": "Calm, structured, logical, and evidence-driven.",
        "conversational_and_casual": "Relaxed, natural, like talking to a smart friend.",
        "raw_and_vulnerable": "Unfiltered honesty, emotional depth, or candid confession."
      }
    },
    "reading_level_feel": {
      "type": "choice",
      "instructions": "Judge the complexity and register of vocabulary and sentence structure.",
      "criteria": {
        "breezy_conversational": "Simple, punchy everyday language — effortless for anyone to read.",
        "crisp_mainstream_journalism": "Clean, engaging, magazine-level clarity and polish.",
        "polished_professional": "Articulate business or workplace register.",
        "literary_and_elevated": "Rich imagery, nuanced vocabulary, and poetic cadence.",
        "dense_academic_or_technical": "Specialized jargon or heavy multi-clause formal sentences."
      }
    },
    "intended_audience": {
      "type": "choice",
      "instructions": "Infer who this piece seems written for.",
      "criteria": {
        "close_friend_or_loved_one": "Intimate, personal message meant for one specific person.",
        "social_media_or_general_public": "Crafted to engage a broad online feed or everyday readers.",
        "hiring_manager_or_colleagues": "Work, career, academic, or professional audience.",
        "literary_or_story_readers": "Readers looking for craft, atmosphere, or storytelling.",
        "customers_or_investors": "Buyers, clients, or decision-makers evaluating an offer.",
        "private_self_reflection": "Written primarily to process personal thoughts."
      }
    },
    "ai_vs_human_vibe": {
      "type": "choice",
      "instructions": "Playfully judge how human versus AI-generated the writing style feels based strictly on rhythm, phrasing patterns, specificity, and voice.",
      "criteria": {
        "unmistakably_human": "Natural quirks, lived-in specifics, and authentic cadence no bot fakes easily.",
        "human_with_clean_polish": "Clearly human voice that was carefully edited for smoothness.",
        "suspiciously_ai_polished": "Smooth and tidy, with a few telltale symmetry patterns or safe buzzwords.",
        "pure_generic_bot_copy": "Heavy clichés ('delve', 'tapestry', 'in today's fast-paced world') and formulaic flow."
      }
    },
    "pacing_and_length_verdict": {
      "type": "choice",
      "instructions": "Evaluate whether the length and pacing fit the content cleanly.",
      "criteria": {
        "tight_and_punchy": "Ideal length — says everything needed and stops at the peak.",
        "balanced_and_comfortable": "Well-proportioned flow with breathing room.",
        "slightly_wordy_trim_20_percent": "Good ideas buried under a bit of extra padding or repetition.",
        "leaves_reader_wanting_more": "Intriguing start that feels slightly cut short or unfinished."
      }
    },
    "writer_archetype": {
      "type": "choice",
      "instructions": "Playfully assign a classic writer persona archetype based on this piece.",
      "criteria": {
        "the_midnight_poet": "Turns everyday feelings into lyrical lines worth underlining at 2 AM.",
        "the_sharp_essayist": "Crisp logic, clean structure, and insightful observations.",
        "the_natural_storyteller": "Draws readers right into scenes, characters, and momentum.",
        "the_persuasive_closer": "Punchy, high-conviction communicator who knows how to land a point.",
        "the_witty_observer": "Spots absurd details and delivers effortless humor.",
        "the_overthinking_perfectionist": "Carefully chosen words with clear signs of rewriting every sentence twice."
      }
    },
    "strongest_superpower": {
      "type": "choice",
      "instructions": "Highlight the single biggest craft strength visible in this writing.",
      "criteria": {
        "vivid_imagery": "Paints sharp mental pictures and sensory details.",
        "killer_humor_and_wit": "Clever timing, charm, or unexpected comedic turns.",
        "razor_sharp_clarity": "Makes complex or messy thoughts instantly easy to grasp.",
        "raw_emotional_honesty": "Sincere, unguarded human truth that connects immediately.",
        "effortless_rhythm_and_flow": "Musical sentence cadence that feels great to read aloud.",
        "memorable_punchlines": "High-impact phrasing and standout closing lines."
      }
    },
    "top_editorial_upgrade": {
      "type": "choice",
      "instructions": "Pick the single highest-impact editorial note an editor would give to level up this piece.",
      "criteria": {
        "sharpen_the_opening_hook": "Cut slow warm-up lines and start straight at the most gripping thought.",
        "cut_20_percent_fluff": "Tighten repetitive words and passive phrasing for instant punch.",
        "add_concrete_vivid_details": "Swap abstract claims for one specific scene, number, or sensory detail.",
        "vary_sentence_rhythm": "Mix short punchy lines with longer flowing sentences for better music.",
        "strengthen_the_ending_punch": "Land the final sentence with a sharper takeaway or lingering echo.",
        "publish_as_is_dont_touch_it": "Already dialed in — over-editing would only sand off the magic."
      }
    },
    "reader_retention_verdict": {
      "type": "choice",
      "instructions": "Predict how real readers would react when encountering this piece.",
      "criteria": {
        "instant_bookmark_and_share": "Memorable enough that readers save it or forward it to a friend.",
        "read_happily_to_the_end": "Engaging and clear — holds attention smoothly from first line to last.",
        "skimmed_halfway_through": "Decent core idea, but pacing or length invites skimming.",
        "needs_stronger_hook_to_hold": "Needs sharper opening energy to stop busy readers from scrolling past."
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
      mediaType: MediaType.text,
      rawJson: rawJson,
      timestamp: timestamp,
      questionTitleOverrides: const <String, String>{
        'clarity_and_readability': 'Clarity & Readability',
        'originality_and_voice': 'Originality & Voice',
        'hook_and_pacing': 'Hook & Pacing',
        'persuasiveness_and_punch': 'Persuasiveness & Punch',
        'ai_vs_human_vibe': 'AI vs Human Vibe',
        'pacing_and_length_verdict': 'Pacing & Length Verdict',
      },
      choiceLabelOverrides: const <String, String>{
        'creative_story_fiction': 'Creative Story / Fiction',
        'poetry_or_song_lyrics': 'Poetry or Song Lyrics',
        'personal_journal_reflection': 'Personal Journal / Reflection',
        'essay_or_opinion_article': 'Essay or Opinion Article',
        'social_post_or_caption': 'Social Post or Caption',
        'email_or_personal_message': 'Email or Personal Message',
        'professional_bio_or_cover_letter': 'Bio / Cover Letter / Intro',
        'marketing_pitch_or_copy': 'Marketing Pitch or Copy',
        'academic_or_technical_writing': 'Academic or Technical Writing',
        'humor_satire_or_rant': 'Humor, Satire, or Rant',
        'other_mixed_writing': 'Other / Mixed Writing',
        'warm_and_heartfelt': 'Warm & Heartfelt',
        'witty_and_playful': 'Witty & Playful',
        'bold_and_authoritative': 'Bold & Authoritative',
        'poetic_and_reflective': 'Poetic & Reflective',
        'urgent_and_dramatic': 'Urgent & Dramatic',
        'sarcastic_or_edgy': 'Sarcastic or Edgy',
        'analytical_and_objective': 'Analytical & Objective',
        'conversational_and_casual': 'Conversational & Casual',
        'raw_and_vulnerable': 'Raw & Vulnerable',
        'breezy_conversational': 'Breezy & Conversational',
        'crisp_mainstream_journalism': 'Crisp Mainstream Journalism',
        'literary_and_elevated': 'Literary & Elevated',
        'dense_academic_or_technical': 'Dense Academic / Technical',
        'close_friend_or_loved_one': 'Close Friend or Loved One',
        'social_media_or_general_public': 'Social Media / General Public',
        'hiring_manager_or_colleagues': 'Hiring Manager / Colleagues',
        'literary_or_story_readers': 'Literary / Story Readers',
        'customers_or_investors': 'Customers or Investors',
        'private_self_reflection': 'Private Self-Reflection',
        'suspiciously_ai_polished': 'Suspiciously AI-Polished',
        'tight_and_punchy': 'Tight & Punchy',
        'balanced_and_comfortable': 'Balanced & Comfortable',
        'slightly_wordy_trim_20_percent': 'Slightly Wordy (Trim ~20%)',
        'killer_humor_and_wit': 'Killer Humor & Wit',
        'razor_sharp_clarity': 'Razor-Sharp Clarity',
        'effortless_rhythm_and_flow': 'Effortless Rhythm & Flow',
        'cut_20_percent_fluff': 'Cut 20% Fluff & Filler',
        'publish_as_is_dont_touch_it': 'Publish As-Is (Don\'t Touch It)',
        'instant_bookmark_and_share': 'Instant Bookmark & Share',
      },
    );
  }
}
