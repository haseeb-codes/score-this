import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:score_this/main.dart';
import 'package:score_this/models/decision_outcome.dart';
import 'package:score_this/models/decision_template.dart';
import 'package:score_this/repositories/decision_repository.dart';
import 'package:score_this/repositories/firebase_decision_repository.dart';
import 'package:score_this/repositories/local_decision_repository.dart';
import 'package:score_this/screens/auth_screen.dart';
import 'package:score_this/screens/batch_result_screen.dart';
import 'package:score_this/screens/image_crop_screen.dart';
import 'package:score_this/screens/result_screen.dart';
import 'package:score_this/screens/run_decision_screen.dart';
import 'package:score_this/services/gemini_decisions_service.dart';
import 'package:score_this/services/image_input_service.dart';
import 'package:score_this/services/supabase_auth_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show SignOutScope;

final Uint8List _pngA = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=',
);
final Uint8List _pngB = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
);

GeminiDecisionsService _buildMockDecisionsService({
  List<Map<String, dynamic>>? capturedRequests,
}) {
  final mockClient = MockClient((request) async {
    final body = jsonDecode(request.body) as Map<String, dynamic>;
    capturedRequests?.add(body);
    final questions = body['questions'] as Map<String, dynamic>;
    final answers = <String, dynamic>{};
    for (final entry in questions.entries) {
      final qBody = entry.value as Map<String, dynamic>;
      if (qBody['type'] == 'noul') {
        answers[entry.key] = <String, dynamic>{
          'type': 'noul',
          'noul': 0.80,
          'confidence': 0.90,
        };
      } else {
        final criteria = qBody['criteria'] as Map<String, dynamic>;
        final keys = criteria.keys.toList();
        answers[entry.key] = <String, dynamic>{
          'type': 'choice',
          'choice': keys.first,
          'probabilities': <String, double>{
            for (var i = 0; i < keys.length; i++)
              keys[i]: i == 0 ? 0.75 : (0.25 / (keys.length - 1)),
          },
          'confidence': 0.88,
        };
      }
    }

    return http.Response(
      jsonEncode(<String, dynamic>{
        'model': 'gemini-decision-1',
        'answers': answers,
      }),
      200,
    );
  });

  return GeminiDecisionsService(
    apiKey: 'test-key',
    httpClient: mockClient,
  );
}

DecisionTemplate _buildImageTemplateWithSample() {
  return DecisionTemplate(
    id: 'tpl_img_sample',
    name: 'Face Vibe Check',
    prompt: 'Is this photo studio quality?',
    mediaType: MediaType.image,
    questionType: QuestionType.multipleChoice,
    options: const <String>['Studio Quality', 'Casual Snap'],
    sampleImageAssets: const <String>[
      'assets/template_samples/face_analysis.jpg',
    ],
  );
}

