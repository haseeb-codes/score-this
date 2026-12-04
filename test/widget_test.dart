import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:help_me_decide/models/decision_outcome.dart';
import 'package:help_me_decide/models/decision_template.dart';
import 'package:help_me_decide/repositories/decision_repository.dart';
import 'package:help_me_decide/repositories/firebase_decision_repository.dart';
import 'package:help_me_decide/repositories/local_decision_repository.dart';
import 'package:help_me_decide/screens/compare_responses_screen.dart';
import 'package:help_me_decide/screens/home_decide_screen.dart';
import 'package:help_me_decide/screens/image_crop_screen.dart';
import 'package:help_me_decide/screens/result_screen.dart';
import 'package:help_me_decide/screens/template_builder_screen.dart';
import 'package:help_me_decide/services/gemini_decisions_service.dart';
import 'package:help_me_decide/services/image_input_service.dart';
import 'package:help_me_decide/services/result_share_service.dart';
import 'package:help_me_decide/services/template_json_codec.dart';
import 'package:help_me_decide/widgets/media_mode_selector.dart';
import 'package:help_me_decide/widgets/option_list_editor.dart';
import 'package:help_me_decide/widgets/storage_settings_sheet.dart';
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

    test('Starter templates match v0.2 pre-stored library specification', () {
      final starters = DecisionRepository.buildStarterTemplates();
      expect(starters.length, equals(6));

      expect(starters[0].name, equals('Daily Priority Check'));
      expect(starters[0].mediaType, equals(MediaType.text));
      expect(starters[0].questionType, equals(QuestionType.trueFalse));

      expect(starters[1].name, equals('What to Eat / Do Next'));
      expect(starters[1].mediaType, equals(MediaType.text));
      expect(starters[1].questionType, equals(QuestionType.multipleChoice));
      expect(starters[1].effectiveOptions.length, equals(4));

      expect(starters[2].name, equals('Photo Choice Helper'));
      expect(starters[2].mediaType, equals(MediaType.image));
      expect(starters[2].questionType, equals(QuestionType.multipleChoice));
      expect(starters[2].effectiveOptions.length, equals(3));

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
      final template = DecisionRepository.buildStarterTemplates().first;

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
      final template = DecisionRepository.buildStarterTemplates().first;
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
      final photoTemplate = DecisionRepository.buildStarterTemplates()[2];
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
      'MediaModeSelector enables Text/Picture and disables Audio/Video with Not available badge',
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
        expect(find.text('Picture'), findsOneWidget);
        expect(find.text('Audio'), findsOneWidget);
        expect(find.text('Video'), findsOneWidget);
        expect(find.text('Not available'), findsNWidgets(2));

        // Tapping Picture switches selection
        await tester.tap(find.text('Picture'));
        await tester.pumpAndSettle();
        expect(current, equals(MediaType.image));

        // Tapping Audio does not switch selection (disabled & muted)
        await tester.tap(find.text('Audio'), warnIfMissed: false);
        await tester.pumpAndSettle();
        expect(current, equals(MediaType.image));

        // Verify disabled cards use Opacity(0.45)
        final opacities = tester.widgetList<Opacity>(find.byType(Opacity));
        expect(
          opacities.where((o) => (o.opacity - 0.45).abs() < 0.001).length,
          equals(2),
        );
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
        expect(find.text('Compare with previous responses'), findsOneWidget);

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

      final template = DecisionRepository.buildStarterTemplates().first;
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
      final photoTemplate = DecisionRepository.buildStarterTemplates()[2];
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

        expect(find.text('Portrait QA Suite (3 questions)'), findsOneWidget);
        expect(find.text('+2 more'), findsOneWidget);

        // Tap the second question ("Expression") to open the detail pop-up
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

        // Pre-stored templates are shown on Templates tab
        expect(find.text('Daily Priority Check'), findsOneWidget);
        expect(find.text('Pre-stored'), findsWidgets);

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
      expect(text, contains('#HelpMeDecide'));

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
