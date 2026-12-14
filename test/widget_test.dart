import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:score_this/models/ai_model_config.dart';
import 'package:score_this/models/decision_outcome.dart';
import 'package:score_this/models/decision_template.dart';
import 'package:score_this/repositories/decision_repository.dart';
import 'package:score_this/repositories/firebase_decision_repository.dart';
import 'package:score_this/repositories/local_decision_repository.dart';
import 'package:score_this/screens/compare_responses_screen.dart';
import 'package:score_this/screens/home_decide_screen.dart';
import 'package:score_this/screens/image_crop_screen.dart';
import 'package:score_this/screens/result_screen.dart';
import 'package:score_this/screens/run_decision_screen.dart';
import 'package:score_this/screens/template_builder_screen.dart';
import 'package:score_this/services/gemini_decisions_service.dart';
import 'package:score_this/services/image_input_service.dart';
import 'package:score_this/services/result_share_service.dart';
import 'package:score_this/services/template_json_codec.dart';
import 'package:score_this/widgets/media_mode_selector.dart';
import 'package:score_this/widgets/option_list_editor.dart';
import 'package:score_this/widgets/storage_settings_sheet.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  group('Models & Serialization', () {
    test('DecisionTemplate round-trips JSON and locks True/False to Yes/No', () {
      final template = DecisionTemplate(
        id: 't1',
        name: 'Daily Priority Check',
        prompt: 'Should I do this task right now?',
        mediaType: MediaType.text,
        questionType: QuestionType.trueFalse,
        options: const ['Custom A', 'Custom B'],
        rubric: 'High impact first',
      );

      expect(template.effectiveOptions, equals(['Yes', 'No']));

      final restored = DecisionTemplate.fromRawJson(template.toRawJson());
      expect(restored.id, equals('t1'));
      expect(restored.name, equals('Daily Priority Check'));
      expect(restored.mediaType, equals(MediaType.text));
      expect(restored.questionType, equals(QuestionType.trueFalse));
      expect(restored.effectiveOptions, equals(['Yes', 'No']));
      expect(restored.rubric, equals('High impact first'));
    });

    test('DecisionTemplate supports up to 100 options and rejects 101', () {
      final hundredOptions = List<String>.generate(100, (i) => 'Choice ${i + 1}');
      final validTemplate = DecisionTemplate(
        id: 't100',
        name: 'Large Choice List',
        prompt: 'Pick the best choice',
        mediaType: MediaType.text,
        questionType: QuestionType.multipleChoice,
        options: hundredOptions,
      );
      expect(validTemplate.isValid, isTrue);
      expect(validTemplate.effectiveOptions.length, equals(100));

      final overLimit = DecisionTemplate(
        id: 't101',
        name: 'Too Many Choices',
        prompt: 'Pick the best choice',
        mediaType: MediaType.text,
        questionType: QuestionType.multipleChoice,
        options: List<String>.generate(101, (i) => 'Choice ${i + 1}'),
      );
      expect(overLimit.isValid, isFalse);
    });

    test('Starter templates match pre-stored image & text library specification',
        () {
      final starters = DecisionRepository.buildStarterTemplates();
      expect(starters.length, equals(34));
      expect(
        starters.where((t) => t.mediaType == MediaType.image).length,
        equals(24),
      );
      expect(
        starters.where((t) => t.mediaType == MediaType.text).length,
        equals(10),
      );
      expect(
        starters.map((t) => t.id).toSet().length,
        equals(starters.length),
      );

      final faceTemplate = starters[0];
      expect(faceTemplate.id, equals('starter_face_analysis'));
      expect(faceTemplate.name, equals('Face Score & Analysis'));
      expect(faceTemplate.description, isNotNull);
      expect(faceTemplate.mediaType, equals(MediaType.image));
      expect(faceTemplate.isMultiQuestion, isTrue);
      expect(faceTemplate.isValid, isTrue);
      expect(faceTemplate.questions.length, equals(36));

      final byId = {for (final q in faceTemplate.questions) q.id: q};
      expect(byId['has_face']!.questionType, equals(QuestionType.trueFalse));
      expect(byId['age_bracket']!.questionType, equals(QuestionType.multipleChoice));
      expect(byId['age_bracket']!.effectiveOptions.length, equals(29));
      expect(byId['ethnicity']!.questionType, equals(QuestionType.multipleChoice));
      expect(byId['ethnicity']!.effectiveOptions.length, equals(78));
      expect(
        byId['ethnicity']!.optionCriteria?['West African'],
        contains('Nigerian, Ghanaian, Senegalese'),
      );
      expect(byId['beauty_score']!.questionType, equals(QuestionType.score));
      expect(byId['beauty_score']!.effectiveOptions.length, equals(5));
      expect(
        byId['pakistani_ethnolinguistic_group']!.effectiveOptions.length,
        equals(13),
      );
      expect(byId['neuroticism']!.questionType, equals(QuestionType.score));

      final duoTemplate = starters[1];
      expect(duoTemplate.id, equals('starter_duo_face_off'));
      expect(duoTemplate.name, equals('Duo Face-Off: Left vs Right'));
      expect(duoTemplate.description, isNotNull);
      expect(duoTemplate.description, contains('left-vs-right showdown'));
      expect(duoTemplate.mediaType, equals(MediaType.image));
      expect(duoTemplate.isMultiQuestion, isTrue);
      expect(duoTemplate.isValid, isTrue);
      expect(duoTemplate.questions.length, equals(29));

      final duoById = {for (final q in duoTemplate.questions) q.id: q};
      expect(
        duoById['two_faces_present']!.questionType,
        equals(QuestionType.trueFalse),
      );
      expect(
        duoById['faces_clearly_visible']!.questionType,
        equals(QuestionType.trueFalse),
      );
      expect(
        duoById['gender_composition']!.effectiveOptions.length,
        equals(6),
      );
      expect(
        duoById['perceived_orientation_vibe']!.effectiveOptions.length,
        equals(6),
      );
      expect(
        duoById['main_character_energy']!.optionCriteria?['Co-Leads'],
        contains('co-lead'),
      );
      expect(
        duoById['life_of_the_party']!.effectiveOptions.length,
        equals(5),
      );
      expect(
        duoById['cat_person_vs_dog_person']!.title,
        equals('Cat Person vs Dog Person'),
      );
      expect(
        duoById['cat_person_vs_dog_person']!.effectiveOptions.length,
        equals(6),
      );
      expect(
        duoById['cat_person_vs_dog_person']!
            .optionCriteria?['Left Cat Person / Right Dog Person'],
        contains('cat-person energy'),
      );

      final mealTemplate = starters[2];
      expect(mealTemplate.id, equals('starter_meal_critic'));
      expect(mealTemplate.name, equals('Plate Critic & Food Vibe'));
      expect(mealTemplate.description, isNotNull);
      expect(mealTemplate.description, contains('foodie verdict'));
      expect(mealTemplate.mediaType, equals(MediaType.image));
      expect(mealTemplate.isMultiQuestion, isTrue);
      expect(mealTemplate.isValid, isTrue);
      expect(mealTemplate.questions.length, equals(17));

      final mealById = {for (final q in mealTemplate.questions) q.id: q};
      expect(mealById['has_food']!.questionType, equals(QuestionType.trueFalse));
      expect(
        mealById['appetizing_appeal']!.questionType,
        equals(QuestionType.score),
      );
      expect(
        mealById['appetizing_appeal']!.effectiveOptions.length,
        equals(5),
      );
      expect(mealById['meal_category']!.effectiveOptions.length, equals(8));
      expect(mealById['cuisine_style']!.effectiveOptions.length, equals(8));
      expect(
        mealById['calorie_density_estimate']!.optionCriteria?['250–500 kcal'],
        contains('Light meal'),
      );
      expect(
        mealById['eaten_alone_or_with_company']!.effectiveOptions.length,
        equals(4),
      );

      final pizzaTemplate = starters[3];
      expect(pizzaTemplate.id, equals('starter_pizza_judge'));
      expect(pizzaTemplate.name, equals('Pizza Judge & Crust Verdict'));
      expect(pizzaTemplate.description, isNotNull);
      expect(pizzaTemplate.description, contains('whole pie on trial'));
      expect(pizzaTemplate.mediaType, equals(MediaType.image));
      expect(pizzaTemplate.isMultiQuestion, isTrue);
      expect(pizzaTemplate.isValid, isTrue);
      expect(pizzaTemplate.questions.length, equals(14));

      final pizzaById = {for (final q in pizzaTemplate.questions) q.id: q};
      expect(pizzaById['has_pizza']!.questionType, equals(QuestionType.trueFalse));
      expect(
        pizzaById['cheese_pull_and_melt_score']!.questionType,
        equals(QuestionType.score),
      );
      expect(
        pizzaById['cheese_pull_and_melt_score']!.effectiveOptions.length,
        equals(5),
      );
      expect(pizzaById['pizza_style']!.effectiveOptions.length, equals(7));
      expect(pizzaById['topping_profile']!.effectiveOptions.length, equals(8));
      expect(
        pizzaById['pineapple_controversy_detector']!
            .optionCriteria?['Pineapple-Free'],
        contains('pizza purists'),
      );
      expect(
        pizzaById['pizza_personality_vibe']!.effectiveOptions.length,
        equals(6),
      );

      final fitTemplate = starters[4];
      expect(fitTemplate.id, equals('starter_fit_check_studio'));
      expect(fitTemplate.name, equals('Fit Check & Drip Verdict'));
      expect(fitTemplate.description, isNotNull);
      expect(fitTemplate.description, contains('wardrobe breakdown'));
      expect(fitTemplate.mediaType, equals(MediaType.image));
      expect(fitTemplate.isMultiQuestion, isTrue);
      expect(fitTemplate.isValid, isTrue);
      expect(fitTemplate.questions.length, equals(14));

      final fitById = {for (final q in fitTemplate.questions) q.id: q};
      expect(
        fitById['has_person_outfit']!.questionType,
        equals(QuestionType.trueFalse),
      );
      expect(
        fitById['overall_style_score']!.questionType,
        equals(QuestionType.score),
      );
      expect(
        fitById['overall_style_score']!.effectiveOptions.length,
        equals(5),
      );
      expect(
        fitById['dressing_style_category']!.effectiveOptions.length,
        equals(8),
      );
      expect(
        fitById['occasion_readiness']!.effectiveOptions.length,
        equals(7),
      );
      expect(
        fitById['prep_time_estimate']!
            .optionCriteria?['Full Production (1 hr+)'],
        contains('steamed fabric'),
      );
      expect(
        fitById['wardrobe_personality']!.effectiveOptions.length,
        equals(6),
      );

      final sigTemplate = starters[5];
      expect(sigTemplate.id, equals('starter_signature_decoder'));
      expect(sigTemplate.name, equals('Signature Decoder & Autograph Vibe'));
      expect(sigTemplate.description, isNotNull);
      expect(sigTemplate.description, contains('decode its ink'));
      expect(sigTemplate.mediaType, equals(MediaType.image));
      expect(sigTemplate.isMultiQuestion, isTrue);
      expect(sigTemplate.isValid, isTrue);
      expect(sigTemplate.questions.length, equals(15));

      final sigById = {for (final q in sigTemplate.questions) q.id: q};
      expect(
        sigById['has_signature']!.questionType,
        equals(QuestionType.trueFalse),
      );
      expect(
        sigById['legibility_score']!.questionType,
        equals(QuestionType.score),
      );
      expect(sigById['legibility_score']!.effectiveOptions.length, equals(5));
      expect(sigById['slant_direction']!.effectiveOptions.length, equals(5));
      expect(
        sigById['signature_structure_type']!.effectiveOptions.length,
        equals(6),
      );
      expect(
        sigById['archetype_vibe']!.optionCriteria?['The CEO Executive'],
        contains('million-dollar deals'),
      );
      expect(
        sigById['forgery_difficulty_verdict']!
            .optionCriteria?['Fort Knox (Impossible)'],
        contains('impossible to fake'),
      );
      expect(
        sigById['signer_personality_impression']!.effectiveOptions.length,
        equals(5),
      );

      final coupleTemplate = starters[6];
      expect(coupleTemplate.id, equals('starter_couple_chemistry'));
      expect(coupleTemplate.name, equals('Couple Chemistry & Spark Check'));
      expect(coupleTemplate.description, isNotNull);
      expect(coupleTemplate.description, contains('read the spark'));
      expect(coupleTemplate.mediaType, equals(MediaType.image));
      expect(coupleTemplate.isMultiQuestion, isTrue);
      expect(coupleTemplate.isValid, isTrue);
      expect(coupleTemplate.questions.length, equals(13));

      final coupleById = {for (final q in coupleTemplate.questions) q.id: q};
      expect(
        coupleById['two_people_present']!.questionType,
        equals(QuestionType.trueFalse),
      );
      expect(
        coupleById['overall_chemistry_score']!.questionType,
        equals(QuestionType.score),
      );
      expect(
        coupleById['overall_chemistry_score']!.effectiveOptions.length,
        equals(5),
      );
      expect(
        coupleById['relationship_stage_vibe']!.effectiveOptions.length,
        equals(6),
      );
      expect(
        coupleById['couple_archetype']!
            .optionCriteria?['Golden Retriever & Black Cat'],
        contains('bright, bubbly'),
      );
      expect(
        coupleById['couple_archetype']!.effectiveOptions.length,
        equals(6),
      );
      expect(
        coupleById['cat_person_vs_dog_person']!.title,
        equals('Cat Person vs Dog Person'),
      );
      expect(
        coupleById['cat_person_vs_dog_person']!.effectiveOptions.length,
        equals(6),
      );
      expect(
        coupleById['cat_person_vs_dog_person']!
            .optionCriteria?['Left Dog Person / Right Cat Person'],
        contains('dog person'),
      );

      final dogTemplate = starters[7];
      expect(dogTemplate.id, equals('starter_dog_rater'));
      expect(dogTemplate.name, equals('Good Boy / Girl & Pup Verdict'));
      expect(dogTemplate.description, isNotNull);
      expect(dogTemplate.description, contains('14/10 pup report'));
      expect(dogTemplate.mediaType, equals(MediaType.image));
      expect(dogTemplate.isMultiQuestion, isTrue);
      expect(dogTemplate.isValid, isTrue);
      expect(dogTemplate.questions.length, equals(11));

      final dogById = {for (final q in dogTemplate.questions) q.id: q};
      expect(dogById['has_dog']!.questionType, equals(QuestionType.trueFalse));
      expect(
        dogById['good_boy_girl_score']!.questionType,
        equals(QuestionType.score),
      );
      expect(
        dogById['good_boy_girl_score']!.effectiveOptions.length,
        equals(5),
      );
      expect(
        dogById['breed_category_impression']!.effectiveOptions.length,
        equals(7),
      );
      expect(
        dogById['size_class']!.optionCriteria?['Tiny / Teacup (<5 kg)'],
        contains('handbag'),
      );
      expect(
        dogById['dog_job_title']!.effectiveOptions.length,
        equals(6),
      );
      expect(
        dogById['treat_motivation_verdict']!.effectiveOptions.length,
        equals(5),
      );

      final catTemplate = starters[8];
      expect(catTemplate.id, equals('starter_cat_overlord'));
      expect(catTemplate.name, equals('Cat Loaf & Feline Overlord Verdict'));
      expect(catTemplate.description, isNotNull);
      expect(catTemplate.description, contains('royal feline audit'));
      expect(catTemplate.mediaType, equals(MediaType.image));
      expect(catTemplate.isMultiQuestion, isTrue);
      expect(catTemplate.isValid, isTrue);
      expect(catTemplate.questions.length, equals(11));

      final catById = {for (final q in catTemplate.questions) q.id: q};
      expect(catById['has_cat']!.questionType, equals(QuestionType.trueFalse));
      expect(
        catById['judgment_and_attitude_score']!.questionType,
        equals(QuestionType.score),
      );
      expect(
        catById['judgment_and_attitude_score']!.effectiveOptions.length,
        equals(5),
      );
      expect(catById['cat_breed_type']!.effectiveOptions.length, equals(9));
      expect(catById['cat_coat_pattern']!.effectiveOptions.length, equals(8));
      expect(
        catById['cat_coat_pattern']!.optionCriteria?['Solid Black (Void)'],
        contains('void cat'),
      );
      expect(
        catById['human_servant_status']!.effectiveOptions.length,
        equals(4),
      );

      final maleGymTemplate = starters[9];
      expect(maleGymTemplate.id, equals('starter_male_gym_fitness'));
      expect(maleGymTemplate.name, equals('Gym Physique & Gains Check (Men)'));
      expect(maleGymTemplate.description, isNotNull);
      expect(maleGymTemplate.description, contains('leg-day verdict'));
      expect(maleGymTemplate.mediaType, equals(MediaType.image));
      expect(maleGymTemplate.isMultiQuestion, isTrue);
      expect(maleGymTemplate.isValid, isTrue);
      expect(maleGymTemplate.questions.length, equals(12));

      final maleGymById = {for (final q in maleGymTemplate.questions) q.id: q};
      expect(
        maleGymById['has_male_physique']!.questionType,
        equals(QuestionType.trueFalse),
      );
      expect(
        maleGymById['muscularity_and_mass_score']!.questionType,
        equals(QuestionType.score),
      );
      expect(
        maleGymById['estimated_body_fat_bracket']!
            .optionCriteria?['10–14% (Athletic)'],
        contains('Clear abs'),
      );
      expect(
        maleGymById['strongest_muscle_group']!.effectiveOptions.length,
        equals(8),
      );
      expect(
        maleGymById['gym_bro_persona']!.effectiveOptions.length,
        equals(6),
      );

      final femaleGymTemplate = starters[10];
      expect(femaleGymTemplate.id, equals('starter_female_gym_fitness'));
      expect(
        femaleGymTemplate.name,
        equals('Fitness Tone & Activewear Check (Women)'),
      );
      expect(femaleGymTemplate.description, isNotNull);
      expect(femaleGymTemplate.description, contains('gym-girl persona'));
      expect(femaleGymTemplate.mediaType, equals(MediaType.image));
      expect(femaleGymTemplate.isMultiQuestion, isTrue);
      expect(femaleGymTemplate.isValid, isTrue);
      expect(femaleGymTemplate.questions.length, equals(12));

      final femaleGymById = {
        for (final q in femaleGymTemplate.questions) q.id: q,
      };
      expect(
        femaleGymById['has_female_physique']!.questionType,
        equals(QuestionType.trueFalse),
      );
      expect(
        femaleGymById['athletic_tone_and_definition']!.questionType,
        equals(QuestionType.score),
      );
      expect(
        femaleGymById['estimated_body_fat_bracket']!
            .optionCriteria?['16–20% (Athletic)'],
        contains('11-line abs'),
      );
      expect(
        femaleGymById['workout_vibe_prediction']!.effectiveOptions.length,
        equals(6),
      );
      expect(
        femaleGymById['gym_girl_persona']!.effectiveOptions.length,
        equals(6),
      );

      final chaiTemplate = starters[11];
      expect(chaiTemplate.id, equals('starter_chai_sommelier'));
      expect(chaiTemplate.name, equals('Chai Critic & Tea Brew Verdict'));
      expect(chaiTemplate.description, isNotNull);
      expect(chaiTemplate.description, contains('kadak brew strength'));
      expect(chaiTemplate.mediaType, equals(MediaType.image));
      expect(chaiTemplate.isMultiQuestion, isTrue);
      expect(chaiTemplate.isValid, isTrue);
      expect(chaiTemplate.questions.length, equals(11));

      final chaiById = {for (final q in chaiTemplate.questions) q.id: q};
      expect(chaiById['has_tea']!.questionType, equals(QuestionType.trueFalse));
      expect(
        chaiById['brew_strength_and_color_score']!.questionType,
        equals(QuestionType.score),
      );
      expect(
        chaiById['tea_style']!.optionCriteria?['Doodh Patti / Karak Chai'],
        contains('caramel-brown'),
      );
      expect(chaiById['tea_style']!.effectiveOptions.length, equals(7));
      expect(
        chaiById['chai_personality_archetype']!.effectiveOptions.length,
        equals(5),
      );

      final coffeeTemplate = starters[12];
      expect(coffeeTemplate.id, equals('starter_coffee_barista_judge'));
      expect(coffeeTemplate.name, equals('Barista Judge & Coffee Vibe'));
      expect(coffeeTemplate.description, isNotNull);
      expect(coffeeTemplate.description, contains('barista microfoam craft'));
      expect(coffeeTemplate.mediaType, equals(MediaType.image));
      expect(coffeeTemplate.isMultiQuestion, isTrue);
      expect(coffeeTemplate.isValid, isTrue);
      expect(coffeeTemplate.questions.length, equals(10));

      final coffeeById = {for (final q in coffeeTemplate.questions) q.id: q};
      expect(
        coffeeById['has_coffee']!.questionType,
        equals(QuestionType.trueFalse),
      );
      expect(
        coffeeById['barista_craft_and_foam_score']!.questionType,
        equals(QuestionType.score),
      );
      expect(
        coffeeById['coffee_drink_type']!
            .optionCriteria?['Iced Latte or Cold Brew'],
        contains('over ice cubes'),
      );
      expect(
        coffeeById['coffee_drink_type']!.effectiveOptions.length,
        equals(7),
      );
      expect(
        coffeeById['barista_approval_verdict']!.effectiveOptions.length,
        equals(5),
      );

      final palmTemplate = starters[13];
      expect(palmTemplate.id, equals('starter_palm_reader'));
      expect(palmTemplate.name, equals('Palm Reader & Destiny Lines'));
      expect(palmTemplate.description, isNotNull);
      expect(palmTemplate.description, contains('palmistry reading'));
      expect(palmTemplate.mediaType, equals(MediaType.image));
      expect(palmTemplate.isMultiQuestion, isTrue);
      expect(palmTemplate.isValid, isTrue);
      expect(palmTemplate.questions.length, equals(14));

      final palmById = {for (final q in palmTemplate.questions) q.id: q};
      expect(
        palmById['has_open_palm']!.questionType,
        equals(QuestionType.trueFalse),
      );
      expect(
        palmById['line_depth_and_clarity_score']!.questionType,
        equals(QuestionType.score),
      );
      expect(
        palmById['elemental_hand_shape']!.effectiveOptions.length,
        equals(5),
      );
      expect(
        palmById['heart_line_style']!.optionCriteria?['Simian / Merged Crease'],
        contains('single horizontal crease'),
      );
      expect(
        palmById['palmistry_destiny_archetype']!
            .optionCriteria?['The Heart-on-Sleeve Romantic'],
        contains('Venus mount'),
      );
      expect(
        palmById['fortune_teller_playful_verdict']!.effectiveOptions.length,
        equals(5),
      );

      final momOrDadTemplate = starters[14];
      expect(momOrDadTemplate.id, equals('starter_mom_or_dad_lookalike'));
      expect(
        momOrDadTemplate.name,
        equals('Mom or Dad Lookalike? (Family Match)'),
      );
      expect(momOrDadTemplate.mediaType, equals(MediaType.image));
      expect(momOrDadTemplate.questions.length, equals(12));
      final momOrDadById = {
        for (final q in momOrDadTemplate.questions) q.id: q,
      };
      expect(
        momOrDadById['three_family_faces_present']!.questionType,
        equals(QuestionType.trueFalse),
      );
      expect(
        momOrDadById['father_resemblance_score']!.questionType,
        equals(QuestionType.score),
      );
      expect(
        momOrDadById['mother_resemblance_score']!.questionType,
        equals(QuestionType.score),
      );
      expect(
        momOrDadById['parent_positions']!
            .optionCriteria?['Father Left / Mother Right'],
        contains('father (male parent) is on the left'),
      );
      expect(
        momOrDadById['overall_resemblance_winner']!.effectiveOptions.length,
        equals(6),
      );

      final extraImageIds = <String>[
        'starter_desk_setup_roast',
        'starter_dating_profile_audit',
        'starter_car_bike_vibe',
        'starter_handwriting_decoder',
        'starter_haircut_glowup',
        'starter_sneaker_watch_flex',
        'starter_photo_composition_critic',
        'starter_home_chef_fridge',
        'starter_houseplant_doctor',
      ];
      final textIds = <String>[
        'starter_writing_analyzer',
        'starter_interview_self_intro',
        'starter_dm_tone_checker',
        'starter_resume_bio_grader',
        'starter_startup_pitch_judge',
        'starter_red_green_flag',
        'starter_excuse_apology_detector',
        'starter_work_message_polish',
        'starter_story_dream_rater',
        'starter_purchase_regret_predictor',
      ];

      final byTemplateId = {for (final t in starters) t.id: t};
      for (final id in extraImageIds) {
        final tpl = byTemplateId[id];
        expect(tpl, isNotNull, reason: 'Missing image starter $id');
        expect(tpl!.mediaType, equals(MediaType.image));
        expect(tpl.description, isNotNull);
        expect(tpl.isMultiQuestion, isTrue);
      }
      for (final id in textIds) {
        final tpl = byTemplateId[id];
        expect(tpl, isNotNull, reason: 'Missing text starter $id');
        expect(tpl!.mediaType, equals(MediaType.text));
        expect(tpl.description, isNotNull);
        expect(tpl.isMultiQuestion, isTrue);
      }

      final writingTpl = byTemplateId['starter_writing_analyzer']!;
      expect(writingTpl.name, equals('Writing X-Ray & Style Critic'));
      expect(writingTpl.questions.length, equals(19));
      final writingById = {for (final q in writingTpl.questions) q.id: q};
      expect(
        writingById['writing_genre_type']!.effectiveOptions.length,
        equals(11),
      );
      expect(
        writingById['ai_vs_human_vibe']!.optionCriteria?['Unmistakably Human'],
        contains('Natural quirks'),
      );

      for (final tpl in starters) {
        expect(tpl.isValid, isTrue, reason: 'Template ${tpl.id} must be valid');
        expect(
          tpl.description?.trim().isNotEmpty,
          isTrue,
          reason: 'Template ${tpl.id} must have a description',
        );
        for (final q in tpl.questions) {
          expect(
            q.isValid,
            isTrue,
            reason: 'Question ${tpl.id}/${q.id} must be valid',
          );
          final uniqueLower =
              q.effectiveOptions.map((o) => o.toLowerCase()).toSet();
          expect(
            uniqueLower.length,
            equals(q.effectiveOptions.length),
            reason: 'Question ${tpl.id}/${q.id} must have unique options',
          );
        }

        // Verify raw storage JSON round-trip and TemplateJsonCodec round-trip
        final restored = DecisionTemplate.fromRawJson(tpl.toRawJson());
        expect(restored.questions.length, equals(tpl.questions.length));
        expect(restored.description, equals(tpl.description));
        expect(restored.sampleImageAssets, equals(tpl.sampleImageAssets));
        expect(restored.isValid, isTrue);

        // Every bundled sample image path must exist on disk
        for (final assetPath in tpl.sampleImageAssets) {
          expect(
            File(assetPath).existsSync(),
            isTrue,
            reason: 'Missing bundled sample image asset: $assetPath',
          );
        }

        final exported = TemplateJsonCodec.encodeTemplate(tpl);
        final reparsed = TemplateJsonCodec.parseTemplates(exported).single;
        expect(reparsed.questions.length, equals(tpl.questions.length));
        expect(reparsed.description, equals(tpl.description));
        expect(reparsed.isValid, isTrue);
      }

      final templatesWithSampleImages =
          starters.where((t) => t.sampleImageAssets.isNotEmpty).toList();
      expect(templatesWithSampleImages.length, equals(13));

      expect(starters.every((t) => DecisionRepository.isStarterTemplateId(t.id)),
          isTrue);
    });

    test('DecisionOutcome sorts rankedOptions descending', () {
      final outcome = DecisionOutcome(
        id: 'o1',
        templateId: 't1',
        templateName: 'What to Eat / Do Next',
        prompt: 'Pick the best option for right now',
        mediaType: MediaType.text,
        questionType: QuestionType.multipleChoice,
        probabilities: const {
          'Cook': 0.25,
          'Order': 0.60,
          'Walk': 0.15,
        },
        winningChoice: 'Order',
        winningProbability: 0.60,
      );

      final ranked = outcome.rankedOptions;
      expect(ranked.map((e) => e.option).toList(), ['Order', 'Cook', 'Walk']);
      expect(ranked.first.percentage, equals(60));
    });
  });

  group('GeminiDecisionsService', () {
    test('throws clear error when GEMINI_API_KEY is missing', () async {
      final service = GeminiDecisionsService(apiKey: '');
      final template = DecisionTemplate(
        id: 'test_missing_key',
        name: 'Quick Check',
        prompt: 'Should I do this task right now?',
        mediaType: MediaType.text,
        questionType: QuestionType.trueFalse,
      );

      await expectLater(
        service.evaluate(template: template, textInput: 'Finish tax form'),
        throwsA(
          isA<GeminiDecisionException>()
              .having((e) => e.isMissingApiKey, 'isMissingApiKey', isTrue),
        ),
      );
    });

    test('sends noul payload and parses True/False calibrated probabilities',
        () async {
      Map<String, dynamic>? capturedBody;
      final mockClient = MockClient((request) async {
        expect(
          request.url.toString(),
          equals('https://generativelanguage.googleapis.com/v1beta/decisions'),
        );
        expect(request.headers['x-goog-api-key'], equals('test-key'));
        capturedBody = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode({
            'model': 'gemini-decision-1',
            'answers': {
              'decision': {
                'type': 'noul',
                'noul': 0.82,
                'confidence': 0.91,
              },
            },
          }),
          200,
        );
      });

      final service = GeminiDecisionsService(
        apiKey: 'test-key',
        httpClient: mockClient,
      );
      final template = DecisionTemplate(
        id: 'test_noul_text',
        name: 'Priority Check',
        prompt: 'Should I do this task right now?',
        mediaType: MediaType.text,
        questionType: QuestionType.trueFalse,
      );
      final outcome = await service.evaluate(
        template: template,
        textInput: 'Reply to urgent client email before lunch',
      );

      expect(capturedBody?['model'], equals('gemini-decision-1'));
      expect(
        (capturedBody?['questions'] as Map<String, dynamic>)['decision']
            ['type'],
        equals('noul'),
      );
      expect(outcome.winningChoice, equals('Yes'));
      expect(outcome.winningPercentage, equals(82));
      expect(outcome.probabilities['Yes'], closeTo(0.82, 0.001));
      expect(outcome.probabilities['No'], closeTo(0.18, 0.001));
      expect(outcome.confidence, closeTo(0.91, 0.001));
    });

    test('sends base64 JPEG + optional note for image choice template',
        () async {
      Map<String, dynamic>? capturedBody;
      final mockClient = MockClient((request) async {
        capturedBody = jsonDecode(request.body) as Map<String, dynamic>;
        final criteria = ((capturedBody!['questions']
            as Map<String, dynamic>)['decision']['criteria'] as Map<String, dynamic>);
        final keys = criteria.keys.toList();

        return http.Response(
          jsonEncode({
            'model': 'gemini-decision-1',
            'answers': {
              'decision': {
                'type': 'choice',
                'choice': keys[1],
                'probabilities': {
                  keys[0]: 0.20,
                  keys[1]: 0.65,
                  keys[2]: 0.15,
                },
                'confidence': 0.88,
              },
            },
          }),
          200,
        );
      });

      final service = GeminiDecisionsService(
        apiKey: 'test-key',
        httpClient: mockClient,
      );
      final photoTemplate = DecisionTemplate(
        id: 'test_photo_choice',
        name: 'Photo Choice Helper',
        prompt: 'Which option in this photo is the best fit?',
        mediaType: MediaType.image,
        questionType: QuestionType.multipleChoice,
        options: const <String>[
          'Option A (First / Left)',
          'Option B (Second / Middle)',
          'Option C (Third / Right)',
        ],
      );
      final fakeJpeg = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0]);

      final outcome = await service.evaluate(
        template: photoTemplate,
        imageBytes: fakeJpeg,
        textInput: 'Looking for comfortable sneakers',
      );

      final inputList = capturedBody?['input'] as List<dynamic>;
      expect(inputList.length, equals(2));
      expect((inputList[0] as Map<String, dynamic>)['type'], equals('image'));
      expect(
        (inputList[0] as Map<String, dynamic>)['mime_type'],
        equals('image/jpeg'),
      );
      expect(
        (inputList[0] as Map<String, dynamic>)['data'],
        equals(base64Encode(fakeJpeg)),
      );
      expect((inputList[1] as Map<String, dynamic>)['type'], equals('text'));

      expect(outcome.winningChoice, equals('Option B (Second / Middle)'));
      expect(outcome.winningPercentage, equals(65));
      expect(outcome.rankedOptions.length, equals(3));
    });
  });

  group('UI Widgets', () {
    testWidgets(
      'MediaModeSelector shows clean Text and Photo options without disabled clutter',
      (tester) async {
        MediaType current = MediaType.text;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: StatefulBuilder(
                builder: (context, setState) {
                  return MediaModeSelector(
                    selected: current,
                    onChanged: (next) => setState(() => current = next),
                  );
                },
              ),
            ),
          ),
        );

        expect(find.text('Text'), findsOneWidget);
        expect(find.text('Photo'), findsOneWidget);
        expect(find.text('Audio'), findsNothing);
        expect(find.text('Video'), findsNothing);
        expect(find.text('Not available'), findsNothing);

        // Tapping Photo switches selection
        await tester.tap(find.text('Photo'));
        await tester.pumpAndSettle();
        expect(current, equals(MediaType.image));

        // Tapping Text switches back
        await tester.tap(find.text('Text'));
        await tester.pumpAndSettle();
        expect(current, equals(MediaType.text));
      },
    );

    testWidgets(
      'RunDecisionScreen hides MediaModeSelector for image templates',
      (tester) async {
        final imageTemplate = DecisionRepository.buildStarterTemplates().first;
        expect(imageTemplate.mediaType, equals(MediaType.image));

        await tester.pumpWidget(
          MaterialApp(
            home: RunDecisionScreen(
              template: imageTemplate,
              repository: _InMemoryLocalDecisionRepository(),
              decisionsService: GeminiDecisionsService(apiKey: 'test-key'),
              imageInputService: ImageInputService(),
              initialTemplateHistory: const <DecisionOutcome>[],
              onOpenApiSettings: () async {},
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(MediaModeSelector), findsNothing);
      },
    );

    testWidgets('OptionListEditor shows locked Yes/No for True/False',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: OptionListEditor(
              initialOptions: const ['A', 'B'],
              lockedToTrueFalse: true,
              onChanged: (_) {},
            ),
          ),
        ),
      );

      expect(find.text('Yes'), findsOneWidget);
      expect(find.text('No'), findsOneWidget);
      expect(find.text('Add Option'), findsNothing);
    });

    testWidgets('ResultScreen highlights winning choice and ranked options',
        (tester) async {
      final outcome = DecisionOutcome(
        id: 'res_1',
        templateId: 'starter_what_next',
        templateName: 'What to Eat / Do Next',
        prompt: 'Pick the best option for right now',
        mediaType: MediaType.text,
        questionType: QuestionType.multipleChoice,
        probabilities: const {
          'Cook something quick': 0.58,
          'Order delivery': 0.27,
          'Take a short walk': 0.15,
        },
        winningChoice: 'Cook something quick',
        winningProbability: 0.58,
        confidence: 0.90,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: ResultScreen(outcome: outcome),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Top Choice'), findsOneWidget);
      expect(find.text('Cook something quick'), findsNWidgets(2));
      expect(find.text('58%'), findsNWidgets(2));
      expect(find.text('Order delivery'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Take a short walk'),
        150,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Take a short walk'), findsOneWidget);
      expect(find.text('Decide Again'), findsOneWidget);
      expect(find.text('Done'), findsOneWidget);
    });

    testWidgets(
      'TemplateBuilderScreen loads question fields when pasting JSON text',
      (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: TemplateBuilderScreen(),
          ),
        );

        await tester.tap(find.byKey(const Key('builder_more_menu')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Load JSON'));
        await tester.pumpAndSettle();

        expect(find.text('Load Questions from JSON'), findsOneWidget);
        expect(find.text('Load .json File'), findsOneWidget);

        // Tap Simple Example to populate valid JSON text and load into form
        await tester.tap(find.text('Simple Example'));
        await tester.pumpAndSettle();

        expect(find.text('Ready to load 1 template'), findsOneWidget);

        await tester.tap(find.text('Load into Form'));
        await tester.pumpAndSettle();

        expect(find.text('Quick Meal Pick'), findsOneWidget);

        // Scroll down to reveal question prompt & OptionListEditor in the 600px test viewport.
        await tester.scrollUntilVisible(
          find.text('Cook pasta at home'),
          250,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('Cook pasta at home'), findsOneWidget);
        expect(find.text('Order sushi'), findsOneWidget);
      },
    );
  });

  group('TemplateJsonCodec', () {
    test('parses single template JSON and round-trips via encodeTemplate', () {
      final parsed = TemplateJsonCodec.parseTemplates(
        TemplateJsonCodec.sampleSingleTemplateJson,
      );
      expect(parsed.length, equals(1));
      expect(parsed.first.name, equals('Quick Meal Pick'));
      expect(parsed.first.questionType, equals(QuestionType.multipleChoice));
      expect(parsed.first.effectiveOptions.length, equals(4));

      final encoded = TemplateJsonCodec.encodeTemplate(parsed.first);
      final reparsed = TemplateJsonCodec.parseTemplates(encoded);
      expect(reparsed.first.name, equals(parsed.first.name));
      expect(reparsed.first.prompt, equals(parsed.first.prompt));
      expect(
        reparsed.first.effectiveOptions,
        equals(parsed.first.effectiveOptions),
      );
    });

    test('parses Gemini Decisions API questions map into ONE multi-question template',
        () {
      const geminiJson = '''
      {
        "name": "Deploy & Dinner",
        "questions": {
          "should_deploy": {
            "type": "noul",
            "instructions": "Should we deploy this build tonight?"
          },
          "dinner_choice": {
            "type": "choice",
            "instructions": "Pick dinner",
            "criteria": {
              "tacos": "Street tacos",
              "ramen": "Hot ramen bowl"
            }
          }
        }
      }
      ''';

      final parsed = TemplateJsonCodec.parseTemplates(geminiJson);
      expect(parsed.length, equals(1));
      final tpl = parsed.first;
      expect(tpl.isMultiQuestion, isTrue);
      expect(tpl.questions.length, equals(2));
      expect(tpl.questions[0].title, equals('Should deploy'));
      expect(tpl.questions[0].questionType, equals(QuestionType.trueFalse));
      expect(tpl.questions[1].title, equals('Dinner choice'));
      expect(tpl.questions[1].questionType, equals(QuestionType.multipleChoice));
      expect(
        tpl.questions[1].effectiveOptions,
        equals(['Tacos', 'Ramen']),
      );
      expect(tpl.questions[1].optionCriteria?['Tacos'], equals('Street tacos'));
    });

    test('parses built-in portrait sample JSON into 1 template with 3 mixed questions',
        () {
      final parsed = TemplateJsonCodec.parseTemplates(
        TemplateJsonCodec.sampleGeminiDecisionsJson,
      );

      expect(parsed.length, equals(1));
      final tpl = parsed.first;
      expect(tpl.mediaType, equals(MediaType.image));
      expect(tpl.isMultiQuestion, isTrue);
      expect(tpl.questions.length, equals(3));

      // 1. has_face (noul -> True / False)
      expect(tpl.questions[0].id, equals('has_face'));
      expect(tpl.questions[0].title, equals('Has face'));
      expect(tpl.questions[0].questionType, equals(QuestionType.trueFalse));
      expect(tpl.questions[0].effectiveOptions, equals(['Yes', 'No']));

      // 2. expression (choice with criteria map)
      expect(tpl.questions[1].id, equals('expression'));
      expect(tpl.questions[1].title, equals('Expression'));
      expect(tpl.questions[1].questionType, equals(QuestionType.multipleChoice));
      expect(
        tpl.questions[1].effectiveOptions,
        equals(['Smiling', 'Neutral', 'Not applicable']),
      );
      expect(
        tpl.questions[1].optionCriteria?['Smiling'],
        contains('Mouth is clearly upturned'),
      );

      // 3. visibility_quality (score with criteria list)
      expect(tpl.questions[2].id, equals('visibility_quality'));
      expect(tpl.questions[2].title, equals('Visibility quality'));
      expect(tpl.questions[2].questionType, equals(QuestionType.score));
      expect(
        tpl.questions[2].effectiveOptions,
        equals(['Poor or occluded', 'Moderate clarity', 'Sharp and well-lit']),
      );

      // Round-trip multi-question encodeTemplate -> parseTemplates
      final encoded = TemplateJsonCodec.encodeTemplate(tpl);
      final reparsed = TemplateJsonCodec.parseTemplates(encoded).first;
      expect(reparsed.questions.length, equals(3));
      expect(reparsed.questions[2].questionType, equals(QuestionType.score));
    });

    test('GeminiDecisionsService evaluates 3 mixed questions in one single API call',
        () async {
      final tpl = TemplateJsonCodec.parseTemplates(
        TemplateJsonCodec.sampleGeminiDecisionsJson,
      ).first;

      Map<String, dynamic>? capturedBody;
      final mockClient = MockClient((request) async {
        capturedBody = jsonDecode(request.body) as Map<String, dynamic>;
        final questions = capturedBody!['questions'] as Map<String, dynamic>;
        final exprCriteria = (questions['expression']
            as Map<String, dynamic>)['criteria'] as Map<String, dynamic>;
        final exprKeys = exprCriteria.keys.toList();

        return http.Response(
          jsonEncode({
            'model': 'gemini-decision-1',
            'answers': {
              'has_face': {
                'type': 'noul',
                'noul': 0.96,
                'confidence': 0.98,
              },
              'expression': {
                'type': 'choice',
                'choice': exprKeys[0],
                'probabilities': {
                  exprKeys[0]: 0.85,
                  exprKeys[1]: 0.12,
                  exprKeys[2]: 0.03,
                },
                'confidence': 0.91,
              },
              'visibility_quality': {
                'type': 'score',
                'score': 2.82,
                'probabilities': {
                  '1': 0.04,
                  '2': 0.10,
                  '3': 0.86,
                },
                'confidence': 0.94,
              },
            },
          }),
          200,
        );
      });

      final service = GeminiDecisionsService(
        apiKey: 'test-key',
        httpClient: mockClient,
      );
      final outcome = await service.evaluate(
        template: tpl,
        imageBytes: Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0]),
      );

      expect(outcome.isMultiQuestion, isTrue);
      expect(outcome.questionOutcomes.length, equals(3));
      expect(outcome.questionOutcomes[0].winningChoice, equals('Yes'));
      expect(outcome.questionOutcomes[0].winningPercentage, equals(96));
      expect(outcome.questionOutcomes[1].winningChoice, equals('Smiling'));
      expect(outcome.questionOutcomes[1].winningPercentage, equals(85));
      expect(
        outcome.questionOutcomes[2].winningChoice,
        equals('Sharp and well-lit'),
      );
      expect(outcome.questionOutcomes[2].score, closeTo(2.82, 0.001));
    });

    test('rejects disabled v1 media types (audio/video) with clear message',
        () {
      const badJson = '''
      {
        "name": "Voice Note",
        "prompt": "Pick one",
        "mediaType": "audio",
        "questionType": "true_false"
      }
      ''';

      expect(
        () => TemplateJsonCodec.parseTemplates(badJson),
        throwsA(isA<TemplateJsonFormatException>()),
      );
    });
  });

  group('CompareResponsesScreen', () {
    test('computes deltas across 5 options sorted by Run B descending', () {
      final runA = DecisionOutcome(
        id: 'run_1',
        templateId: 'tpl_5opt',
        templateName: 'Weekend Plan',
        prompt: 'What should I do this weekend?',
        mediaType: MediaType.text,
        questionType: QuestionType.multipleChoice,
        probabilities: const {
          'Hike': 0.40,
          'Beach': 0.25,
          'Museum': 0.15,
          'Movie': 0.12,
          'Read': 0.08,
        },
        winningChoice: 'Hike',
        winningProbability: 0.40,
        timestamp: DateTime(2026, 12, 2, 10, 0),
      );

      final runB = DecisionOutcome(
        id: 'run_2',
        templateId: 'tpl_5opt',
        templateName: 'Weekend Plan',
        prompt: 'What should I do this weekend?',
        mediaType: MediaType.text,
        questionType: QuestionType.multipleChoice,
        probabilities: const {
          'Hike': 0.20,
          'Beach': 0.50,
          'Museum': 0.15,
          'Movie': 0.10,
          'Read': 0.05,
        },
        winningChoice: 'Beach',
        winningProbability: 0.50,
        timestamp: DateTime(2026, 12, 2, 11, 0),
      );

      final deltas = CompareResponsesScreen.computeOptionDeltas(runA, runB);
      expect(deltas.length, equals(5));
      expect(deltas.first.option, equals('Beach'));
      expect(deltas.first.deltaPercent, equals(25));
      expect(deltas[1].option, equals('Hike'));
      expect(deltas[1].deltaPercent, equals(-20));
      expect(deltas[2].option, equals('Museum'));
      expect(deltas[2].deltaPercent, equals(0));
    });

    testWidgets(
      'ResultScreen opens CompareResponsesScreen showing winner flip and deltas',
      (tester) async {
        final olderRun = DecisionOutcome(
          id: 'run_old',
          templateId: 'tpl_5opt',
          templateName: 'Weekend Plan',
          prompt: 'What should I do this weekend?',
          mediaType: MediaType.text,
          questionType: QuestionType.multipleChoice,
          inputSummary: 'Cloudy forecast',
          probabilities: const {
            'Hike': 0.45,
            'Beach': 0.20,
            'Museum': 0.15,
            'Movie': 0.12,
            'Read': 0.08,
          },
          winningChoice: 'Hike',
          winningProbability: 0.45,
          timestamp: DateTime(2026, 12, 2, 10, 0),
        );

        final latestRun = DecisionOutcome(
          id: 'run_new',
          templateId: 'tpl_5opt',
          templateName: 'Weekend Plan',
          prompt: 'What should I do this weekend?',
          mediaType: MediaType.text,
          questionType: QuestionType.multipleChoice,
          inputSummary: 'Sunny 28C forecast',
          probabilities: const {
            'Hike': 0.20,
            'Beach': 0.50,
            'Museum': 0.15,
            'Movie': 0.10,
            'Read': 0.05,
          },
          winningChoice: 'Beach',
          winningProbability: 0.50,
          timestamp: DateTime(2026, 12, 2, 11, 0),
        );

        await tester.pumpWidget(
          MaterialApp(
            home: ResultScreen(
              outcome: latestRun,
              templateHistory: [latestRun, olderRun],
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Compare'), findsOneWidget);
        expect(
          find.textContaining('Compare with previous responses'),
          findsOneWidget,
        );

        await tester.tap(find.text('Compare'));
        await tester.pumpAndSettle();

        expect(find.text('Compare Responses'), findsOneWidget);
        expect(find.text('Top Choice Changed'), findsOneWidget);
        expect(find.text('+30%'), findsOneWidget);
        expect(find.text('-25%'), findsOneWidget);
      },
    );
  });

  group('ImageTrimScreen', () {
    test('centeredAspectRect calculates accurate 1:1 crop inside 2:1 image', () {
      final rect = ImageTrimScreen.centeredAspectRect(
        imageAspect: 2.0,
        targetAspect: 1.0,
      );
      expect(rect.left, closeTo(0.25, 0.001));
      expect(rect.width, closeTo(0.50, 0.001));
      expect(rect.top, closeTo(0.0, 0.001));
      expect(rect.height, closeTo(1.0, 0.001));
    });

    testWidgets('crops a 200x100 image to 100x50 PNG and renders presets',
        (tester) async {
      late Uint8List pngBytes;
      await tester.runAsync(() async {
        // Create a solid 200x100 PNG image in memory.
        final recorder = ui.PictureRecorder();
        final canvas = Canvas(recorder);
        canvas.drawRect(
          const Rect.fromLTWH(0, 0, 200, 100),
          Paint()..color = const Color(0xFF2563EB),
        );
        final sourceImage = await recorder.endRecording().toImage(200, 100);
        pngBytes = (await sourceImage.toByteData(
          format: ui.ImageByteFormat.png,
        ))!
            .buffer
            .asUint8List();

        // Verify cropUiImage outputs exact 100x50 dimensions for a 50%x50% crop.
        final croppedBytes = await ImageTrimScreen.cropUiImage(
          sourceImage: sourceImage,
          normalizedCrop: const Rect.fromLTWH(0.25, 0.25, 0.5, 0.5),
        );
        sourceImage.dispose();

        final codec = await ui.instantiateImageCodec(croppedBytes);
        final frame = await codec.getNextFrame();
        expect(frame.image.width, equals(100));
        expect(frame.image.height, equals(50));
        frame.image.dispose();
      });

      // Verify ImageTrimScreen UI renders presets and Apply Trim flow.
      Uint8List? returnedBytes;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
                onPressed: () async {
                  returnedBytes = await Navigator.push<Uint8List>(
                    context,
                    MaterialPageRoute<Uint8List>(
                      builder: (_) => ImageTrimScreen(
                        imageBytes: pngBytes,
                        fileName: 'test.png',
                      ),
                    ),
                  );
                },
                child: const Text('Open Trim'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Trim'));
      await tester.pump();
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pumpAndSettle();

      expect(find.text('Trim Image'), findsOneWidget);
      expect(find.text('200 × 100 px'), findsOneWidget);
      expect(find.text('1:1'), findsOneWidget);
      expect(find.text('Use Full Image'), findsOneWidget);

      // Select 1:1 preset -> updates live pixel readout to 100 × 100 px
      await tester.tap(find.text('1:1'));
      await tester.pumpAndSettle();
      expect(find.text('100 × 100 px'), findsOneWidget);
      expect(find.text('Apply Trim'), findsOneWidget);

      // Tap Apply Trim and allow real engine raster encoding to finish
      await tester.tap(find.text('Apply Trim'));
      await tester.pump();
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await tester.pumpAndSettle();
      expect(returnedBytes, isNotNull);
      expect(returnedBytes!.isNotEmpty, isTrue);
    });
  });

  group('Custom User API Key', () {
    test('GeminiDecisionsService uses user-supplied key from apiKeyProvider',
        () async {
      String? userKey = 'user-custom-key-123';
      String? sentHeaderKey;

      final mockClient = MockClient((request) async {
        sentHeaderKey = request.headers['x-goog-api-key'];
        return http.Response(
          jsonEncode({
            'model': 'gemini-decision-1',
            'answers': {
              'decision': {
                'type': 'noul',
                'noul': 0.75,
                'confidence': 0.90,
              },
            },
          }),
          200,
        );
      });

      final service = GeminiDecisionsService(
        apiKeyProvider: () => userKey,
        httpClient: mockClient,
      );
      expect(service.hasApiKey, isTrue);

      final template = DecisionTemplate(
        id: 'test_custom_key',
        name: 'Custom Key Check',
        prompt: 'Should I proceed?',
        mediaType: MediaType.text,
        questionType: QuestionType.trueFalse,
      );
      await service.evaluate(template: template, textInput: 'Test prompt');
      expect(sentHeaderKey, equals('user-custom-key-123'));

      // Updating user key dynamically applies to subsequent requests
      userKey = 'user-updated-key-456';
      await service.evaluate(template: template, textInput: 'Test prompt 2');
      expect(sentHeaderKey, equals('user-updated-key-456'));
    });

    testWidgets('StorageSettingsSheet allows saving and removing custom API key',
        (tester) async {
      String? storedKey;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StorageSettingsSheet(
              currentMode: StorageMode.local,
              firebaseStatus: const FirebaseStatus(isConfigured: false),
              initialCustomApiKey: storedKey,
              hasEnvApiKey: false,
              onSwitchMode: (_) async => null,
              onSaveApiKey: (key) async {
                storedKey = key;
              },
            ),
          ),
        ),
      );

      expect(find.text('Gemini API Key'), findsOneWidget);
      expect(find.text('Key Required'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'AIzaTestUserKey999');
      await tester.tap(find.text('Save Key'));
      await tester.pumpAndSettle();

      expect(storedKey, equals('AIzaTestUserKey999'));
      expect(find.text('Custom Key'), findsOneWidget);
      expect(find.text('API key saved locally on this device.'), findsOneWidget);

      await tester.tap(find.text('Remove'));
      await tester.pumpAndSettle();

      expect(storedKey, isNull);
      expect(find.text('Key Required'), findsOneWidget);
    });
  });

  group('Delete Recent Decisions', () {
    test('LocalDecisionRepository deletes individual outcomes and clears all',
        () async {
      final tempDir = await Directory.systemTemp.createTemp('hmd_hive_test_');
      try {
        Hive.init(tempDir.path);
        final repo = LocalDecisionRepository();
        await repo.init();

        final outcomeA = DecisionOutcome(
          id: 'out_a',
          templateId: 'starter_what_next',
          templateName: 'What to Eat / Do Next',
          prompt: 'Pick one',
          mediaType: MediaType.text,
          questionType: QuestionType.multipleChoice,
          probabilities: const {'Cook': 0.7, 'Order': 0.3},
          winningChoice: 'Cook',
          winningProbability: 0.7,
          timestamp: DateTime(2026, 12, 2, 10, 0),
        );
        final outcomeB = DecisionOutcome(
          id: 'out_b',
          templateId: 'starter_daily_priority',
          templateName: 'Daily Priority Check',
          prompt: 'Should I do this now?',
          mediaType: MediaType.text,
          questionType: QuestionType.trueFalse,
          probabilities: const {'Yes': 0.8, 'No': 0.2},
          winningChoice: 'Yes',
          winningProbability: 0.8,
          timestamp: DateTime(2026, 12, 2, 11, 0),
        );

        await repo.saveOutcome(outcomeA);
        await repo.saveOutcome(outcomeB);
        expect((await repo.getHistory()).map((o) => o.id).toList(),
            equals(['out_b', 'out_a']));

        await repo.deleteOutcome('out_b');
        expect((await repo.getHistory()).map((o) => o.id).toList(),
            equals(['out_a']));

        await repo.clearHistory();
        expect(await repo.getHistory(), isEmpty);

        await Hive.close();
      } finally {
        if (tempDir.existsSync()) {
          tempDir.deleteSync(recursive: true);
        }
      }
    });

    testWidgets(
      'HomeDecideScreen deletes a single recent decision with Undo and clears all',
      (tester) async {
        final fakeRepo = _InMemoryLocalDecisionRepository(
          initialHistory: [
            DecisionOutcome(
              id: 'hist_1',
              templateId: 'starter_what_next',
              templateName: 'What to Eat / Do Next',
              prompt: 'Pick one',
              mediaType: MediaType.text,
              questionType: QuestionType.multipleChoice,
              probabilities: const {'Order sushi': 0.72, 'Cook pasta': 0.28},
              winningChoice: 'Order sushi',
              winningProbability: 0.72,
              timestamp: DateTime(2026, 12, 2, 12, 0),
            ),
            DecisionOutcome(
              id: 'hist_2',
              templateId: 'starter_daily_priority',
              templateName: 'Daily Priority Check',
              prompt: 'Should I do this task right now?',
              mediaType: MediaType.text,
              questionType: QuestionType.trueFalse,
              probabilities: const {'Yes': 0.84, 'No': 0.16},
              winningChoice: 'Yes',
              winningProbability: 0.84,
              timestamp: DateTime(2026, 12, 2, 11, 0),
            ),
          ],
        );

        await tester.pumpWidget(
          MaterialApp(
            home: HomeDecideScreen(
              localRepository: fakeRepo,
              firebaseRepository: FirebaseDecisionRepository(),
              initialStorageMode: StorageMode.local,
              decisionsService: GeminiDecisionsService(apiKey: 'test-key'),
              imageInputService: ImageInputService(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Switch to Recent footer tab
        await tester.tap(find.text('Recent'));
        await tester.pumpAndSettle();

        expect(find.text('Recent Decisions'), findsOneWidget);
        expect(find.text('Clear All'), findsOneWidget);
        expect(find.text('Order sushi'), findsOneWidget);
        expect(find.text('Yes'), findsOneWidget);

        // Delete the first recent decision ("Order sushi")
        final deleteButtons = find.byTooltip('Delete decision');
        expect(deleteButtons, findsNWidgets(2));
        await tester.tap(deleteButtons.first);
        await tester.pumpAndSettle();

        expect(find.text('Delete Decision?'), findsOneWidget);
        await tester.tap(find.text('Delete'));
        await tester.pumpAndSettle();

        expect(find.text('Order sushi'), findsNothing);
        expect(find.text('Deleted recent decision.'), findsOneWidget);
        expect(find.text('Undo'), findsOneWidget);
        expect((await fakeRepo.getHistory()).length, equals(1));

        // Tap Undo to restore the deleted decision
        await tester.tap(find.text('Undo'));
        await tester.pumpAndSettle();

        expect(find.text('Order sushi'), findsOneWidget);
        expect((await fakeRepo.getHistory()).length, equals(2));

        // Clear all recent decisions
        await tester.tap(find.text('Clear All'));
        await tester.pumpAndSettle();

        expect(find.text('Clear Recent Decisions?'), findsOneWidget);
        await tester.tap(find.widgetWithText(FilledButton, 'Clear All'));
        await tester.pumpAndSettle();

        expect(find.text('No recent decisions yet'), findsOneWidget);
        expect(find.text('Order sushi'), findsNothing);
        expect(await fakeRepo.getHistory(), isEmpty);
      },
    );

    testWidgets(
      'HomeDecideScreen deletes recent decision when deleted from ResultScreen',
      (tester) async {
        final fakeRepo = _InMemoryLocalDecisionRepository(
          initialHistory: [
            DecisionOutcome(
              id: 'hist_res_1',
              templateId: 'starter_what_next',
              templateName: 'What to Eat / Do Next',
              prompt: 'Pick one',
              mediaType: MediaType.text,
              questionType: QuestionType.multipleChoice,
              probabilities: const {'Take a walk': 0.68, 'Rest': 0.32},
              winningChoice: 'Take a walk',
              winningProbability: 0.68,
              timestamp: DateTime(2026, 12, 2, 12, 0),
            ),
          ],
        );

        await tester.pumpWidget(
          MaterialApp(
            home: HomeDecideScreen(
              localRepository: fakeRepo,
              firebaseRepository: FirebaseDecisionRepository(),
              initialStorageMode: StorageMode.local,
              decisionsService: GeminiDecisionsService(apiKey: 'test-key'),
              imageInputService: ImageInputService(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Switch to Recent footer tab and open ResultScreen from the tile
        await tester.tap(find.text('Recent'));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Take a walk'));
        await tester.pumpAndSettle();

        expect(find.text('Decision Result'), findsOneWidget);
        await tester.tap(find.byTooltip('Delete decision'));
        await tester.pumpAndSettle();

        expect(find.text('Delete Decision?'), findsOneWidget);
        await tester.tap(find.text('Delete'));
        await tester.pumpAndSettle();

        expect(find.text('No recent decisions yet'), findsOneWidget);
        expect(find.text('Take a walk'), findsNothing);
        expect(await fakeRepo.getHistory(), isEmpty);
      },
    );
  });

  group('Recent Decision Images', () {
    final validPngBytes = Uint8List.fromList(const <int>[
      0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A,
      0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52,
      0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
      0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4,
      0x89, 0x00, 0x00, 0x00, 0x0A, 0x49, 0x44, 0x41,
      0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
      0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00,
      0x00, 0x00, 0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE,
      0x42, 0x60, 0x82,
    ]);

    test('DecisionOutcome persists and restores imageBase64 across JSON & Hive',
        () async {
      final encoded = base64Encode(validPngBytes);
      final outcome = DecisionOutcome(
        id: 'img_1',
        templateId: 'starter_photo_choice',
        templateName: 'Photo Choice Helper',
        prompt: 'Which option in this photo is the best fit?',
        mediaType: MediaType.image,
        questionType: QuestionType.multipleChoice,
        probabilities: const {'Option A': 0.8, 'Option B': 0.2},
        winningChoice: 'Option A',
        winningProbability: 0.8,
        inputSummary: 'Photo attached',
        imageBase64: encoded,
      );

      final restored = DecisionOutcome.fromRawJson(outcome.toRawJson());
      expect(restored.hasImage, isTrue);
      expect(restored.imageBase64, equals(encoded));
      expect(restored.imageBytes, equals(validPngBytes));

      final tempDir =
          await Directory.systemTemp.createTemp('hmd_hive_img_test_');
      try {
        Hive.init(tempDir.path);
        final repo = LocalDecisionRepository();
        await repo.init();
        await repo.saveOutcome(outcome);
        final loaded = await repo.getHistory();
        expect(loaded.length, equals(1));
        expect(loaded.first.hasImage, isTrue);
        expect(loaded.first.imageBytes, equals(validPngBytes));
        await Hive.close();
      } finally {
        if (tempDir.existsSync()) {
          tempDir.deleteSync(recursive: true);
        }
      }
    });

    test('GeminiDecisionsService attaches imageBase64 to image decision outcomes',
        () async {
      final mockClient = MockClient((request) async {
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        final criteria = ((body['questions']
            as Map<String, dynamic>)['decision']['criteria'] as Map<String, dynamic>);
        final keys = criteria.keys.toList();
        return http.Response(
          jsonEncode({
            'model': 'gemini-decision-1',
            'answers': {
              'decision': {
                'type': 'choice',
                'choice': keys[0],
                'probabilities': {
                  keys[0]: 0.70,
                  keys[1]: 0.20,
                  keys[2]: 0.10,
                },
                'confidence': 0.90,
              },
            },
          }),
          200,
        );
      });

      final service = GeminiDecisionsService(
        apiKey: 'test-key',
        httpClient: mockClient,
      );
      final photoTemplate = DecisionTemplate(
        id: 'test_photo_attach',
        name: 'Photo Choice Helper',
        prompt: 'Which option in this photo is the best fit?',
        mediaType: MediaType.image,
        questionType: QuestionType.multipleChoice,
        options: const <String>[
          'Option A (First / Left)',
          'Option B (Second / Middle)',
          'Option C (Third / Right)',
        ],
      );
      final outcome = await service.evaluate(
        template: photoTemplate,
        imageBytes: validPngBytes,
      );

      expect(outcome.hasImage, isTrue);
      expect(outcome.imageBytes, equals(validPngBytes));
    });

    testWidgets(
      'HomeDecideScreen displays thumbnail for image decision and shows saved image on ResultScreen',
      (tester) async {
        final fakeRepo = _InMemoryLocalDecisionRepository(
          initialHistory: [
            DecisionOutcome(
              id: 'img_hist_1',
              templateId: 'starter_photo_choice',
              templateName: 'Photo Choice Helper',
              prompt: 'Which option in this photo is the best fit?',
              mediaType: MediaType.image,
              questionType: QuestionType.multipleChoice,
              probabilities: const {
                'Option A (First / Left)': 0.78,
                'Option B (Second / Middle)': 0.22,
              },
              winningChoice: 'Option A (First / Left)',
              winningProbability: 0.78,
              inputSummary: 'Photo attached',
              imageBase64: base64Encode(validPngBytes),
              timestamp: DateTime(2026, 12, 2, 12, 30),
            ),
          ],
        );

        await tester.pumpWidget(
          MaterialApp(
            home: HomeDecideScreen(
              localRepository: fakeRepo,
              firebaseRepository: FirebaseDecisionRepository(),
              initialStorageMode: StorageMode.local,
              decisionsService: GeminiDecisionsService(apiKey: 'test-key'),
              imageInputService: ImageInputService(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Switch to Recent footer tab
        await tester.tap(find.text('Recent'));
        await tester.pumpAndSettle();

        // Thumbnail image is visible in Recent Decisions
        expect(find.byType(Image), findsOneWidget);

        // Tapping the recent decision opens ResultScreen with the saved image visible
        await tester.tap(find.text('Option A (First / Left)'));
        await tester.pumpAndSettle();

        expect(find.text('Decision Result'), findsOneWidget);
        expect(find.byType(Image), findsOneWidget);
        expect(find.text('Tap to view'), findsOneWidget);

        // Tapping the image opens full-screen InteractiveViewer dialog
        await tester.drag(find.byType(ListView).first, const Offset(0, -140));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Tap to view'));
        await tester.pumpAndSettle();

        expect(find.byType(InteractiveViewer), findsOneWidget);
        await tester.tap(find.byTooltip('Close image'));
        await tester.pumpAndSettle();
        expect(find.byType(InteractiveViewer), findsNothing);
      },
    );
  });

  group('Individual Question Pop-up, Edit & Delete', () {
    testWidgets(
      'Clicking a multi-question item opens full text & all options, and supports individual edit & delete',
      (tester) async {
        final importedTemplate = TemplateJsonCodec.parseTemplates('''
        {
          "name": "Portrait QA Suite",
          "mediaType": "image",
          "questions": {
            "has_face": {
              "type": "noul",
              "instructions": "Does the input image contain a clearly visible human face looking toward the camera?"
            },
            "expression": {
              "type": "choice",
              "instructions": "Carefully inspect the entire face and choose the closest expression from all five categories below, taking eye crinkles and mouth shape into account.",
              "criteria": {
                "smiling": "Mouth is clearly upturned into a warm smile.",
                "neutral": "Expression is calm or unsmiling.",
                "surprised": "Eyebrows raised and eyes widened.",
                "focused": "Brows slightly knitted in concentration.",
                "not_applicable": "No human face is visible."
              }
            },
            "visibility_quality": {
              "type": "score",
              "instructions": "Rate how clearly the face is lit, unoccluded, and in focus.",
              "criteria": [
                "Poor or occluded",
                "Moderate clarity",
                "Sharp and well-lit"
              ]
            }
          }
        }
        ''').first;

        final fakeRepo = _InMemoryLocalDecisionRepository(
          initialTemplates: [importedTemplate],
        );

        await tester.pumpWidget(
          MaterialApp(
            home: HomeDecideScreen(
              localRepository: fakeRepo,
              firebaseRepository: FirebaseDecisionRepository(),
              initialStorageMode: StorageMode.local,
              decisionsService: GeminiDecisionsService(apiKey: 'test-key'),
              imageInputService: ImageInputService(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Open the multi-question template from the Templates tab
        expect(find.text('Portrait QA Suite'), findsOneWidget);
        await tester.tap(find.text('Portrait QA Suite'));
        await tester.pumpAndSettle();

        // Scroll down past the input-first photo zone to the questions summary
        await tester.scrollUntilVisible(
          find.text('Portrait QA Suite (3 questions)'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('Portrait QA Suite (3 questions)'), findsOneWidget);

        // Tap the second question ("Expression") to open the detail pop-up
        await tester.scrollUntilVisible(
          find.text('Expression'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.ensureVisible(find.text('Expression'));
        await tester.pumpAndSettle();
        expect(find.text('+2 more'), findsOneWidget);

        await tester.tap(find.text('Expression'));
        await tester.pumpAndSettle();

        // Full question text, all 5 options, and option criteria are visible in the pop-up
        expect(find.text('Q2'), findsOneWidget);
        expect(
          find.text(
            'Carefully inspect the entire face and choose the closest expression from all five categories below, taking eye crinkles and mouth shape into account.',
          ),
          findsWidgets,
        );
        expect(find.text('Mouth is clearly upturned into a warm smile.'),
            findsOneWidget);
        expect(find.text('Focused'), findsOneWidget);
        expect(find.text('Not applicable'), findsOneWidget);
        expect(find.text('No human face is visible.'), findsOneWidget);

        // Edit just this individual question inside the pop-up
        await tester.tap(find.widgetWithText(FilledButton, 'Edit'));
        await tester.pumpAndSettle();

        expect(find.text('Edit Q2'), findsOneWidget);

        // Update the question title field (first TextFormField in dialog)
        final dialogFields = find.descendant(
          of: find.byType(Dialog),
          matching: find.byType(TextFormField),
        );
        await tester.enterText(dialogFields.first, 'Facial Expression');
        await tester.tap(find.widgetWithText(FilledButton, 'Save'));
        await tester.pumpAndSettle();

        expect(find.text('Facial Expression'), findsOneWidget);
        final afterEdit = (await fakeRepo.getTemplates()).first;
        expect(afterEdit.questions.length, equals(3));
        expect(afterEdit.questions[1].title, equals('Facial Expression'));
        expect(afterEdit.questions[0].title, equals('Has face'));
        expect(afterEdit.questions[2].title, equals('Visibility quality'));

        // Open Q3 ("Visibility quality") and delete just that question
        await tester.drag(find.byType(ListView).first, const Offset(0, -200));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Visibility quality'));
        await tester.pumpAndSettle();

        expect(find.text('Q3'), findsOneWidget);
        expect(find.text('Sharp and well-lit'), findsWidgets);

        await tester.tap(find.widgetWithText(TextButton, 'Delete'));
        await tester.pumpAndSettle();

        expect(find.text('Delete Question?'), findsOneWidget);
        await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
        await tester.pumpAndSettle();

        expect(find.text('Portrait QA Suite (2 questions)'), findsOneWidget);
        expect(find.text('Visibility quality'), findsNothing);
        expect((await fakeRepo.getTemplates()).first.questions.length, equals(2));

        // Undo restores the deleted question
        await tester.tap(find.text('Undo'));
        await tester.pumpAndSettle();

        expect(find.text('Portrait QA Suite (3 questions)'), findsOneWidget);
        expect(find.text('Visibility quality'), findsOneWidget);
        expect((await fakeRepo.getTemplates()).first.questions.length, equals(3));
      },
    );
  });

  group('Footer Navigation & Market (v0.2)', () {
    testWidgets(
      'Footer shows Templates, Recent, and Market tabs and allows saving a Market template',
      (tester) async {
        final fakeRepo = _InMemoryLocalDecisionRepository();

        await tester.pumpWidget(
          MaterialApp(
            home: HomeDecideScreen(
              localRepository: fakeRepo,
              firebaseRepository: FirebaseDecisionRepository(),
              initialStorageMode: StorageMode.local,
              decisionsService: GeminiDecisionsService(apiKey: 'test-key'),
              imageInputService: ImageInputService(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Footer destinations are visible
        final navBar = find.byType(NavigationBar);
        expect(navBar, findsOneWidget);
        expect(
          find.descendant(of: navBar, matching: find.text('Templates')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: navBar, matching: find.text('Recent')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: navBar, matching: find.text('Market')),
          findsOneWidget,
        );

        // Starter templates and Quick Start card are shown on Templates tab
        expect(find.text('Try your first decision'), findsOneWidget);
        expect(find.text('Face Score & Analysis'), findsOneWidget);
        expect(find.text('Photo • 36 questions'), findsOneWidget);

        // Switch to Recent tab (empty state)
        await tester.tap(
          find.descendant(of: navBar, matching: find.text('Recent')),
        );
        await tester.pumpAndSettle();
        expect(find.text('No recent decisions yet'), findsOneWidget);

        // Switch to Market tab (dummy community templates)
        await tester.tap(
          find.descendant(of: navBar, matching: find.text('Market')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Template Market'), findsOneWidget);
        expect(find.text('Startup Idea Reality Check'), findsOneWidget);
        expect(find.text('@maya_builds'), findsOneWidget);

        // Save first Market template into Templates library
        final initialCount = (await fakeRepo.getTemplates()).length;
        await tester.tap(find.text('Save').first);
        await tester.pumpAndSettle();

        expect((await fakeRepo.getTemplates()).length, equals(initialCount + 1));
        expect(find.text('Saved'), findsOneWidget);
      },
    );
  });

  group('Social Media Sharing (v0.2)', () {
    final sampleOutcome = DecisionOutcome(
      id: 'share_1',
      templateId: 'starter_what_next',
      templateName: 'What to Eat / Do Next',
      prompt: 'Pick the best option for right now',
      mediaType: MediaType.text,
      questionType: QuestionType.multipleChoice,
      probabilities: const {
        'Cook something quick': 0.62,
        'Order delivery': 0.25,
        'Take a short walk': 0.13,
      },
      winningChoice: 'Cook something quick',
      winningProbability: 0.62,
      timestamp: DateTime(2026, 12, 4, 10, 0),
    );

    test('ResultShareService formats summary and builds social platform URIs',
        () {
      const service = ResultShareService();
      final text = service.formatShareText(sampleOutcome);

      expect(text, contains('What to Eat / Do Next'));
      expect(text, contains('Cook something quick (62%)'));
      expect(text, contains('1. Cook something quick — 62%'));
      expect(text, contains('#ScoreThis'));

      final waUri = service.buildPlatformUri(SocialPlatform.whatsapp, text);
      expect(waUri.host, equals('wa.me'));
      expect(waUri.queryParameters['text'], equals(text));

      final xUri = service.buildPlatformUri(SocialPlatform.twitter, text);
      expect(xUri.host, equals('twitter.com'));
      expect(xUri.path, equals('/intent/tweet'));
      expect(xUri.queryParameters['text'], equals(text));

      final liUri = service.buildPlatformUri(SocialPlatform.linkedin, text);
      expect(liUri.host, equals('www.linkedin.com'));
      expect(liUri.queryParameters['text'], equals(text));

      final fbUri = service.buildPlatformUri(SocialPlatform.facebook, text);
      expect(fbUri.host, equals('www.facebook.com'));
      expect(fbUri.queryParameters['quote'], equals(text));
    });

    testWidgets(
      'ResultScreen opens ShareResultSheet and shares to social platforms and system share',
      (tester) async {
        final launchedUris = <Uri>[];
        String? systemSharedText;
        Uint8List? systemSharedImage;

        final mockShareService = ResultShareService(
          uriLauncher: (uri) async {
            launchedUris.add(uri);
            return true;
          },
          systemShareDelegate: ({
            required String text,
            required String subject,
            Uint8List? imageBytes,
          }) async {
            systemSharedText = text;
            systemSharedImage = imageBytes;
          },
        );

        await tester.pumpWidget(
          MaterialApp(
            home: ResultScreen(
              outcome: sampleOutcome,
              shareService: mockShareService,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Share Result'), findsOneWidget);
        await tester.tap(find.text('Share Result'));
        await tester.pumpAndSettle();

        expect(find.text('Share Decision Result'), findsOneWidget);
        expect(find.text('WhatsApp'), findsOneWidget);
        expect(find.text('X'), findsWidgets);
        expect(find.text('LinkedIn'), findsOneWidget);
        expect(find.text('Facebook'), findsOneWidget);

        // Tap WhatsApp
        await tester.tap(find.text('WhatsApp'));
        await tester.pumpAndSettle();
        expect(launchedUris.length, equals(1));
        expect(launchedUris.last.host, equals('wa.me'));

        // Tap X (Twitter)
        await tester.tap(find.text('X').last);
        await tester.pumpAndSettle();
        expect(launchedUris.length, equals(2));
        expect(launchedUris.last.host, equals('twitter.com'));

        // Tap LinkedIn
        await tester.tap(find.text('LinkedIn'));
        await tester.pumpAndSettle();
        expect(launchedUris.length, equals(3));
        expect(launchedUris.last.host, equals('www.linkedin.com'));

        // Tap More Apps (system share with rendered result card PNG)
        await tester.tap(find.text('More Apps'));
        await tester.pump();
        await tester.runAsync(() async {
          final deadline = DateTime.now().add(const Duration(seconds: 5));
          while (systemSharedText == null &&
              DateTime.now().isBefore(deadline)) {
            await Future<void>.delayed(const Duration(milliseconds: 25));
          }
        });
        await tester.pumpAndSettle();

        expect(systemSharedText, contains('Cook something quick (62%)'));
        expect(systemSharedImage, isNotNull);
        expect(systemSharedImage!.isNotEmpty, isTrue);
      },
    );
  });
}

class _InMemoryLocalDecisionRepository extends LocalDecisionRepository {
  final List<DecisionTemplate> _templates;
  final List<DecisionOutcome> _history;
  StorageMode _mode = StorageMode.local;
  String? _customApiKey;
  String? _customChatApiKey;
  AiProvider _decisionProvider = AiProvider.gemini;
  String? _decisionModel;
  AiProvider _chatProvider = AiProvider.gemini;
  String? _chatModel;

  _InMemoryLocalDecisionRepository({
    List<DecisionTemplate>? initialTemplates,
    List<DecisionOutcome>? initialHistory,
  })  : _templates =
            List<DecisionTemplate>.from(initialTemplates ?? DecisionRepository.buildStarterTemplates()),
        _history = List<DecisionOutcome>.from(initialHistory ?? const []);

  @override
  StorageMode getSavedStorageMode() => _mode;

  @override
  Future<void> setSavedStorageMode(StorageMode mode) async {
    _mode = mode;
  }

  @override
  String? getCustomApiKey() => _customApiKey;

  @override
  Future<void> setCustomApiKey(String? apiKey) async {
    _customApiKey = apiKey;
  }

  @override
  String? getCustomChatApiKey() => _customChatApiKey;

  @override
  Future<void> setCustomChatApiKey(String? apiKey) async {
    _customChatApiKey = apiKey;
  }

  @override
  AiProvider getDecisionProvider() => _decisionProvider;

  @override
  Future<void> setDecisionProvider(AiProvider provider) async {
    _decisionProvider = provider;
  }

  @override
  String? getDecisionModel() => _decisionModel;

  @override
  Future<void> setDecisionModel(String? modelId) async {
    _decisionModel = modelId;
  }

  @override
  AiProvider getChatProvider() => _chatProvider;

  @override
  Future<void> setChatProvider(AiProvider provider) async {
    _chatProvider = provider;
  }

  @override
  String? getChatModel() => _chatModel;

  @override
  Future<void> setChatModel(String? modelId) async {
    _chatModel = modelId;
  }

  @override
  Future<List<DecisionTemplate>> getTemplates() async =>
      List<DecisionTemplate>.from(_templates);

  @override
  Future<void> saveTemplate(DecisionTemplate template) async {
    _templates.removeWhere((t) => t.id == template.id);
    _templates.add(template);
  }

  @override
  Future<void> deleteTemplate(String templateId) async {
    _templates.removeWhere((t) => t.id == templateId);
  }

  @override
  Future<List<DecisionOutcome>> getHistory({int limit = 50}) async {
    final sorted = List<DecisionOutcome>.from(_history)
      ..sort((a, b) => b.timestamp.compareTo(a.timestamp));
    return sorted.length > limit ? sorted.sublist(0, limit) : sorted;
  }

  @override
  Future<void> saveOutcome(DecisionOutcome outcome) async {
    _history.removeWhere((o) => o.id == outcome.id);
    _history.add(outcome);
  }

  @override
  Future<void> deleteOutcome(String outcomeId) async {
    _history.removeWhere((o) => o.id == outcomeId);
  }

  @override
  Future<void> clearHistory() async {
    _history.clear();
  }
}
