import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:score_this/models/ai_model_config.dart';
import 'package:score_this/models/decision_outcome.dart';
import 'package:score_this/models/decision_template.dart';
import 'package:score_this/repositories/decision_repository.dart';
import 'package:score_this/repositories/firebase_decision_repository.dart';
import 'package:score_this/repositories/local_decision_repository.dart';
import 'package:score_this/services/gemini_chat_service.dart';
import 'package:score_this/services/gemini_decisions_service.dart';
import 'package:score_this/widgets/storage_settings_sheet.dart';

final Uint8List _tinyPng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=',
);

void main() {
  group('LocalDecisionRepository AI Model & Key Settings', () {
    test('persists decision & chat providers, models, and separate API keys',
        () async {
      final tempDir = await Directory.systemTemp.createTemp('hmd_ai_cfg_');
      try {
        Hive.init(tempDir.path);
        final repo = LocalDecisionRepository();
        await repo.init();

        expect(repo.getDecisionProvider(), equals(AiProvider.gemini));
        expect(repo.getDecisionModel(), isNull);
        expect(repo.getChatProvider(), equals(AiProvider.gemini));
        expect(repo.getChatModel(), isNull);
        expect(repo.getCustomApiKey(), isNull);
        expect(repo.getCustomChatApiKey(), isNull);

        await repo.setDecisionProvider(AiProvider.openai);
        await repo.setDecisionModel('gpt-4o-mini');
        await repo.setCustomApiKey('sk-decision-123');

        await repo.setChatProvider(AiProvider.anthropic);
        await repo.setChatModel('claude-sonnet-4-5');
        await repo.setCustomChatApiKey('sk-ant-chat-456');

        expect(repo.getDecisionProvider(), equals(AiProvider.openai));
        expect(repo.getDecisionModel(), equals('gpt-4o-mini'));
        expect(repo.getCustomApiKey(), equals('sk-decision-123'));
        expect(repo.getChatProvider(), equals(AiProvider.anthropic));
        expect(repo.getChatModel(), equals('claude-sonnet-4-5'));
        expect(repo.getCustomChatApiKey(), equals('sk-ant-chat-456'));

        await repo.setCustomChatApiKey(null);
        expect(repo.getCustomChatApiKey(), isNull);

        await Hive.close();
      } finally {
        if (tempDir.existsSync()) {
          await tempDir.delete(recursive: true);
        }
      }
    });
  });

  group('Multi-Model Decision & Chat Services', () {
    test('GeminiDecisionsService evaluates via OpenAI when switched to OpenAI',
        () async {
      Uri? capturedUri;
      Map<String, String>? capturedHeaders;
      Map<String, dynamic>? capturedBody;

      final mockClient = MockClient((request) async {
        capturedUri = request.url;
        capturedHeaders = request.headers;
        capturedBody = jsonDecode(request.body) as Map<String, dynamic>;

        return http.Response(
          jsonEncode(<String, dynamic>{
            'choices': <Map<String, dynamic>>[
              <String, dynamic>{
                'message': <String, dynamic>{
                  'role': 'assistant',
                  'content': jsonEncode(<String, dynamic>{
                    'answers': <String, dynamic>{
                      'decision': <String, dynamic>{
                        'type': 'choice',
                        'choice': 'opt_1_female',
                        'probabilities': <String, double>{
                          'opt_1_female': 0.55,
                          'opt_2_male': 0.45,
                        },
                        'confidence': 0.68,
                      },
                    },
                  }),
                },
              },
            ],
          }),
          200,
        );
      });

      final service = GeminiDecisionsService(
        apiKeyProvider: () => 'sk-openai-decision',
        providerSelector: () => AiProvider.openai,
        modelNameProvider: () => 'gpt-4o-mini',
        httpClient: mockClient,
      );

      final template = DecisionTemplate(
        id: 'tpl_img',
        name: 'Gender Check',
        prompt: 'What is the gender of the person?',
        mediaType: MediaType.image,
        questionType: QuestionType.multipleChoice,
        options: const <String>['Female', 'Male'],
      );

      final outcome = await service.evaluate(
        template: template,
        imageBytes: _tinyPng,
      );

      expect(
        capturedUri.toString(),
        equals('https://api.openai.com/v1/chat/completions'),
      );
      expect(
        capturedHeaders?['Authorization'],
        equals('Bearer sk-openai-decision'),
      );
      expect(capturedBody?['model'], equals('gpt-4o-mini'));
      expect(outcome.winningChoice, equals('Female'));
      expect(outcome.winningPercentage, equals(55));
      expect(outcome.probabilities['Male'], closeTo(0.45, 0.001));
    });

    test(
      'GeminiChatService uses separate Anthropic key & endpoint and does not leak Gemini decision key across providers',
      () async {
        String? chatKey;
        final decisionKey = 'AIza-decision-only';
        var chatProvider = AiProvider.anthropic;

        Uri? capturedUri;
        Map<String, String>? capturedHeaders;
        Map<String, dynamic>? capturedBody;

        final mockClient = MockClient((request) async {
          capturedUri = request.url;
          capturedHeaders = request.headers;
          capturedBody = jsonDecode(request.body) as Map<String, dynamic>;

          return http.Response(
            jsonEncode(<String, dynamic>{
              'content': <Map<String, dynamic>>[
                <String, dynamic>{
                  'type': 'text',
                  'text': 'Short Claude explanation of the 55/45 split.',
                },
              ],
            }),
            200,
          );
        });

        final chatService = GeminiChatService(
          apiKeyProvider: () => chatKey,
          fallbackApiKeyProvider: () => decisionKey,
          fallbackProviderSelector: () => AiProvider.gemini,
          providerSelector: () => chatProvider,
          modelNameProvider: () => 'claude-sonnet-4-5',
          httpClient: mockClient,
        );

        // When Chat is Anthropic and Chat key is empty, Decision's Gemini key must NOT be reused.
        expect(chatService.hasApiKey, isFalse);

        // Once Chat key is saved, Anthropic request succeeds with x-api-key header and image block.
        chatKey = 'sk-ant-chat-secret';
        expect(chatService.hasApiKey, isTrue);

        final outcome = DecisionOutcome(
          id: 'o1',
          templateId: 't1',
          templateName: 'Portrait',
          prompt: 'Gender check?',
          mediaType: MediaType.image,
          questionType: QuestionType.multipleChoice,
          probabilities: const <String, double>{'Female': 0.55, 'Male': 0.45},
          winningChoice: 'Female',
          winningProbability: 0.55,
        );

        final reply = await chatService.sendMessage(
          outcome: outcome,
          imageBytes: _tinyPng,
          messages: <GeminiChatMessage>[
            GeminiChatMessage(
              id: 'm1',
              role: GeminiChatRole.user,
              text: 'Briefly explain 55% vs 45%.',
            ),
          ],
        );

        expect(reply, equals('Short Claude explanation of the 55/45 split.'));
        expect(
          capturedUri.toString(),
          equals('https://api.anthropic.com/v1/messages'),
        );
        expect(capturedHeaders?['x-api-key'], equals('sk-ant-chat-secret'));
        expect(capturedHeaders?['anthropic-version'], equals('2023-06-01'));
        expect(capturedBody?['model'], equals('claude-sonnet-4-5'));
        expect(
          (capturedBody?['system'] as String).toLowerCase(),
          contains('brief'),
        );

        // Switching Chat back to Gemini with empty Chat key reuses Decision's Gemini key.
        chatProvider = AiProvider.gemini;
        chatKey = null;
        expect(chatService.hasApiKey, isTrue);
      },
    );
  });

  group('StorageSettingsSheet Model & API Key UI', () {
    testWidgets(
      'allows switching models and saving separate API keys for Decision and Chat Discussion',
      (tester) async {
        AiProvider savedDecisionProvider = AiProvider.gemini;
        String? savedDecisionModel = 'gemini-decision-1';
        String? savedDecisionKey;

        AiProvider savedChatProvider = AiProvider.gemini;
        String? savedChatModel = 'gemini-flash-latest';
        String? savedChatKey;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: StorageSettingsSheet(
                currentMode: StorageMode.local,
                firebaseStatus: const FirebaseStatus(isConfigured: false),
                onSwitchMode: (_) async => null,
                initialCustomApiKey: savedDecisionKey,
                hasEnvApiKey: false,
                onSaveApiKey: (key) async => savedDecisionKey = key,
                initialDecisionProvider: savedDecisionProvider,
                initialDecisionModel: savedDecisionModel,
                onSaveDecisionModel: (provider, modelId) async {
                  savedDecisionProvider = provider;
                  savedDecisionModel = modelId;
                },
                initialChatProvider: savedChatProvider,
                initialChatModel: savedChatModel,
                onSaveChatModel: (provider, modelId) async {
                  savedChatProvider = provider;
                  savedChatModel = modelId;
                },
                initialChatApiKey: savedChatKey,
                onSaveChatApiKey: (key) async => savedChatKey = key,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('AI Models & API Keys'), findsOneWidget);
        expect(find.text('Decision: gemini-decision-1'), findsOneWidget);
        expect(find.text('Chat: gemini-flash-latest'), findsOneWidget);

        // Expand Advanced AI Settings to switch providers and models.
        final advancedToggle = find.byKey(const Key('settings_advanced_ai_toggle'));
        await tester.ensureVisible(advancedToggle);
        await tester.tap(advancedToggle);
        await tester.pumpAndSettle();

        // Switch Decision provider to OpenAI & save Decision API key.
        final openAiChip =
            find.byKey(const Key('settings_decision_provider_openai'));
        await tester.ensureVisible(openAiChip);
        await tester.tap(openAiChip);
        await tester.pumpAndSettle();
        expect(savedDecisionProvider, equals(AiProvider.openai));
        expect(savedDecisionModel, equals('gpt-4o-mini'));
        expect(find.text('Decision: gpt-4o-mini'), findsOneWidget);

        final decisionKeyInput =
            find.byKey(const Key('settings_decision_api_key_input'));
        await tester.ensureVisible(decisionKeyInput);
        await tester.enterText(decisionKeyInput, 'sk-decision-key-1');
        final saveDecisionKeyBtn =
            find.byKey(const Key('settings_decision_save_key'));
        await tester.ensureVisible(saveDecisionKeyBtn);
        await tester.tap(saveDecisionKeyBtn);
        await tester.pumpAndSettle();
        expect(savedDecisionKey, equals('sk-decision-key-1'));

        // Switch to Chat Discussion tab, pick Claude, and save separate Chat API key.
        final chatTab = find.text('Chat Discussion');
        await tester.ensureVisible(chatTab);
        await tester.tap(chatTab);
        await tester.pumpAndSettle();

        final claudeChip =
            find.byKey(const Key('settings_chat_provider_anthropic'));
        await tester.ensureVisible(claudeChip);
        await tester.tap(claudeChip);
        await tester.pumpAndSettle();
        expect(savedChatProvider, equals(AiProvider.anthropic));
        expect(savedChatModel, equals('claude-sonnet-4-5'));
        expect(find.text('Chat: claude-sonnet-4-5'), findsOneWidget);

        final chatKeyInput =
            find.byKey(const Key('settings_chat_api_key_input'));
        await tester.ensureVisible(chatKeyInput);
        await tester.enterText(chatKeyInput, 'sk-ant-chat-key-2');
        final saveChatKeyBtn =
            find.byKey(const Key('settings_chat_save_key'));
        await tester.ensureVisible(saveChatKeyBtn);
        await tester.tap(saveChatKeyBtn);
        await tester.pumpAndSettle();
        expect(savedChatKey, equals('sk-ant-chat-key-2'));
      },
    );
  });
}
