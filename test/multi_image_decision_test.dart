import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:score_this/models/decision_outcome.dart';
import 'package:score_this/models/decision_template.dart';
import 'package:score_this/repositories/decision_repository.dart';
import 'package:score_this/screens/batch_result_screen.dart';
import 'package:score_this/screens/result_screen.dart';
import 'package:score_this/screens/run_decision_screen.dart';
import 'package:score_this/services/gemini_decisions_service.dart';
import 'package:score_this/services/image_input_service.dart';
import 'package:score_this/services/supabase_auth_service.dart';

// Two distinct valid 1x1 PNG images.
final Uint8List _pngA = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=',
);
final Uint8List _pngB = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
);

class _SignedInAuthService extends SupabaseAuthService {
  @override
  bool get isConfigured => true;

  @override
  SupabaseAuthUser? get currentUser => const SupabaseAuthUser(
        id: 'google-user-multi',
        email: 'multi@gmail.com',
      );

  @override
  Stream<SupabaseAuthUser?> get authStateChanges =>
      const Stream<SupabaseAuthUser?>.empty();
}

class _FakeImageInputService extends ImageInputService {
  final List<PickedImageData> galleryBatch;

  _FakeImageInputService({required this.galleryBatch});

  @override
  Future<List<PickedImageData>> pickMultipleFromGallery() async => galleryBatch;

  @override
  Future<Uint8List> createHistoryPreviewBytes(Uint8List bytes) async => bytes;
}

class _FakeDecisionRepository implements DecisionRepository {
  final List<DecisionOutcome> savedOutcomes = <DecisionOutcome>[];

  @override
  String get storageLabel => 'Fake';

  @override
  Future<void> clearHistory() async => savedOutcomes.clear();

  @override
  Future<void> deleteOutcome(String outcomeId) async {
    savedOutcomes.removeWhere((o) => o.id == outcomeId);
  }

  @override
  Future<void> deleteTemplate(String templateId) async {}

  @override
  Future<List<DecisionOutcome>> getHistory({int limit = 50}) async =>
      List<DecisionOutcome>.from(savedOutcomes);

  @override
  Future<List<DecisionTemplate>> getTemplates() async =>
      const <DecisionTemplate>[];

  @override
  Future<void> saveOutcome(DecisionOutcome outcome) async {
    savedOutcomes.add(outcome);
  }

  @override
  Future<void> saveTemplate(DecisionTemplate template) async {}
}

void main() {
  testWidgets(
    'selecting multiple images shows popup notice and runs decision separately for each image',
    (tester) async {
      final sentImagePayloads = <String>[];
      var callIndex = 0;

      final mockClient = MockClient((request) async {
        callIndex++;
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        final inputBlocks = body['input'] as List<dynamic>;
        final imgData =
            (inputBlocks.first as Map<String, dynamic>)['data'] as String;
        sentImagePayloads.add(imgData);

        final criteria = ((body['questions']
            as Map<String, dynamic>)['decision']['criteria']
            as Map<String, dynamic>);
        final keys = criteria.keys.toList();

        // Return different winning options for image 1 vs image 2.
        final probs = callIndex == 1
            ? <String, double>{keys[0]: 0.72, keys[1]: 0.28}
            : <String, double>{keys[0]: 0.35, keys[1]: 0.65};
        final winnerKey = callIndex == 1 ? keys[0] : keys[1];

        return http.Response(
          jsonEncode(<String, dynamic>{
            'model': 'gemini-decision-1',
            'answers': <String, dynamic>{
              'decision': <String, dynamic>{
                'type': 'choice',
                'choice': winnerKey,
                'probabilities': probs,
                'confidence': 0.85,
              },
            },
          }),
          200,
        );
      });

      final repo = _FakeDecisionRepository();
      final service = GeminiDecisionsService(
        apiKey: 'test-key',
        httpClient: mockClient,
      );
      final imageService = _FakeImageInputService(
        galleryBatch: <PickedImageData>[
          PickedImageData(bytes: _pngA, fileName: 'photo_1.png'),
          PickedImageData(bytes: _pngB, fileName: 'photo_2.png'),
        ],
      );
      final template = DecisionTemplate(
        id: 'tpl_multi_img',
        name: 'Outfit Check',
        prompt: 'Is this formal or casual?',
        mediaType: MediaType.image,
        questionType: QuestionType.multipleChoice,
        options: const <String>['Formal', 'Casual'],
      );

      await tester.pumpWidget(
        MaterialApp(
          home: RunDecisionScreen(
            template: template,
            repository: repo,
            decisionsService: service,
            imageInputService: imageService,
            authService: _SignedInAuthService(),
            onOpenApiSettings: () async {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Tap Gallery to load 2 images.
      final galleryButton = find.text('Gallery');
      await tester.ensureVisible(galleryButton);
      await tester.tap(galleryButton);
      await tester.pumpAndSettle();

      // Pop-up message informs the user that the model will run separately for each image.
      expect(find.text('Multiple Images Selected'), findsOneWidget);
      expect(
        find.textContaining('run separately for each image'),
        findsOneWidget,
      );

      // Dismiss pop-up.
      await tester.tap(find.byKey(const Key('multi_image_notice_ok_button')));
      await tester.pumpAndSettle();

      // Multi-image controls & button label are displayed.
      expect(find.text('1 / 2'), findsOneWidget);
      expect(find.byKey(const Key('picked_image_thumb_0')), findsOneWidget);
      expect(find.byKey(const Key('picked_image_thumb_1')), findsOneWidget);
      expect(find.text('Decide Separately (2 images)'), findsOneWidget);

      // Run decision -> evaluates image 1 and image 2 in two separate API calls.
      await tester.tap(find.text('Decide Separately (2 images)'));
      await tester.pumpAndSettle();

      expect(sentImagePayloads.length, equals(2));
      expect(sentImagePayloads[0], equals(base64Encode(_pngA)));
      expect(sentImagePayloads[1], equals(base64Encode(_pngB)));
      expect(repo.savedOutcomes.length, equals(2));

      // BatchResultScreen displays separate results for Image 1 and Image 2.
      expect(find.byType(BatchResultScreen), findsOneWidget);
      expect(find.text('2 Separate Decisions'), findsOneWidget);
      expect(find.text('Image 1'), findsOneWidget);
      expect(find.text('Formal • 72%'), findsWidgets);

      final image2Card = find.byKey(const Key('batch_result_card_2'));
      await tester.scrollUntilVisible(
        image2Card,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(image2Card);
      await tester.pumpAndSettle();
      expect(find.text('Image 2'), findsOneWidget);
      expect(find.text('Casual • 65%'), findsWidgets);

      // Tapping Image 2 opens its full individual ResultScreen.
      await tester.tap(image2Card);
      await tester.pumpAndSettle();
      expect(find.byType(ResultScreen), findsOneWidget);
      expect(find.text('Casual'), findsWidgets);
    },
  );
}
