import '../models/decision_template.dart';

class MarketTemplateItem {
  final String id;
  final String authorName;
  final String authorHandle;
  final String category;
  final String description;
  final int usesCount;
  final int likesCount;
  final List<String> tags;
  final DecisionTemplate template;

  const MarketTemplateItem({
    required this.id,
    required this.authorName,
    required this.authorHandle,
    required this.category,
    required this.description,
    required this.usesCount,
    required this.likesCount,
    required this.tags,
    required this.template,
  });

  String get savedTemplateId => 'market_$id';

  DecisionTemplate toSavedTemplate() {
    final now = DateTime.now();
    return template.copyWith(
      id: savedTemplateId,
      createdAt: now,
      updatedAt: now,
    );
  }
}

class MarketCatalog {
  MarketCatalog._();

  static const List<String> categories = <String>[
    'All',
    'Productivity',
    'Food & Dining',
    'Style & Photo',
    'Career',
    'Fitness',
    'Travel',
  ];

  static final List<MarketTemplateItem> sampleItems = <MarketTemplateItem>[
    MarketTemplateItem(
      id: 'startup_reality_check',
      authorName: 'Maya Lin',
      authorHandle: '@maya_builds',
      category: 'Productivity',
      description:
          'Pressure-test a side project or product idea across market pain and launch readiness.',
      usesCount: 1420,
      likesCount: 318,
      tags: const <String>['Startup', 'Multi-question', 'Strategy'],
      template: DecisionTemplate(
        id: 'market_startup_reality_check',
        name: 'Startup Idea Reality Check',
        mediaType: MediaType.text,
        questions: <DecisionQuestion>[
          DecisionQuestion(
            id: 'real_pain',
            title: 'Clear Problem Fit',
            prompt: 'Does this idea solve a frequent, concrete pain point?',
            questionType: QuestionType.trueFalse,
            options: DecisionTemplate.trueFalseOptions,
          ),
          DecisionQuestion(
            id: 'next_step',
            title: 'Best Next Move',
            prompt: 'What is the smartest next step for this idea?',
            questionType: QuestionType.multipleChoice,
            options: const <String>[
              'Build a weekend MVP',
              'Interview 5 target users first',
              'Narrow the niche',
              'Shelve for now',
            ],
          ),
          DecisionQuestion(
            id: 'viability_score',
            title: 'Viability Score',
            prompt: 'Rate how realistic it is to validate this in 2 weeks.',
            questionType: QuestionType.score,
            options: const <String>[
              'Low feasibility',
              'Moderate potential',
              'High-conviction bet',
            ],
          ),
        ],
      ),
    ),
    MarketTemplateItem(
      id: 'menu_decider',
      authorName: 'Omar Farooq',
      authorHandle: '@chef_omar',
      category: 'Food & Dining',
      description:
          'Snap a picture of a restaurant menu or food spread and get a quick pick for your cravings.',
      usesCount: 985,
      likesCount: 244,
      tags: const <String>['Photo', 'Dining', 'Quick Pick'],
      template: DecisionTemplate(
        id: 'market_menu_decider',
        name: 'Restaurant Menu Decider',
        prompt: 'Which dish or meal style from this photo is the best pick?',
        mediaType: MediaType.image,
        questionType: QuestionType.multipleChoice,
        options: const <String>[
          'House specialty / signature dish',
          'Light & healthy option',
          'Comfort food favorite',
          'Shareable starter + side',
        ],
        rubric: 'Match stated cravings, balance flavor, and pick standout items.',
      ),
    ),
    MarketTemplateItem(
      id: 'job_offer_weigh_in',
      authorName: 'Alex Rivera',
      authorHandle: '@alex_career',
      category: 'Career',
      description:
          'Compare compensation, growth, and work-life balance before replying to a job offer.',
      usesCount: 1860,
      likesCount: 412,
      tags: const <String>['Career', 'Negotiation', 'Big Decision'],
      template: DecisionTemplate(
        id: 'market_job_offer_weigh_in',
        name: 'Job Offer Weigh-In',
        prompt: 'What is the strongest move with this job offer?',
        mediaType: MediaType.text,
        questionType: QuestionType.multipleChoice,
        options: const <String>[
          'Accept the offer',
          'Negotiate comp or flexibility first',
          'Ask for more info & time',
          'Decline and keep interviewing',
        ],
        rubric:
            'Weigh long-term career trajectory, total compensation, team culture, and personal bandwidth.',
      ),
    ),
    MarketTemplateItem(
      id: 'portrait_polisher',
      authorName: 'Kira Sato',
      authorHandle: '@studio_k',
      category: 'Style & Photo',
      description:
          'Evaluate a profile photo, avatar, or thumbnail for first-impression clarity and lighting.',
      usesCount: 2150,
      likesCount: 509,
      tags: const <String>['Photo', 'Profile', 'Multi-question'],
      template: DecisionTemplate(
        id: 'market_portrait_polisher',
        name: 'Profile Photo Evaluator',
        mediaType: MediaType.image,
        questions: <DecisionQuestion>[
          DecisionQuestion(
            id: 'post_ready',
            title: 'Ready to Post',
            prompt: 'Is this photo strong enough to use as a main profile picture?',
            questionType: QuestionType.trueFalse,
            options: DecisionTemplate.trueFalseOptions,
          ),
          DecisionQuestion(
            id: 'lighting_clarity',
            title: 'Lighting & Sharpness',
            prompt: 'Rate the framing, lighting, and overall visual clarity.',
            questionType: QuestionType.score,
            options: const <String>[
              'Dim or cluttered',
              'Clean & usable',
              'Crisp studio feel',
            ],
          ),
        ],
      ),
    ),
    MarketTemplateItem(
      id: 'workout_selector',
      authorName: 'Lina Patel',
      authorHandle: '@coach_lina',
      category: 'Fitness',
      description:
          'Pick the right training intensity based on sleep, soreness, and how much time you have.',
      usesCount: 740,
      likesCount: 165,
      tags: const <String>['Wellness', 'Daily', 'Energy'],
      template: DecisionTemplate(
        id: 'market_workout_selector',
        name: 'Today\'s Workout Selector',
        prompt: 'Which workout intensity fits my recovery and schedule today?',
        mediaType: MediaType.text,
        questionType: QuestionType.multipleChoice,
        options: const <String>[
          'Strength session (40 min)',
          'Quick HIIT / cardio (20 min)',
          'Mobility walk & stretch',
          'Full rest day',
        ],
        rubric: 'Prioritize consistency while respecting soreness and sleep quality.',
      ),
    ),
    MarketTemplateItem(
      id: 'weekend_getaway',
      authorName: 'Sam Brooks',
      authorHandle: '@roam_with_sam',
      category: 'Travel',
      description:
          'Choose a quick escape style for a 2–3 day break based on budget and travel mood.',
      usesCount: 620,
      likesCount: 142,
      tags: const <String>['Travel', 'Weekend', 'Planning'],
      template: DecisionTemplate(
        id: 'market_weekend_getaway',
        name: 'Weekend Getaway Match',
        prompt: 'Which type of short trip will feel most recharging?',
        mediaType: MediaType.text,
        questionType: QuestionType.multipleChoice,
        options: const <String>[
          'Quiet mountain cabin',
          'Coastal beach town',
          'City food & culture tour',
          'Relaxing local staycation',
        ],
        rubric: 'Optimize for low travel stress, budget fit, and desired pace.',
      ),
    ),
  ];
}
