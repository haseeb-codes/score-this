import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:score_this/main.dart';
import 'package:score_this/models/decision_outcome.dart';
import 'package:score_this/models/decision_template.dart';
import 'package:score_this/repositories/decision_repository.dart';
import 'package:score_this/repositories/firebase_decision_repository.dart';
import 'package:score_this/repositories/local_decision_repository.dart';
import 'package:score_this/services/app_update_service.dart';
import 'package:score_this/services/gemini_decisions_service.dart';
import 'package:score_this/services/image_input_service.dart';
import 'package:score_this/services/supabase_auth_service.dart';
import 'package:score_this/widgets/force_update_screen.dart';

void main() {
  group('AppUpdateService version & install-source rules', () {
    test('evaluates forceRequired, optionalAvailable, and upToDate accurately',
        () {
      const installed = AppVersionInfo(
        version: '0.2.0',
        buildNumber: 2,
        installSource: AppInstallSource.website,
      );

      final belowMin = AppUpdateService.evaluateUpdate(
        installed: installed,
        config: const AppReleaseConfig(
          platform: 'android',
          minSupportedVersion: '0.3.0',
          minSupportedBuild: 3,
          latestVersion: '0.3.0',
          latestBuild: 3,
          forceUpdate: false,
          updateTitle: 'Update Required',
          updateMessage: 'Please update.',
        ),
      );
      expect(belowMin.status, equals(AppUpdateStatus.forceRequired));

      final forcedOnSameVersionHigherBuild = AppUpdateService.evaluateUpdate(
        installed: installed,
        config: const AppReleaseConfig(
          platform: 'android',
          minSupportedVersion: '0.2.0',
          minSupportedBuild: 2,
          latestVersion: '0.2.0',
          latestBuild: 3,
          forceUpdate: true,
          updateTitle: 'Update Required',
          updateMessage: 'Please update.',
        ),
      );
      expect(
        forcedOnSameVersionHigherBuild.status,
        equals(AppUpdateStatus.forceRequired),
      );

      final optional = AppUpdateService.evaluateUpdate(
        installed: installed,
        config: const AppReleaseConfig(
          platform: 'android',
          minSupportedVersion: '0.2.0',
          minSupportedBuild: 2,
          latestVersion: '0.3.0',
          latestBuild: 3,
          forceUpdate: false,
          updateTitle: 'Update Available',
          updateMessage: 'New features available.',
        ),
      );
      expect(optional.status, equals(AppUpdateStatus.optionalAvailable));

      final upToDate = AppUpdateService.evaluateUpdate(
        installed: installed,
        config: const AppReleaseConfig(
          platform: 'android',
          minSupportedVersion: '0.2.0',
          minSupportedBuild: 2,
          latestVersion: '0.2.0',
          latestBuild: 2,
          forceUpdate: true,
          updateTitle: 'Update Required',
          updateMessage: 'Up to date.',
        ),
      );
      expect(upToDate.status, equals(AppUpdateStatus.upToDate));
    });

    test('selects Play Store URL for Play Store installs and Website APK URL for website installs',
        () {
      const config = AppReleaseConfig(
        platform: 'android',
        minSupportedVersion: '0.3.0',
        minSupportedBuild: 3,
        latestVersion: '0.3.0',
        latestBuild: 3,
        forceUpdate: true,
        updateTitle: 'Update Required',
        updateMessage: 'Update now.',
        playStoreUrl:
            'https://play.google.com/store/apps/details?id=com.scorethis.app',
        websiteDownloadUrl: 'https://score-it.example.com/score-it.apk',
      );

      final playResult = AppUpdateService.evaluateUpdate(
        installed: const AppVersionInfo(
          version: '0.2.0',
          buildNumber: 2,
          installSource: AppInstallSource.playStore,
        ),
        config: config,
      );
      expect(playResult.primaryDownloadUrl, equals(config.playStoreUrl));
      expect(playResult.primaryButtonLabel, equals('Update on Google Play'));
      expect(
        playResult.secondaryDownloadUrl,
        equals(config.websiteDownloadUrl),
      );

      final websiteResult = AppUpdateService.evaluateUpdate(
        installed: const AppVersionInfo(
          version: '0.2.0',
          buildNumber: 2,
          installSource: AppInstallSource.website,
        ),
        config: config,
      );
      expect(
        websiteResult.primaryDownloadUrl,
        equals(config.websiteDownloadUrl),
      );
      expect(websiteResult.primaryButtonLabel, equals('Download Latest APK'));
      expect(websiteResult.secondaryDownloadUrl, equals(config.playStoreUrl));
    });
  });

  group('ScoreThisApp Force Update Gate', () {
    testWidgets(
      'blocks app behind ForceUpdateScreen when update is required, opens website APK link, and unlocks when requirement clears',
      (tester) async {
        final launchedUris = <Uri>[];
        var currentConfig = const AppReleaseConfig(
          platform: 'android',
          minSupportedVersion: '0.3.0',
          minSupportedBuild: 3,
          latestVersion: '0.3.0',
          latestBuild: 3,
          forceUpdate: true,
          updateTitle: 'New Version Required',
          updateMessage: 'Update to get the latest features.',
          releaseNotes: '- New scoring templates\n- Faster image analysis',
          playStoreUrl:
              'https://play.google.com/store/apps/details?id=com.scorethis.app',
          websiteDownloadUrl: 'https://score-it.example.com/score-it.apk',
        );

        final updateService = AppUpdateService(
          versionInfoProvider: () async => const AppVersionInfo(
            version: '0.2.0',
            buildNumber: 2,
            installSource: AppInstallSource.website,
          ),
          configFetcher: (_) async => currentConfig,
          urlLauncher: (uri) async {
            launchedUris.add(uri);
            return true;
          },
        );

        final fakeAuth = _FakeAuthService();

        await tester.pumpWidget(
          ScoreThisApp(
            localRepository: _FakeLocalDecisionRepository(),
            firebaseRepository: FirebaseDecisionRepository(),
            authService: fakeAuth,
            appUpdateService: updateService,
            initialStorageMode: StorageMode.local,
            decisionsService: GeminiDecisionsService(apiKey: 'test-key'),
            imageInputService: ImageInputService(),
          ),
        );
        await tester.pumpAndSettle();

        // App is locked behind ForceUpdateScreen.
        expect(find.byType(ForceUpdateScreen), findsOneWidget);
        expect(find.text('New Version Required'), findsOneWidget);
        expect(find.text('Download Latest APK'), findsOneWidget);
        expect(find.text('Or Update on Google Play'), findsOneWidget);
        expect(find.textContaining('New scoring templates'), findsOneWidget);

        // Primary button opens website APK URL; secondary opens Play Store URL.
        await tester.tap(find.byKey(const Key('force_update_primary_button')));
        await tester.pumpAndSettle();
        expect(
          launchedUris.last.toString(),
          equals('https://score-it.example.com/score-it.apk'),
        );

        await tester.tap(find.byKey(const Key('force_update_secondary_button')));
        await tester.pumpAndSettle();
        expect(
          launchedUris.last.toString(),
          equals(
            'https://play.google.com/store/apps/details?id=com.scorethis.app',
          ),
        );

        // Once server config no longer requires update, tapping Check Again unlocks Home.
        currentConfig = const AppReleaseConfig(
          platform: 'android',
          minSupportedVersion: '0.2.0',
          minSupportedBuild: 2,
          latestVersion: '0.2.0',
          latestBuild: 2,
          forceUpdate: false,
          updateTitle: 'Update Required',
          updateMessage: 'Up to date.',
        );
        await tester.tap(find.byKey(const Key('force_update_retry_button')));
        await tester.pumpAndSettle();

        expect(find.byType(ForceUpdateScreen), findsNothing);
        expect(find.text('Face Score & Analysis'), findsOneWidget);

        await fakeAuth.dispose();
      },
    );

    testWidgets(
      'shows dismissible dialog for optional updates',
      (tester) async {
        final updateService = AppUpdateService(
          versionInfoProvider: () async => const AppVersionInfo(
            version: '0.2.0',
            buildNumber: 2,
            installSource: AppInstallSource.playStore,
          ),
          configFetcher: (_) async => const AppReleaseConfig(
            platform: 'android',
            minSupportedVersion: '0.2.0',
            minSupportedBuild: 2,
            latestVersion: '0.2.1',
            latestBuild: 3,
            forceUpdate: false,
            updateTitle: 'Update Available',
            updateMessage: 'A new minor update is available.',
            playStoreUrl:
                'https://play.google.com/store/apps/details?id=com.scorethis.app',
          ),
          urlLauncher: (_) async => true,
        );

        final fakeAuth = _FakeAuthService();

        await tester.pumpWidget(
          ScoreThisApp(
            localRepository: _FakeLocalDecisionRepository(),
            firebaseRepository: FirebaseDecisionRepository(),
            authService: fakeAuth,
            appUpdateService: updateService,
            initialStorageMode: StorageMode.local,
            decisionsService: GeminiDecisionsService(apiKey: 'test-key'),
            imageInputService: ImageInputService(),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(ForceUpdateScreen), findsNothing);
        expect(find.text('Update Available'), findsOneWidget);
        expect(find.text('Update on Google Play'), findsOneWidget);

        await tester.tap(find.byKey(const Key('optional_update_later_button')));
        await tester.pumpAndSettle();

        expect(find.text('Update Available'), findsNothing);
        expect(find.text('Face Score & Analysis'), findsOneWidget);

        await fakeAuth.dispose();
      },
    );
  });
}

class _FakeAuthService extends SupabaseAuthService {
  final StreamController<SupabaseAuthUser?> _controller =
      StreamController<SupabaseAuthUser?>.broadcast();

  @override
  bool get isConfigured => true;

  @override
  SupabaseAuthUser? get currentUser => null;

  @override
  Stream<SupabaseAuthUser?> get authStateChanges => _controller.stream;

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
