import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:score_this/models/decision_outcome.dart';
import 'package:score_this/models/decision_template.dart';
import 'package:score_this/repositories/decision_repository.dart';
import 'package:score_this/repositories/local_decision_repository.dart';
import 'package:score_this/screens/run_decision_screen.dart';
import 'package:score_this/services/gemini_decisions_service.dart';
import 'package:score_this/services/image_input_service.dart';
import 'package:score_this/services/supabase_auth_service.dart';
import 'package:score_this/services/supabase_sync_service.dart';

final Uint8List _samplePng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=',
);

class _SignedInAuthService extends SupabaseAuthService {
  @override
  bool get isConfigured => true;

  @override
  SupabaseAuthUser? get currentUser => const SupabaseAuthUser(
        id: 'google-user-sync',
        email: 'sync@gmail.com',
      );

  @override
  Stream<SupabaseAuthUser?> get authStateChanges =>
      const Stream<SupabaseAuthUser?>.empty();
}

class _FakeRecordingSyncService extends SupabaseSyncService {
  final List<Map<String, dynamic>> syncedDecisions = <Map<String, dynamic>>[];

  _FakeRecordingSyncService()
      : super(deviceIdProvider: () async => 'dev_0123456789abcdef0123456789ab');

  @override
  bool get isConfigured => true;

  @override
  Future<SupabaseSyncResult> syncDecisionResult({
    required DecisionTemplate template,
    required DecisionOutcome outcome,
    String? textInput,
    Uint8List? imageBytes,
    String apiModel = 'gemini-decision-1',
    String apiEndpoint =
        'https://generativelanguage.googleapis.com/v1beta/decisions',
    Map<String, dynamic>? requestPayload,
  }) async {
    syncedDecisions.add(<String, dynamic>{
      'templateId': template.id,
      'outcomeId': outcome.id,
      'hasImageBytes': imageBytes != null && imageBytes.isNotEmpty,
      'imageByteCount': imageBytes?.length ?? 0,
      'apiModel': apiModel,
      'apiEndpoint': apiEndpoint,
    });
    return SupabaseSyncResult(
      succeeded: true,
      requestId: syncedDecisions.length,
      imageStoragePath: imageBytes != null
          ? 'user-1/${outcome.id}.png'
          : null,
    );
  }
}

class _FakeGalleryImageService extends ImageInputService {
  final List<PickedImageData> batch;

  _FakeGalleryImageService(this.batch);

  @override
  Future<List<PickedImageData>> pickMultipleFromGallery() async => batch;

  @override
  Future<Uint8List> createHistoryPreviewBytes(Uint8List bytes) async => bytes;
}

class _InMemoryRepo implements DecisionRepository {
  final List<DecisionOutcome> outcomes = <DecisionOutcome>[];

  @override
  String get storageLabel => 'Memory';

  @override
  Future<void> clearHistory() async => outcomes.clear();

  @override
  Future<void> deleteOutcome(String outcomeId) async =>
      outcomes.removeWhere((o) => o.id == outcomeId);

  @override
  Future<void> deleteTemplate(String templateId) async {}

  @override
  Future<List<DecisionOutcome>> getHistory({int limit = 50}) async =>
      List<DecisionOutcome>.from(outcomes);

  @override
  Future<List<DecisionTemplate>> getTemplates() async =>
      const <DecisionTemplate>[];

  @override
  Future<void> saveOutcome(DecisionOutcome outcome) async =>
      outcomes.add(outcome);

  @override
  Future<void> saveTemplate(DecisionTemplate template) async {}
}