void main() {
  group('Image Decision Gmail Auth Gate', () {
    testWidgets(
      'guest can run an image decision on a sample image without signing in',
      (tester) async {
        final fakeAuth = _FakeAuthService();
        final fakeImageService = _SpyImageInputService();
        final repo = _FakeLocalDecisionRepository();
        final requests = <Map<String, dynamic>>[];
        final decisionsService =
            _buildMockDecisionsService(capturedRequests: requests);

        await tester.pumpWidget(
          MaterialApp(
            home: RunDecisionScreen(
              template: _buildImageTemplateWithSample(),
              repository: repo,
              decisionsService: decisionsService,
              imageInputService: fakeImageService,
              authService: fakeAuth,
              onOpenApiSettings: () async {},
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('decision_photo_signin_hint')),
          findsOneWidget,
        );

        // Tap built-in sample image (no login required).
        await tester.tap(find.byKey(const Key('sample_photo_option_0')));
        await tester.pumpAndSettle();

        expect(find.byType(AuthScreen), findsNothing);
        expect(find.byKey(const Key('run_decision_picked_image')), findsOneWidget);
        expect(find.textContaining('Sample • JPEG'), findsOneWidget);

        // Run decision on sample image without signing in.
        await tester.tap(find.text('Score It'));
        await tester.pumpAndSettle();

        expect(requests.length, equals(1));
        expect(find.byType(ResultScreen), findsOneWidget);
        expect(fakeImageService.cameraCalls, equals(0));
        expect(fakeImageService.galleryCalls, equals(0));

        await fakeAuth.dispose();
      },
    );

    testWidgets(
      'guest tapping Camera or Gallery is prompted to log in with Gmail and picker is not called on cancel',
      (tester) async {
        final fakeAuth = _FakeAuthService();
        final fakeImageService = _SpyImageInputService();
        final repo = _FakeLocalDecisionRepository();

        await tester.pumpWidget(
          MaterialApp(
            home: RunDecisionScreen(
              template: _buildImageTemplateWithSample(),
              repository: repo,
              decisionsService: _buildMockDecisionsService(),
              imageInputService: fakeImageService,
              authService: fakeAuth,
              onOpenApiSettings: () async {},
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Tap Camera -> opens AuthScreen with Gmail prompt, never calls camera.
        await tester.tap(find.byKey(const Key('decision_camera_button')));
        await tester.pumpAndSettle();

        expect(find.byType(AuthScreen), findsOneWidget);
        expect(find.textContaining('Gmail'), findsWidgets);
        expect(fakeImageService.cameraCalls, equals(0));

        // Dismiss sign-in -> returns to RunDecisionScreen without calling camera.
        await tester.tap(find.byKey(const Key('auth_skip_button')));
        await tester.pumpAndSettle();
        expect(find.byType(AuthScreen), findsNothing);
        expect(fakeImageService.cameraCalls, equals(0));

        // Tap Gallery -> opens AuthScreen, never calls gallery.
        await tester.tap(find.byKey(const Key('decision_gallery_button')));
        await tester.pumpAndSettle();

        expect(find.byType(AuthScreen), findsOneWidget);
        expect(find.textContaining('Gallery'), findsOneWidget);
        expect(fakeImageService.galleryCalls, equals(0));

        // Dismiss sign-in -> gallery remains uncalled.
        await tester.tap(find.byKey(const Key('auth_skip_button')));
        await tester.pumpAndSettle();
        expect(fakeImageService.galleryCalls, equals(0));

        await fakeAuth.dispose();
      },
    );

    testWidgets(
      'guest with sample image attached is still prompted for Gmail when tapping Add Camera or Add Gallery',
      (tester) async {
        final fakeAuth = _FakeAuthService();
        final fakeImageService = _SpyImageInputService();
        final repo = _FakeLocalDecisionRepository();

        await tester.pumpWidget(
          MaterialApp(
            home: RunDecisionScreen(
              template: _buildImageTemplateWithSample(),
              repository: repo,
              decisionsService: _buildMockDecisionsService(),
              imageInputService: fakeImageService,
              authService: fakeAuth,
              onOpenApiSettings: () async {},
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Select sample photo first.
        await tester.tap(find.byKey(const Key('sample_photo_option_0')));
        await tester.pumpAndSettle();

        // Tapping Add Camera requires Gmail login.
        final addCamera = find.byKey(const Key('decision_add_camera_button'));
        await tester.ensureVisible(addCamera);
        await tester.tap(addCamera);
        await tester.pumpAndSettle();

        expect(find.byType(AuthScreen), findsOneWidget);
        expect(fakeImageService.cameraCalls, equals(0));
        await tester.tap(find.byKey(const Key('auth_skip_button')));
        await tester.pumpAndSettle();

        // Tapping Add Gallery requires Gmail login.
        final addGallery = find.byKey(const Key('decision_add_gallery_button'));
        await tester.ensureVisible(addGallery);
        await tester.tap(addGallery);
        await tester.pumpAndSettle();

        expect(find.byType(AuthScreen), findsOneWidget);
        expect(fakeImageService.galleryCalls, equals(0));

        await fakeAuth.dispose();
      },
    );

    testWidgets(
      'guest tapping Gallery then signing in with Gmail unlocks gallery and runs decision',
      (tester) async {
        final fakeAuth = _FakeAuthService();
        final fakeImageService = _SpyImageInputService(
          galleryBatch: <PickedImageData>[
            PickedImageData(bytes: _pngA, fileName: 'gallery_1.png'),
            PickedImageData(bytes: _pngB, fileName: 'gallery_2.png'),
          ],
        );
        final repo = _FakeLocalDecisionRepository();
        final requests = <Map<String, dynamic>>[];

        await tester.pumpWidget(
          MaterialApp(
            home: RunDecisionScreen(
              template: _buildImageTemplateWithSample(),
              repository: repo,
              decisionsService:
                  _buildMockDecisionsService(capturedRequests: requests),
              imageInputService: fakeImageService,
              authService: fakeAuth,
              onOpenApiSettings: () async {},
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Tap Gallery -> AuthScreen appears.
        await tester.tap(find.byKey(const Key('decision_gallery_button')));
        await tester.pumpAndSettle();
        expect(find.byType(AuthScreen), findsOneWidget);
        expect(fakeImageService.galleryCalls, equals(0));

        // Sign in with Google/Gmail -> AuthScreen closes and gallery picker runs.
        await tester.tap(find.byKey(const Key('auth_google_button')));
        await tester.pumpAndSettle();

        expect(find.byType(AuthScreen), findsNothing);
        expect(fakeImageService.galleryCalls, equals(1));

        // Dismiss multi-image popup and run decision.
        expect(find.text('Multiple Images Selected'), findsOneWidget);
        await tester.tap(find.byKey(const Key('multi_image_notice_ok_button')));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Decide Separately (2 images)'));
        await tester.pumpAndSettle();

        expect(requests.length, equals(2));
        expect(find.byType(BatchResultScreen), findsOneWidget);

        await fakeAuth.dispose();
      },
    );

    testWidgets(
      'signing out after picking gallery images blocks running decision until signed back in',
      (tester) async {
        final fakeAuth = _FakeAuthService(
          initialUser: const SupabaseAuthUser(
            id: 'google-user-1',
            email: 'signedin@gmail.com',
          ),
        );
        final fakeImageService = _SpyImageInputService(
          galleryBatch: <PickedImageData>[
            PickedImageData(bytes: _pngA, fileName: 'gallery_1.png'),
            PickedImageData(bytes: _pngB, fileName: 'gallery_2.png'),
          ],
        );
        final repo = _FakeLocalDecisionRepository();
        final requests = <Map<String, dynamic>>[];

        await tester.pumpWidget(
          MaterialApp(
            home: RunDecisionScreen(
              template: _buildImageTemplateWithSample(),
              repository: repo,
              decisionsService:
                  _buildMockDecisionsService(capturedRequests: requests),
              imageInputService: fakeImageService,
              authService: fakeAuth,
              onOpenApiSettings: () async {},
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Signed-in user picks from gallery without login prompt.
        await tester.tap(find.byKey(const Key('decision_gallery_button')));
        await tester.pumpAndSettle();
        expect(find.byType(AuthScreen), findsNothing);
        expect(fakeImageService.galleryCalls, equals(1));
        await tester.tap(find.byKey(const Key('multi_image_notice_ok_button')));
        await tester.pumpAndSettle();

        // Session is revoked / signed out before tapping Decide.
        await fakeAuth.signOut();
        await tester.pumpAndSettle();

        await tester.tap(find.text('Decide Separately (2 images)'));
        await tester.pumpAndSettle();

        // Decision is blocked and AuthScreen is shown.
        expect(requests, isEmpty);
        expect(find.byType(AuthScreen), findsOneWidget);

        await fakeAuth.dispose();
      },
    );

    testWidgets(
      'ScoreThisApp keeps user on RunDecisionScreen after Gmail login from Gallery gate (no double-pop)',
      (tester) async {
        final fakeAuth = _FakeAuthService();
        final fakeLocal = _FakeLocalDecisionRepository();
        final fakeImageService = _SpyImageInputService(
          galleryBatch: <PickedImageData>[
            PickedImageData(bytes: _pngA, fileName: 'photo_1.png'),
            PickedImageData(bytes: _pngB, fileName: 'photo_2.png'),
          ],
        );

        await tester.pumpWidget(
          ScoreThisApp(
            localRepository: fakeLocal,
            firebaseRepository: FirebaseDecisionRepository(),
            authService: fakeAuth,
            initialStorageMode: StorageMode.local,
            decisionsService: _buildMockDecisionsService(),
            imageInputService: fakeImageService,
          ),
        );
        await tester.pumpAndSettle();

        // Open Face Score & Analysis template from Home.
        await tester.tap(find.text('Face Score & Analysis'));
        await tester.pumpAndSettle();
        expect(find.byType(RunDecisionScreen), findsOneWidget);

        // Tap Gallery as guest -> opens AuthScreen.
        await tester.tap(find.byKey(const Key('decision_gallery_button')));
        await tester.pumpAndSettle();
        expect(find.byType(AuthScreen), findsOneWidget);

        // Complete Gmail login -> returns to RunDecisionScreen (NOT Home) and opens gallery.
        await tester.tap(find.byKey(const Key('auth_google_button')));
        await tester.pumpAndSettle();

        expect(find.byType(AuthScreen), findsNothing);
        expect(find.byType(RunDecisionScreen), findsOneWidget);
        expect(fakeImageService.galleryCalls, equals(1));
        expect(find.text('Multiple Images Selected'), findsOneWidget);

        await fakeAuth.dispose();
      },
    );

    testWidgets(
      'signed-in Gmail user can capture from Camera directly without login prompt',
      (tester) async {
        final fakeAuth = _FakeAuthService(
          initialUser: const SupabaseAuthUser(
            id: 'google-user-cam',
            email: 'camera@gmail.com',
          ),
        );
        final fakeImageService = _SpyImageInputService(
          cameraImage: PickedImageData(bytes: _pngA, fileName: 'cam.png'),
        );
        final repo = _FakeLocalDecisionRepository();

        await tester.pumpWidget(
          MaterialApp(
            home: RunDecisionScreen(
              template: _buildImageTemplateWithSample(),
              repository: repo,
              decisionsService: _buildMockDecisionsService(),
              imageInputService: fakeImageService,
              authService: fakeAuth,
              onOpenApiSettings: () async {},
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('decision_photo_signin_hint')),
          findsNothing,
        );

        await tester.tap(find.byKey(const Key('decision_camera_button')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));

        expect(find.byType(AuthScreen), findsNothing);
        expect(fakeImageService.cameraCalls, equals(1));
        expect(find.byType(ImageTrimScreen), findsOneWidget);

        await fakeAuth.dispose();
      },
    );

    testWidgets(
      'guest switching a text template to Photo mode must sign in with Gmail for Camera or Gallery',
      (tester) async {
        final fakeAuth = _FakeAuthService();
        final fakeImageService = _SpyImageInputService();
        final repo = _FakeLocalDecisionRepository();
        final textTemplate = DecisionTemplate(
          id: 'tpl_text_mode',
          name: 'Quick Check',
          prompt: 'Is this a good idea?',
          mediaType: MediaType.text,
          questionType: QuestionType.trueFalse,
        );

        await tester.pumpWidget(
          MaterialApp(
            home: RunDecisionScreen(
              template: textTemplate,
              repository: repo,
              decisionsService: _buildMockDecisionsService(),
              imageInputService: fakeImageService,
              authService: fakeAuth,
              onOpenApiSettings: () async {},
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Switch from Text to Photo mode.
        await tester.tap(find.text('Photo'));
        await tester.pumpAndSettle();

        // Tapping Camera prompts Gmail login.
        await tester.tap(find.byKey(const Key('decision_camera_button')));
        await tester.pumpAndSettle();

        expect(find.byType(AuthScreen), findsOneWidget);
        expect(fakeImageService.cameraCalls, equals(0));

        await fakeAuth.dispose();
      },
    );
  });
}

class _SpyImageInputService extends ImageInputService {
  final PickedImageData? cameraImage;
  final List<PickedImageData> galleryBatch;
  int cameraCalls = 0;
  int galleryCalls = 0;

  _SpyImageInputService({
    this.cameraImage,
    this.galleryBatch = const <PickedImageData>[],
  });

  @override
  Future<PickedImageData?> captureFromCamera() async {
    cameraCalls++;
    return cameraImage;
  }

  @override
  Future<List<PickedImageData>> pickMultipleFromGallery() async {
    galleryCalls++;
    return galleryBatch;
  }

  @override
  Future<Uint8List> createHistoryPreviewBytes(Uint8List bytes) async => bytes;
}

class _FakeAuthService extends SupabaseAuthService {
  final StreamController<SupabaseAuthUser?> _controller =
      StreamController<SupabaseAuthUser?>.broadcast();
  SupabaseAuthUser? _user;

  _FakeAuthService({SupabaseAuthUser? initialUser}) : _user = initialUser;

  @override
  bool get isConfigured => true;

  @override
  SupabaseAuthUser? get currentUser => _user;

  @override
  Stream<SupabaseAuthUser?> get authStateChanges => _controller.stream;

  @override
  Future<bool> signInWithGoogle() async {
    _user = const SupabaseAuthUser(
      id: 'google-user-123',
      email: 'user@gmail.com',
    );
    _controller.add(_user);
    return true;
  }

  @override
  Future<void> signOut({SignOutScope scope = SignOutScope.local}) async {
    _user = null;
    _controller.add(null);
  }

  Future<void> dispose() => _controller.close();
}

class _FakeLocalDecisionRepository extends LocalDecisionRepository {
  final List<DecisionTemplate> _templates =
      DecisionRepository.buildStarterTemplates();
  final List<DecisionOutcome> _history = <DecisionOutcome>[];
  StorageMode _mode = StorageMode.local;
  ThemeMode _themeMode = ThemeMode.light;
  String? _customApiKey;

  @override
  StorageMode getSavedStorageMode() => _mode;

  @override
  Future<void> setSavedStorageMode(StorageMode mode) async => _mode = mode;

  @override
  ThemeMode getSavedThemeMode() => _themeMode;

  @override
  Future<void> setSavedThemeMode(ThemeMode mode) async => _themeMode = mode;

  @override
  String? getCustomApiKey() => _customApiKey;

  @override
  Future<void> setCustomApiKey(String? apiKey) async => _customApiKey = apiKey;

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
  Future<List<DecisionOutcome>> getHistory({int limit = 50}) async =>
      List<DecisionOutcome>.from(_history);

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
  Future<void> clearHistory() async => _history.clear();
}
