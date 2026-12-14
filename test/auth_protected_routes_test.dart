import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:score_this/main.dart';
import 'package:score_this/models/decision_outcome.dart';
import 'package:score_this/models/decision_template.dart';
import 'package:score_this/repositories/decision_repository.dart';
import 'package:score_this/repositories/firebase_decision_repository.dart';
import 'package:score_this/repositories/local_decision_repository.dart';
import 'package:score_this/services/gemini_decisions_service.dart';
import 'package:score_this/services/image_input_service.dart';
import 'package:score_this/services/supabase_auth_service.dart';
import 'package:score_this/widgets/auth_gate.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show SignOutScope;

void main() {
  group('Optional Google Auth & Account-Only Protected Routes', () {
    testWidgets(
      'app opens directly into Home without requiring Google sign-in',
      (tester) async {
        final fakeAuth = _FakeSupabaseAuthService();
        final fakeLocal = _FakeLocalDecisionRepository();

        await tester.pumpWidget(
          ScoreThisApp(
            localRepository: fakeLocal,
            firebaseRepository: FirebaseDecisionRepository(),
            authService: fakeAuth,
            initialStorageMode: StorageMode.local,
            decisionsService: GeminiDecisionsService(apiKey: 'test-key'),
            imageInputService: ImageInputService(),
          ),
        );
        await tester.pumpAndSettle();

        // Main app loads immediately for guests (no login gate).
        expect(find.text('Face Score & Analysis'), findsOneWidget);
        expect(find.byKey(const Key('auth_google_button')), findsNothing);
        expect(find.byKey(const Key('home_account_button')), findsOneWidget);

        await fakeAuth.dispose();
      },
    );

    testWidgets(
      'guest can optionally sign in with Google from AppBar and sign out while staying in the app',
      (tester) async {
        final fakeAuth = _FakeSupabaseAuthService();
        final fakeLocal = _FakeLocalDecisionRepository();

        await tester.pumpWidget(
          ScoreThisApp(
            localRepository: fakeLocal,
            firebaseRepository: FirebaseDecisionRepository(),
            authService: fakeAuth,
            initialStorageMode: StorageMode.local,
            decisionsService: GeminiDecisionsService(apiKey: 'test-key'),
            imageInputService: ImageInputService(),
          ),
        );
        await tester.pumpAndSettle();

        // Open optional Google Sign-In screen from AppBar account button.
        await tester.tap(find.byKey(const Key('home_account_button')));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('auth_google_button')), findsOneWidget);
        expect(find.byKey(const Key('auth_skip_button')), findsOneWidget);

        // Sign in with Google -> returns straight to Home.
        await tester.tap(find.byKey(const Key('auth_google_button')));
        await tester.pumpAndSettle();

        expect(find.text('Face Score & Analysis'), findsOneWidget);

        // Open Settings -> shows signed-in Gmail and Sign Out button.
        await tester.tap(find.byKey(const Key('home_account_button')));
        await tester.pumpAndSettle();
        expect(find.text('user@gmail.com'), findsOneWidget);

        // Sign out -> stays in the app as a guest (does NOT force login screen).
        await tester.tap(find.byKey(const Key('settings_sign_out_button')));
        await tester.pumpAndSettle();

        expect(find.text('Face Score & Analysis'), findsOneWidget);
        expect(find.byKey(const Key('auth_google_button')), findsNothing);

        await fakeAuth.dispose();
      },
    );

    testWidgets(
      'account-only protected route (/account) prompts for Google sign-in and unlocks after auth',
      (tester) async {
        final fakeAuth = _FakeSupabaseAuthService();
        final fakeLocal = _FakeLocalDecisionRepository();

        await tester.pumpWidget(
          ScoreThisApp(
            localRepository: fakeLocal,
            firebaseRepository: FirebaseDecisionRepository(),
            authService: fakeAuth,
            initialStorageMode: StorageMode.local,
            decisionsService: GeminiDecisionsService(apiKey: 'test-key'),
            imageInputService: ImageInputService(),
          ),
        );
        await tester.pumpAndSettle();

        // Attempt to open protected /account route while signed out.
        final navigator = tester.state<NavigatorState>(find.byType(Navigator));
        navigator.pushNamed(AppRoutes.account);
        await tester.pumpAndSettle();

        expect(
          find.text('Please sign in with Google to access "/account".'),
          findsOneWidget,
        );

        // Sign in with Google -> lands on /account showing user email.
        await tester.tap(find.byKey(const Key('auth_google_button')));
        await tester.pumpAndSettle();

        expect(find.text('user@gmail.com'), findsOneWidget);

        await fakeAuth.dispose();
      },
    );
  });
}

class _FakeSupabaseAuthService extends SupabaseAuthService {
  final StreamController<SupabaseAuthUser?> _controller =
      StreamController<SupabaseAuthUser?>.broadcast();
  final bool _configured;
  SupabaseAuthUser? _user;

  _FakeSupabaseAuthService({
    bool configured = true,
    SupabaseAuthUser? initialUser,
  })  : _configured = configured,
        _user = initialUser;

  @override
  bool get isConfigured => _configured;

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
