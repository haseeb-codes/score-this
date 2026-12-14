import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:score_this/models/decision_outcome.dart';
import 'package:score_this/models/decision_template.dart';
import 'package:score_this/screens/gemini_chat_screen.dart';
import 'package:score_this/screens/result_screen.dart';
import 'package:score_this/services/gemini_chat_service.dart';

// Valid 1x1 transparent PNG bytes so Image.memory renders cleanly in widget tests.
final Uint8List _samplePngBytes = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=',
);

DecisionOutcome _buildCloseSplitImageOutcome() {
  return DecisionOutcome(
    id: 'dec_gender_1',
    templateId: 'tpl_gender',
    templateName: 'Portrait Check',
    prompt: "What's the gender of the person in the picture?",
    mediaType: MediaType.image,
    questionType: QuestionType.multipleChoice,
    probabilities: const <String, double>{
      'Female': 0.55,
      'Male': 0.45,
    },
    winningChoice: 'Female',
    winningProbability: 0.55,
    confidence: 0.62,
    inputSummary: 'Photo attached',
    imageBase64: base64Encode(_samplePngBytes),
  );
}

DecisionOutcome _buildMultiQuestionImageOutcome() {
  return DecisionOutcome(
    id: 'dec_multi_1',
    templateId: 'tpl_portrait',
    templateName: 'Portrait Review',
    mediaType: MediaType.image,
    inputSummary: 'Photo attached',
    imageBase64: base64Encode(_samplePngBytes),
    questionOutcomes: <QuestionOutcome>[
      QuestionOutcome(
        questionId: 'has_face',
        questionTitle: 'Has face',
        prompt: 'Is there a clear human face in the picture?',
        questionType: QuestionType.trueFalse,
        probabilities: const <String, double>{
          'Yes': 0.96,
          'No': 0.04,
        },
        winningChoice: 'Yes',
        winningProbability: 0.96,
        confidence: 0.98,
      ),
      QuestionOutcome(
        questionId: 'expression',
        questionTitle: 'Expression',
        prompt: 'What expression does the person have?',
        questionType: QuestionType.multipleChoice,
        probabilities: const <String, double>{
          'Smiling': 0.55,
          'Neutral': 0.45,
        },
        winningChoice: 'Smiling',
        winningProbability: 0.55,
        confidence: 0.64,
      ),
      QuestionOutcome(
        questionId: 'visibility_quality',
        questionTitle: 'Visibility quality',
        prompt: 'How clear is the photo lighting and sharpness?',
        questionType: QuestionType.score,
        probabilities: const <String, double>{
          'Poor': 0.10,
          'Moderate': 0.25,
          'Sharp': 0.65,
        },
        winningChoice: 'Sharp',
        winningProbability: 0.65,
        score: 2.55,
        confidence: 0.85,
      ),
    ],
  );
}