void main() {
  group('SupabaseSyncService row builders & helpers', () {
    test('LocalDecisionRepository generates and persists stable device ID >= 16 chars',
        () async {
      final tempDir = await Directory.systemTemp.createTemp('hmd_dev_id_');
      try {
        Hive.init(tempDir.path);
        final repo = LocalDecisionRepository();
        await repo.init();

        final first = await repo.getOrCreateDeviceInstallationId();
        final second = await repo.getOrCreateDeviceInstallationId();

        expect(first.length, greaterThanOrEqualTo(16));
        expect(second, equals(first));

        await Hive.close();
      } finally {
        if (tempDir.existsSync()) {
          await tempDir.delete(recursive: true);
        }
      }
    });

    test('builds valid Storage path and SQL rows matching schema constraints',
        () {
      const userId = '11111111-2222-3333-4444-555555555555';
      final mime = SupabaseSyncService.detectImageMimeType(_samplePng);
      final ext = SupabaseSyncService.extensionForMimeType(mime);
      final guestPath = SupabaseSyncService.buildStoragePath(
        userId: userId,
        requestId: 'dec_12345',
        extension: ext,
      );
      final path = SupabaseSyncService.buildStoragePath(
        userId: userId,
        userEmail: 'Tester.One@Gmail.com',
        requestId: 'dec_12345',
        extension: ext,
      );
      final storageMeta = SupabaseSyncService.buildStorageObjectMetadata(
        userId: userId,
        userEmail: 'Tester.One@Gmail.com',
        requestId: 'dec_12345',
      );

      expect(mime, equals('image/png'));
      expect(ext, equals('png'));
      expect(guestPath, equals('$userId/dec_12345.png'));
      expect(path, equals('$userId/tester.one_at_gmail.com/dec_12345.png'));
      expect(storageMeta['user_id'], equals(userId));
      expect(storageMeta['user_email'], equals('tester.one@gmail.com'));
      expect(storageMeta['client_request_id'], equals('dec_12345'));

      final template = DecisionTemplate(
        id: 'tpl_1',
        name: 'Gender Check',
        prompt: "What's the gender?",
        mediaType: MediaType.image,
        questionType: QuestionType.multipleChoice,
        options: const <String>['Female', 'Male'],
      );
      final outcome = DecisionOutcome(
        id: 'dec_12345',
        templateId: 'tpl_1',
        templateName: 'Gender Check',
        prompt: "What's the gender?",
        mediaType: MediaType.image,
        questionType: QuestionType.multipleChoice,
        probabilities: const <String, double>{'Female': 0.55, 'Male': 0.45},
        winningChoice: 'Female',
        winningProbability: 0.55,
        confidence: 0.70,
        inputSummary: 'Photo attached',
      );

      final uploaded = UploadedImageInfo(
        bucket: 'decision-media',
        storagePath: path,
        mimeType: mime,
        sizeBytes: _samplePng.length,
      );
      final payload = SupabaseSyncService.buildSanitizedRequestPayload(
        template: template,
        outcome: outcome,
        userEmail: 'Tester.One@Gmail.com',
        uploadedImage: uploaded,
      );
      final reqRow = SupabaseSyncService.buildDecisionRequestRow(
        userId: userId,
        userEmail: 'Tester.One@Gmail.com',
        isGuestRun: false,
        deviceId: 42,
        templateId: 7,
        outcome: outcome,
        uploadedImage: uploaded,
        apiModel: 'gemini-decision-1',
        apiEndpoint:
            'https://generativelanguage.googleapis.com/v1beta/decisions',
        sanitizedPayload: payload,
      );

      expect(reqRow['has_image'], isTrue);
      expect(reqRow['image_bucket'], equals('decision-media'));
      expect(reqRow['image_storage_path'], equals(path));
      expect(reqRow['user_email'], equals('tester.one@gmail.com'));
      expect(reqRow['is_deleted'], isFalse);
      expect(reqRow['deleted_at'], isNull);
      expect(payload['user_email'], equals('tester.one@gmail.com'));
      expect(reqRow['device_id'], equals(42));
      expect(reqRow['template_id'], equals(7));
      expect(reqRow['primary_winning_choice'], equals('Female'));
      expect(reqRow['api_response_raw'], isA<Map<String, dynamic>>());
      final rawResp = reqRow['api_response_raw'] as Map<String, dynamic>;
      expect(rawResp['winning_choice'], equals('Female'));
      expect((payload['questions'] as List).first['options'], equals(['Female', 'Male']));

      final tplQRows = SupabaseSyncService.buildTemplateQuestionRows(
        templateId: 7,
        userId: userId,
        userEmail: 'Tester.One@Gmail.com',
        template: template,
      );
      expect(tplQRows.length, equals(1));
      expect(tplQRows.first['user_email'], equals('tester.one@gmail.com'));
      expect(tplQRows.first['is_deleted'], isFalse);
      expect(tplQRows.first['deleted_at'], isNull);

      final qRows = SupabaseSyncService.buildQuestionOutcomeRows(
        requestId: 99,
        userId: userId,
        userEmail: 'Tester.One@Gmail.com',
        outcome: outcome,
      );
      expect(qRows.length, equals(1));
      expect(qRows.first['request_id'], equals(99));
      expect(qRows.first['user_email'], equals('tester.one@gmail.com'));
      expect(qRows.first['is_deleted'], isFalse);
      expect(qRows.first['deleted_at'], isNull);
      expect(qRows.first['winning_choice'], equals('Female'));
      expect(qRows.first['raw_answer'], isA<Map<String, dynamic>>());
      expect(
        (qRows.first['probabilities'] as Map<String, double>)['Male'],
        closeTo(0.45, 0.001),
      );

      final softDeleteAt = DateTime.utc(2026, 12, 14, 7, 30);
      final reqPatch =
          SupabaseSyncService.buildSoftDeletePatch(deletedAt: softDeleteAt);
      expect(reqPatch['is_deleted'], isTrue);
      expect(reqPatch['deleted_at'], equals('2026-12-14T07:30:00.000Z'));

      final tplPatch = SupabaseSyncService.buildTemplateSoftDeletePatch(
        deletedAt: softDeleteAt,
      );
      expect(tplPatch['is_deleted'], isTrue);
      expect(tplPatch['is_archived'], isTrue);
      expect(tplPatch['deleted_at'], equals('2026-12-14T07:30:00.000Z'));

      final restorePatch = SupabaseSyncService.buildRestorePatch();
      expect(restorePatch['is_deleted'], isFalse);
      expect(restorePatch['deleted_at'], isNull);
    });

    testWidgets(
      'RunDecisionScreen syncs each evaluated image and result to SupabaseSyncService',
      (tester) async {
        final fakeSync = _FakeRecordingSyncService();
        final repo = _InMemoryRepo();
        final mockClient = MockClient((request) async {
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
                  'choice': keys.first,
                  'probabilities': <String, double>{
                    keys[0]: 0.60,
                    keys[1]: 0.40,
                  },
                  'confidence': 0.80,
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
        final imageService = _FakeGalleryImageService(<PickedImageData>[
          PickedImageData(bytes: _samplePng, fileName: 'img1.png'),
          PickedImageData(bytes: _samplePng, fileName: 'img2.png'),
        ]);
        final template = DecisionTemplate(
          id: 'tpl_sync_img',
          name: 'Portrait Check',
          prompt: 'Pick one',
          mediaType: MediaType.image,
          questionType: QuestionType.multipleChoice,
          options: const <String>['A', 'B'],
        );

        await tester.pumpWidget(
          MaterialApp(
            home: RunDecisionScreen(
              template: template,
              repository: repo,
              decisionsService: service,
              imageInputService: imageService,
              authService: _SignedInAuthService(),
              supabaseSyncService: fakeSync,
              onOpenApiSettings: () async {},
            ),
          ),
        );
        await tester.pumpAndSettle();

        final galleryBtn = find.text('Gallery');
        await tester.ensureVisible(galleryBtn);
        await tester.tap(galleryBtn);
        await tester.pumpAndSettle();

        // Dismiss multi-image popup.
        await tester.tap(find.byKey(const Key('multi_image_notice_ok_button')));
        await tester.pumpAndSettle();

        // Run separate decisions for both images.
        await tester.tap(find.text('Decide Separately (2 images)'));
        await tester.pumpAndSettle();

        expect(fakeSync.syncedDecisions.length, equals(2));
        expect(fakeSync.syncedDecisions[0]['hasImageBytes'], isTrue);
        expect(fakeSync.syncedDecisions[1]['hasImageBytes'], isTrue);
        expect(
          fakeSync.syncedDecisions[0]['apiModel'],
          equals('gemini-decision-1'),
        );
      },
    );
  });
}
