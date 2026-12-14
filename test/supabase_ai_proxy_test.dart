import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:score_this/models/decision_outcome.dart';
import 'package:score_this/models/decision_template.dart';
import 'package:score_this/repositories/decision_repository.dart';
import 'package:score_this/repositories/firebase_decision_repository.dart';
import 'package:score_this/services/gemini_chat_service.dart';
import 'package:score_this/services/gemini_decisions_service.dart';
import 'package:score_this/services/supabase_ai_proxy_service.dart';
import 'package:score_this/widgets/storage_settings_sheet.dart';

void main() {
  group('SupabaseAiProxyService & AI Proxy Routing', () {
    test(
      'GeminiDecisionsService routes native decisions through ai-proxy without client API key',
      () async {
        Uri? calledUri;
        Map<String, String>? calledHeaders;
        Map<String, dynamic>? calledBody;

        final proxyHttp = MockClient((request) async {
          calledUri = request.url;
          calledHeaders = request.headers;
          calledBody = jsonDecode(request.body) as Map<String, dynamic>;
          final innerPayload = calledBody!['payload'] as Map<String, dynamic>;
          final criteria = ((innerPayload['questions']
              as Map<String, dynamic>)['decision']['criteria']
              as Map<String, dynamic>);
          final keys = criteria.keys.toList();

          return http.Response(
            jsonEncode(<String, dynamic>{
              'model': 'gemini-decision-1',
              'answers': <String, dynamic>{
                'decision': <String, dynamic>{
                  'type': 'choice',
                  'choice': keys.first,
                  'probabilities': <String, double>{
                    keys[0]: 0.78,
                    keys[1]: 0.22,
                  },
                  'confidence': 0.91,
                },
              },
            }),
            200,
          );
        });

        final proxy = SupabaseAiProxyService(
          baseUrl: 'https://example.supabase.co',
          publishableKey: 'sb_publishable_test_key',
          accessTokenProvider: () async => 'user-jwt-123',
          httpClient: proxyHttp,
        );

        final service = GeminiDecisionsService(
          apiKeyProvider: () => null,
          aiProxyService: proxy,
        );

        expect(service.hasBackendProxy, isTrue);
        expect(service.hasApiKey, isTrue);

        final template = DecisionTemplate(
          id: 'tpl_proxy_1',
          name: 'Lunch Choice',
          prompt: 'Cook or order?',
          mediaType: MediaType.text,
          questionType: QuestionType.multipleChoice,
          options: const <String>['Cook', 'Order'],
        );

        final outcome = await service.evaluate(
          template: template,
          textInput: 'I have 20 minutes and fresh pasta.',
        );

        expect(
          calledUri.toString(),
          equals('https://example.supabase.co/functions/v1/ai-proxy'),
        );
        expect(calledHeaders?['Authorization'], equals('Bearer user-jwt-123'));
        expect(calledHeaders?['apikey'], equals('sb_publishable_test_key'));
        expect(calledHeaders?.containsKey('x-goog-api-key'), isFalse);
        expect(calledBody?['provider'], equals('gemini'));
        expect(calledBody?['operation'], equals('decisions'));
        expect(calledBody?['model'], equals('gemini-decision-1'));
        expect(outcome.winningChoice, equals('Cook'));
        expect(outcome.winningProbability, closeTo(0.78, 0.001));
      },
    );

    test(
      'GeminiDecisionsService uses custom user key directly when configured (BYOK override)',
      () async {
        var proxyCalled = false;
        var directCalled = false;

        final proxy = SupabaseAiProxyService(
          baseUrl: 'https://example.supabase.co',
          publishableKey: 'sb_publishable_test_key',
          accessTokenProvider: () async => 'user-jwt-123',
          httpClient: MockClient((_) async {
            proxyCalled = true;
            return http.Response('{}', 500);
          }),
        );

        final directHttp = MockClient((request) async {
          directCalled = true;
          expect(request.headers['x-goog-api-key'], equals('my-custom-key'));
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          final criteria = ((body['questions']
              as Map<String, dynamic>)['decision']['criteria']
              as Map<String, dynamic>);
          final keys = criteria.keys.toList();
          return http.Response(
            jsonEncode(<String, dynamic>{
              'model': 'gemini-decision-1',
              'answers': <String, dynamic>{
                'decision': <String, dynamic>{
                  'type': 'choice',
                  'choice': keys.last,
                  'probabilities': <String, double>{
                    keys[0]: 0.30,
                    keys[1]: 0.70,
                  },
                  'confidence': 0.85,
                },
              },
            }),
            200,
          );
        });

        final service = GeminiDecisionsService(
          apiKeyProvider: () => 'my-custom-key',
          aiProxyService: proxy,
          httpClient: directHttp,
        );

        final template = DecisionTemplate(
          id: 'tpl_byok',
          name: 'BYOK Check',
          prompt: 'Pick one',
          mediaType: MediaType.text,
          questionType: QuestionType.multipleChoice,
          options: const <String>['A', 'B'],
        );

        final outcome = await service.evaluate(
          template: template,
          textInput: 'Prefer B',
        );

        expect(directCalled, isTrue);
        expect(proxyCalled, isFalse);
        expect(outcome.winningChoice, equals('B'));
      },
    );

    test(
      'GeminiChatService routes chat through ai-proxy when no custom key is set',
      () async {
        Map<String, dynamic>? calledBody;
        final proxy = SupabaseAiProxyService(
          baseUrl: 'https://example.supabase.co',
          publishableKey: 'sb_publishable_test_key',
          accessTokenProvider: () async => 'user-jwt-456',
          httpClient: MockClient((request) async {
            calledBody = jsonDecode(request.body) as Map<String, dynamic>;
            return http.Response(
              jsonEncode(<String, dynamic>{
                'candidates': <Map<String, dynamic>>[
                  <String, dynamic>{
                    'content': <String, dynamic>{
                      'parts': <Map<String, dynamic>>[
                        <String, dynamic>{
                          'text': 'Cooking wins because you already have fresh pasta.',
                        },
                      ],
                    },
                  },
                ],
              }),
              200,
            );
          }),
        );

        final chatService = GeminiChatService(
          apiKeyProvider: () => null,
          fallbackApiKeyProvider: () => null,
          aiProxyService: proxy,
        );

        expect(chatService.hasBackendProxy, isTrue);
        expect(chatService.hasApiKey, isTrue);

        final outcome = DecisionOutcome(
          id: 'out_1',
          templateId: 'tpl_proxy_1',
          templateName: 'Lunch Choice',
          prompt: 'Cook or order?',
          mediaType: MediaType.text,
          questionType: QuestionType.multipleChoice,
          probabilities: const <String, double>{'Cook': 0.78, 'Order': 0.22},
          winningChoice: 'Cook',
          winningProbability: 0.78,
        );

        final reply = await chatService.sendMessage(
          outcome: outcome,
          messages: <GeminiChatMessage>[
            GeminiChatMessage(
              id: 'm1',
              role: GeminiChatRole.user,
              text: 'Why did Cook win?',
            ),
          ],
        );

        expect(calledBody?['provider'], equals('gemini'));
        expect(calledBody?['operation'], equals('chat'));
        expect(reply, contains('fresh pasta'));
      },
    );

    testWidgets(
      'StorageSettingsSheet displays Server Managed badge when backend proxy is active',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: StorageSettingsSheet(
                isFullScreen: true,
                currentMode: StorageMode.local,
                firebaseStatus: const FirebaseStatus(
                  isConfigured: false,
                  statusMessage: 'Not configured',
                ),
                onSwitchMode: (_) async => null,
                onSaveApiKey: (_) async {},
                hasBackendProxy: true,
                onSaveDecisionModel: (_, _) async {},
                onSaveChatModel: (_, _) async {},
                onSaveChatApiKey: (_) async {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Server Managed'), findsOneWidget);
        expect(
          find.textContaining('Managed securely via the Supabase backend'),
          findsOneWidget,
        );
      },
    );
  });
}