void main() {
  group('GeminiChatService', () {
    test('throws clear GeminiChatException when API key is missing', () async {
      final service = GeminiChatService(apiKey: '');
      final outcome = _buildCloseSplitImageOutcome();

      await expectLater(
        service.sendMessage(
          outcome: outcome,
          messages: <GeminiChatMessage>[
            GeminiChatMessage(
              id: 'm1',
              role: GeminiChatRole.user,
              text: 'Why 55% vs 45%?',
            ),
          ],
          imageBytes: _samplePngBytes,
        ),
        throwsA(
          isA<GeminiChatException>()
              .having((e) => e.isMissingApiKey, 'isMissingApiKey', isTrue),
        ),
      );
    });

    test(
      'buildInitialPrompt highlights close split percentages and asks for brief reply',
      () {
        final service = GeminiChatService(apiKey: 'test-key');
        final outcome = _buildCloseSplitImageOutcome();

        final prompt = service.buildInitialPrompt(outcome, hasImage: true);
        expect(prompt, contains('Briefly explain'));
        expect(prompt, contains('Female: 55%'));
        expect(prompt, contains('Male: 45%'));
        expect(prompt, contains('close split'));
        expect(prompt, contains('this picture'));
      },
    );

    test(
      'system_instruction asks Gemini to keep replies brief and scopes payload to single question',
      () {
        final service = GeminiChatService(apiKey: 'test-key');
        final multiOutcome = _buildMultiQuestionImageOutcome();
        final expressionQuestion = multiOutcome.questionOutcomes[1];

        final payload = service.buildRequestPayload(
          outcome: multiOutcome,
          question: expressionQuestion,
          imageBytes: _samplePngBytes,
          messages: <GeminiChatMessage>[
            GeminiChatMessage(
              id: 'u1',
              role: GeminiChatRole.user,
              text: 'Why 55% Smiling vs 45% Neutral?',
            ),
          ],
        );

        final sysParts =
            (payload['system_instruction'] as Map<String, dynamic>)['parts']
                as List<dynamic>;
        final sysText = (sysParts.first as Map<String, dynamic>)['text']
            as String;
        expect(sysText.toLowerCase(), contains('brief'));
        expect(sysText.toLowerCase(), contains('to the point'));

        final firstTurnParts =
            ((payload['contents'] as List<dynamic>).first
                    as Map<String, dynamic>)['parts']
                as List<dynamic>;
        final promptText = (firstTurnParts[1] as Map<String, dynamic>)['text']
            as String;
        expect(promptText, contains('Expression'));
        expect(promptText, contains('Smiling: 55%'));
        expect(promptText, contains('Neutral: 45%'));
        expect(promptText, isNot(contains('Has face')));
        expect(promptText, isNot(contains('Visibility quality')));
      },
    );

    test(
      'sends image inline_data + decision results on first turn and skips thought parts',
      () async {
        Map<String, dynamic>? capturedBody;
        final mockClient = MockClient((request) async {
          expect(
            request.url.toString(),
            equals(
              'https://generativelanguage.googleapis.com/v1beta/models/gemini-flash-latest:generateContent',
            ),
          );
          expect(request.headers['x-goog-api-key'], equals('custom-key-99'));
          capturedBody = jsonDecode(request.body) as Map<String, dynamic>;

          return http.Response(
            jsonEncode(<String, dynamic>{
              'candidates': <Map<String, dynamic>>[
                <String, dynamic>{
                  'content': <String, dynamic>{
                    'role': 'model',
                    'parts': <Map<String, dynamic>>[
                      <String, dynamic>{
                        'thought': true,
                        'text': 'Internal chain of thought to ignore.',
                      },
                      <String, dynamic>{
                        'text':
                            'The 55% vs 45% split reflects lighting and neutral styling cues.',
                      },
                    ],
                  },
                  'finishReason': 'STOP',
                },
              ],
            }),
            200,
          );
        });

        final service = GeminiChatService(
          apiKeyProvider: () => 'custom-key-99',
          httpClient: mockClient,
        );
        final outcome = _buildCloseSplitImageOutcome();

        final reply = await service.sendMessage(
          outcome: outcome,
          imageBytes: _samplePngBytes,
          messages: <GeminiChatMessage>[
            GeminiChatMessage(
              id: 'u1',
              role: GeminiChatRole.user,
              text: 'Why did it score 55% and 45%?',
              includesDecisionContext: true,
              includesImage: true,
            ),
            GeminiChatMessage(
              id: 'm1',
              role: GeminiChatRole.model,
              text: 'Because the lighting is soft and features are balanced.',
            ),
            GeminiChatMessage(
              id: 'u2',
              role: GeminiChatRole.user,
              text: 'Which visual details mattered most?',
            ),
          ],
        );

        expect(
          reply,
          equals(
            'The 55% vs 45% split reflects lighting and neutral styling cues.',
          ),
        );

        final contents = capturedBody!['contents'] as List<dynamic>;
        expect(contents.length, equals(3));

        // First user turn carries inline_data image + full decision context.
        final firstTurn = contents[0] as Map<String, dynamic>;
        expect(firstTurn['role'], equals('user'));
        final firstParts = firstTurn['parts'] as List<dynamic>;
        expect(firstParts.length, equals(2));

        final imagePart =
            (firstParts[0] as Map<String, dynamic>)['inline_data']
                as Map<String, dynamic>;
        expect(imagePart['mime_type'], equals('image/png'));
        expect(imagePart['data'], equals(base64Encode(_samplePngBytes)));

        final contextText = (firstParts[1] as Map<String, dynamic>)['text']
            as String;
        expect(contextText, contains('Portrait Check'));
        expect(contextText, contains('Female: 55%'));
        expect(contextText, contains('Male: 45%'));
        expect(contextText, contains('Why did it score 55% and 45%?'));

        // Subsequent turn only carries the follow-up text (does not duplicate image).
        final thirdTurn = contents[2] as Map<String, dynamic>;
        expect(thirdTurn['role'], equals('user'));
        final thirdParts = thirdTurn['parts'] as List<dynamic>;
        expect(thirdParts.length, equals(1));
        expect(
          (thirdParts[0] as Map<String, dynamic>)['text'],
          equals('Which visual details mattered most?'),
        );
      },
    );
  });

  group('ResultScreen -> GeminiChatScreen flow', () {
    testWidgets(
      'tapping Discuss with Gemini shares image and 55%/45% results and supports follow-up chat',
      (tester) async {
        var callCount = 0;
        final capturedRequests = <Map<String, dynamic>>[];

        final mockClient = MockClient((request) async {
          callCount++;
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          capturedRequests.add(body);

          final replyText = callCount == 1
              ? '**Why 55% vs 45%?**\n- Soft lighting makes key cues subtle.\n- Neutral hair and framing keep both options close.'
              : 'Closer framing and clearer lighting would likely shift the probability.';

          return http.Response(
            jsonEncode(<String, dynamic>{
              'candidates': <Map<String, dynamic>>[
                <String, dynamic>{
                  'content': <String, dynamic>{
                    'role': 'model',
                    'parts': <Map<String, dynamic>>[
                      <String, dynamic>{'text': replyText},
                    ],
                  },
                },
              ],
            }),
            200,
          );
        });

        final chatService = GeminiChatService(
          apiKey: 'test-key',
          httpClient: mockClient,
        );
        final outcome = _buildCloseSplitImageOutcome();

        await tester.pumpWidget(
          MaterialApp(
            home: ResultScreen(
              outcome: outcome,
              imagePreviewBytes: _samplePngBytes,
              chatService: chatService,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Discuss result with AI'), findsOneWidget);

        // Tap the Discuss this with Gemini card on ResultScreen.
        await tester.tap(find.byKey(const Key('result_discuss_with_gemini_button')));
        await tester.pumpAndSettle();

        // Chat screen opened, automatically shared image & results, and got Gemini reply.
        expect(find.byType(GeminiChatScreen), findsOneWidget);
        expect(find.text('Image & result shared'), findsOneWidget);
        expect(find.text('Female • 55%'), findsOneWidget);
        expect(find.text('Male • 45%'), findsOneWidget);
        expect(callCount, equals(1));
        expect(find.textContaining('Why 55% vs 45%?'), findsOneWidget);
        expect(
          find.textContaining('Soft lighting makes key cues subtle.'),
          findsOneWidget,
        );

        // Verify the first request included both inline_data image and scores.
        final firstParts = ((capturedRequests.first['contents']
            as List<dynamic>)[0] as Map<String, dynamic>)['parts']
            as List<dynamic>;
        expect(
          (firstParts[0] as Map<String, dynamic>).containsKey('inline_data'),
          isTrue,
        );

        // Send a follow-up question in chat.
        await tester.enterText(
          find.byKey(const Key('gemini_chat_input')),
          'What would make the score more decisive?',
        );
        await tester.pump();
        await tester.tap(find.byKey(const Key('gemini_chat_send_button')));
        await tester.pumpAndSettle();

        expect(callCount, equals(2));
        expect(
          find.text('What would make the score more decisive?'),
          findsOneWidget,
        );
        expect(
          find.textContaining(
            'Closer framing and clearer lighting would likely shift the probability.',
          ),
          findsOneWidget,
        );

        // Second request should contain full 3-message conversation history.
        expect(
          (capturedRequests[1]['contents'] as List<dynamic>).length,
          equals(3),
        );
      },
    );

    testWidgets(
      'multi-question ResultScreen places Discuss buttons beside each individual question and scopes chat to that question only',
      (tester) async {
        Map<String, dynamic>? capturedRequest;
        final mockClient = MockClient((request) async {
          capturedRequest = jsonDecode(request.body) as Map<String, dynamic>;
          return http.Response(
            jsonEncode(<String, dynamic>{
              'candidates': <Map<String, dynamic>>[
                <String, dynamic>{
                  'content': <String, dynamic>{
                    'role': 'model',
                    'parts': <Map<String, dynamic>>[
                      <String, dynamic>{
                        'text':
                            'The mouth is slightly relaxed, keeping Smiling (55%) and Neutral (45%) close.',
                      },
                    ],
                  },
                },
              ],
            }),
            200,
          );
        });

        final chatService = GeminiChatService(
          apiKey: 'test-key',
          httpClient: mockClient,
        );
        final multiOutcome = _buildMultiQuestionImageOutcome();

        await tester.pumpWidget(
          MaterialApp(
            home: ResultScreen(
              outcome: multiOutcome,
              imagePreviewBytes: _samplePngBytes,
              chatService: chatService,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // No whole-template Discuss button on multi-question ResultScreen.
        expect(
          find.byKey(const Key('result_discuss_with_gemini_button')),
          findsNothing,
        );

        // Overview rows have a Discuss button beside every individual response.
        expect(
          find.byKey(const Key('overview_discuss_question_has_face')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('overview_discuss_question_expression')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('overview_discuss_question_visibility_quality')),
          findsOneWidget,
        );

        // Detailed question probabilities are shown in a pop-up on tap rather
        // than stacked at the bottom of the screen.
        expect(
          find.byKey(const Key('section_discuss_question_expression')),
          findsNothing,
        );
        expect(find.text('Neutral'), findsNothing);

        // Tap the Expression overview result row to open its probability pop-up.
        await tester.tap(
          find.byKey(const Key('overview_question_tile_expression')),
        );
        await tester.pumpAndSettle();

        expect(find.byType(Dialog), findsOneWidget);
        expect(find.text('Smiling'), findsWidgets);
        expect(find.text('Neutral'), findsOneWidget);
        expect(find.text('45%'), findsOneWidget);

        final expressionSectionButton = find.byKey(
          const Key('section_discuss_question_expression'),
        );
        expect(expressionSectionButton, findsOneWidget);

        // Tap Discuss result with AI inside the pop-up for Expression only.
        await tester.tap(expressionSectionButton);
        await tester.pumpAndSettle();

        expect(find.byType(GeminiChatScreen), findsOneWidget);
        expect(find.text('Expression'), findsOneWidget);
        expect(find.text('Smiling • 55%'), findsOneWidget);
        expect(find.text('Neutral • 45%'), findsOneWidget);
        expect(
          find.textContaining('The mouth is slightly relaxed'),
          findsOneWidget,
        );

        // Verify only the Expression question context was sent to Gemini.
        final firstTurnParts =
            ((capturedRequest!['contents'] as List<dynamic>).first
                    as Map<String, dynamic>)['parts']
                as List<dynamic>;
        final sentContext = (firstTurnParts[1] as Map<String, dynamic>)['text']
            as String;
        expect(sentContext, contains('Expression'));
        expect(sentContext, contains('Smiling: 55%'));
        expect(sentContext, contains('Neutral: 45%'));
        expect(sentContext, isNot(contains('Has face')));
        expect(sentContext, isNot(contains('Visibility quality')));
      },
    );

    testWidgets(
      'missing API key shows Set API Key action and auto-retries once key is saved',
      (tester) async {
        String? storedKey;
        final mockClient = MockClient((request) async {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'candidates': <Map<String, dynamic>>[
                <String, dynamic>{
                  'content': <String, dynamic>{
                    'role': 'model',
                    'parts': <Map<String, dynamic>>[
                      <String, dynamic>{
                        'text': 'Recovered explanation after API key was set.',
                      },
                    ],
                  },
                },
              ],
            }),
            200,
          );
        });

        final chatService = GeminiChatService(
          apiKeyProvider: () => storedKey,
          httpClient: mockClient,
        );

        await tester.pumpWidget(
          MaterialApp(
            home: GeminiChatScreen(
              outcome: _buildCloseSplitImageOutcome(),
              imageBytes: _samplePngBytes,
              chatService: chatService,
              onOpenApiSettings: () async {
                storedKey = 'newly-saved-key';
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Set API Key'), findsOneWidget);
        expect(find.text('Retry'), findsOneWidget);

        await tester.tap(find.text('Set API Key'));
        await tester.pumpAndSettle();

        expect(
          find.textContaining('Recovered explanation after API key was set.'),
          findsOneWidget,
        );
      },
    );
  });
}
