import 'dart:async';

import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';

import 'repositories/decision_repository.dart';
import 'repositories/firebase_decision_repository.dart';
import 'repositories/local_decision_repository.dart';
import 'screens/auth_screen.dart';
import 'screens/home_decide_screen.dart';
import 'services/app_update_service.dart';
import 'services/gemini_chat_service.dart';
import 'services/gemini_decisions_service.dart';
import 'services/image_input_service.dart';
import 'services/supabase_ai_proxy_service.dart';
import 'services/supabase_auth_service.dart';
import 'services/supabase_config.dart';
import 'services/supabase_sync_service.dart';
import 'widgets/auth_gate.dart';
import 'widgets/clarity_wrapper.dart';
import 'widgets/force_update_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Supabase from .env (--dart-define-from-file=.env) when configured.
  await SupabaseConfig.tryInitialize();
  final authService = SupabaseAuthService();

  // Initialize local Hive storage first so the app works offline out of the box.
  await Hive.initFlutter();
  final localRepository = LocalDecisionRepository();
  await localRepository.init();

  // Safely attempt Firebase initialization (runs offline if google-services.json
  // is not yet configured).
  final firebaseRepository = FirebaseDecisionRepository();
  final firebaseReady = await firebaseRepository.tryInitialize();

  final savedMode = localRepository.getSavedStorageMode();
  final initialMode =
      (savedMode == StorageMode.firebase && firebaseReady)
          ? StorageMode.firebase
          : StorageMode.local;
  final initialThemeMode = localRepository.getSavedThemeMode();

  final aiProxyService = SupabaseAiProxyService();
  final decisionsService = GeminiDecisionsService(
    apiKeyProvider: localRepository.getCustomApiKey,
    providerSelector: localRepository.getDecisionProvider,
    modelNameProvider: localRepository.getDecisionModel,
    aiProxyService: aiProxyService,
  );
  final chatService = GeminiChatService(
    apiKeyProvider: localRepository.getCustomChatApiKey,
    fallbackApiKeyProvider: localRepository.getCustomApiKey,
    fallbackProviderSelector: localRepository.getDecisionProvider,
    providerSelector: localRepository.getChatProvider,
    modelNameProvider: localRepository.getChatModel,
    aiProxyService: aiProxyService,
  );
  final supabaseSyncService = SupabaseSyncService(
    deviceIdProvider: localRepository.getOrCreateDeviceInstallationId,
  );
  if (supabaseSyncService.isConfigured) {
    unawaited(supabaseSyncService.ensureSessionAndDevice());
  }
  final imageInputService = ImageInputService();
  final appUpdateService = AppUpdateService();

  const clarityProjectId = 'zsu2kpdre0';

  runApp(
    buildClarityApp(
      projectId: clarityProjectId,
      app: ScoreThisApp(
        localRepository: localRepository,
        firebaseRepository: firebaseRepository,
        authService: authService,
        supabaseSyncService: supabaseSyncService,
        appUpdateService: appUpdateService,
        initialStorageMode: initialMode,
        initialThemeMode: initialThemeMode,
        decisionsService: decisionsService,
        chatService: chatService,
        imageInputService: imageInputService,
      ),
    ),
  );
}

class ScoreThisApp extends StatefulWidget {
  final LocalDecisionRepository localRepository;
  final FirebaseDecisionRepository firebaseRepository;
  final SupabaseAuthService? authService;
  final SupabaseSyncService? supabaseSyncService;
  final AppUpdateService? appUpdateService;
  final StorageMode initialStorageMode;
  final ThemeMode initialThemeMode;
  final GeminiDecisionsService decisionsService;
  final GeminiChatService? chatService;
  final ImageInputService imageInputService;

  const ScoreThisApp({
    super.key,
    required this.localRepository,
    required this.firebaseRepository,
    this.authService,
    this.supabaseSyncService,
    this.appUpdateService,
    required this.initialStorageMode,
    this.initialThemeMode = ThemeMode.light,
    required this.decisionsService,
    this.chatService,
    required this.imageInputService,
  });

  @override
  State<ScoreThisApp> createState() => _ScoreThisAppState();
}

class _ScoreThisAppState extends State<ScoreThisApp>
    with WidgetsBindingObserver {
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();
  final _RouteTrackerObserver _routeObserver = _RouteTrackerObserver();

  late final SupabaseAuthService _authService;
  late final AppUpdateService _appUpdateService;
  StreamSubscription<SupabaseAuthUser?>? _authSubscription;

  late ThemeMode _themeMode;
  SupabaseAuthUser? _currentUser;
  String? _pendingProtectedRoute;
  AppUpdateCheckResult? _forcedUpdateResult;
  bool _optionalUpdatePromptShown = false;
  bool _isCheckingUpdate = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _authService = widget.authService ?? SupabaseAuthService();
    _appUpdateService = widget.appUpdateService ?? AppUpdateService();
    _currentUser = _authService.currentUser;
    _themeMode = widget.initialThemeMode == ThemeMode.dark
        ? ThemeMode.dark
        : ThemeMode.light;

    _authSubscription = _authService.authStateChanges.listen(_onAuthChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_checkForAppUpdate());
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _authSubscription?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_checkForAppUpdate());
    }
  }

  Future<void> _checkForAppUpdate() async {
    if (_isCheckingUpdate || !_appUpdateService.isConfigured) return;
    _isCheckingUpdate = true;
    try {
      final result = await _appUpdateService.checkForUpdate();
      if (!mounted || result == null) return;

      if (result.isForceRequired) {
        setState(() => _forcedUpdateResult = result);
        return;
      }

      if (_forcedUpdateResult != null) {
        setState(() => _forcedUpdateResult = null);
      }

      if (result.isOptionalAvailable && !_optionalUpdatePromptShown) {
        _optionalUpdatePromptShown = true;
        _showOptionalUpdateDialog(result);
      }
    } finally {
      _isCheckingUpdate = false;
    }
  }

  void _showOptionalUpdateDialog(AppUpdateCheckResult result) {
    final navContext = _navigatorKey.currentContext;
    if (navContext == null || !mounted) return;
    final primaryUrl = result.primaryDownloadUrl;
    if (primaryUrl == null) return;

    showDialog<void>(
      context: navContext,
      builder: (dialogContext) => AlertDialog(
        icon: Icon(
          Icons.system_update_rounded,
          color: Theme.of(dialogContext).colorScheme.primary,
        ),
        title: Text(result.config.updateTitle),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(result.config.updateMessage),
            if (result.config.releaseNotes != null) ...[
              const SizedBox(height: 10),
              Text(
                result.config.releaseNotes!,
                style: Theme.of(dialogContext).textTheme.bodySmall,
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            key: const Key('optional_update_later_button'),
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Later'),
          ),
          FilledButton(
            key: const Key('optional_update_now_button'),
            onPressed: () {
              Navigator.of(dialogContext).pop();
              unawaited(_appUpdateService.openUpdateUrl(primaryUrl));
            },
            child: Text(result.primaryButtonLabel),
          ),
        ],
      ),
    );
  }

  void _onAuthChanged(SupabaseAuthUser? nextUser) {
    final wasSignedIn = _currentUser != null;
    final isNowSignedIn = nextUser != null;

    if (mounted) {
      setState(() => _currentUser = nextUser);
    }

    final navigator = _navigatorKey.currentState;
    if (navigator == null) return;

    if (!wasSignedIn && isNowSignedIn) {
      final sync = widget.supabaseSyncService;
      if (sync != null && sync.isConfigured) {
        sync.clearCachedSessionState();
        unawaited(_syncLocalDataAfterSignIn(sync));
      }
      if (_pendingProtectedRoute != null) {
        final targetRoute = _pendingProtectedRoute!;
        _pendingProtectedRoute = null;
        navigator.pushNamedAndRemoveUntil(targetRoute, (_) => false);
      } else if (_routeObserver.currentRouteName == AppRoutes.login) {
        if (navigator.canPop()) {
          navigator.pop();
        } else {
          navigator.pushNamedAndRemoveUntil(AppRoutes.home, (_) => false);
        }
      }
    } else if (wasSignedIn && !isNowSignedIn) {
      widget.supabaseSyncService?.clearCachedSessionState();
      _pendingProtectedRoute = null;
      // Keep guests inside the app; only leave if currently on an account-only route.
      if (AppRoutes.isProtected(_routeObserver.currentRouteName)) {
        navigator.pushNamedAndRemoveUntil(AppRoutes.home, (_) => false);
      }
    }
  }

  Future<void> _syncLocalDataAfterSignIn(SupabaseSyncService sync) async {
    try {
      final templates = await widget.localRepository.getTemplates();
      final history = await widget.localRepository.getHistory(limit: 100);
      await sync.syncAllLocalData(templates: templates, outcomes: history);
    } catch (_) {
      // Non-fatal background sync on sign-in.
    }
  }

  void _returnToHome() {
    _pendingProtectedRoute = null;
    final navigator = _navigatorKey.currentState;
    if (navigator == null) return;
    if (navigator.canPop()) {
      navigator.pop();
    } else {
      navigator.pushNamedAndRemoveUntil(AppRoutes.home, (_) => false);
    }
  }

  Future<void> _handleThemeModeChanged(ThemeMode nextMode) async {
    final normalized =
        nextMode == ThemeMode.dark ? ThemeMode.dark : ThemeMode.light;
    if (_themeMode == normalized) return;
    setState(() => _themeMode = normalized);
    await widget.localRepository.setSavedThemeMode(normalized);
  }

  int _tabIndexForRoute(String? routeName) {
    switch (routeName) {
      case AppRoutes.recent:
        return 1;
      case AppRoutes.market:
        return 2;
      case AppRoutes.templates:
      case AppRoutes.home:
      default:
        return 0;
    }
  }

  Widget _buildHomeScreen(int initialTabIndex) {
    return HomeDecideScreen(
      localRepository: widget.localRepository,
      firebaseRepository: widget.firebaseRepository,
      authService: _authService,
      supabaseSyncService: widget.supabaseSyncService,
      initialStorageMode: widget.initialStorageMode,
      decisionsService: widget.decisionsService,
      chatService: widget.chatService,
      imageInputService: widget.imageInputService,
      initialTabIndex: initialTabIndex,
      themeMode: _themeMode,
      onThemeModeChanged: _handleThemeModeChanged,
    );
  }

  Widget _buildAccountScreen(SupabaseAuthUser user) {
    return Scaffold(
      appBar: AppBar(title: const Text('Account')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.verified_user_rounded, size: 48),
                const SizedBox(height: 12),
                Text(
                  user.displayLabel,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 20),
                OutlinedButton.icon(
                  onPressed: () async {
                    await _authService.signOut();
                  },
                  icon: const Icon(Icons.logout_rounded),
                  label: const Text('Sign Out'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Route<dynamic> _onGenerateRoute(RouteSettings settings) {
    final routeName = settings.name ?? AppRoutes.home;

    // Optional Google sign-in route.
    if (routeName == AppRoutes.login) {
      if (_currentUser != null) {
        return MaterialPageRoute<void>(
          settings: const RouteSettings(name: AppRoutes.home),
          builder: (_) => _buildHomeScreen(0),
        );
      }

      return MaterialPageRoute<void>(
        settings: settings,
        builder: (_) => AuthScreen(
          authService: _authService,
          onContinueWithoutSignIn: _returnToHome,
          onAuthenticated: () {
            if (_currentUser == null && _authService.currentUser != null) {
              _onAuthChanged(_authService.currentUser);
            }
          },
        ),
      );
    }

    // Account-only protected routes (e.g., /account).
    if (AppRoutes.isProtected(routeName)) {
      if (_currentUser == null) {
        _pendingProtectedRoute = routeName;
        return MaterialPageRoute<void>(
          settings: const RouteSettings(name: AppRoutes.login),
          builder: (_) => AuthScreen(
            authService: _authService,
            redirectMessage: 'Please sign in with Google to access "$routeName".',
            onContinueWithoutSignIn: _returnToHome,
            onAuthenticated: () {
              if (_currentUser == null && _authService.currentUser != null) {
                _onAuthChanged(_authService.currentUser);
              }
            },
          ),
        );
      }

      return MaterialPageRoute<void>(
        settings: settings,
        builder: (_) => ProtectedRoute(
          authService: _authService,
          onContinueWithoutSignIn: _returnToHome,
          builder: (_, user) => _buildAccountScreen(user),
        ),
      );
    }

    // Public app routes: open directly without requiring sign-in.
    final tabIndex = _tabIndexForRoute(routeName);
    return MaterialPageRoute<void>(
      settings: settings,
      builder: (_) => _buildHomeScreen(tabIndex),
    );
  }

  ThemeData _buildTheme(Brightness brightness) {
    final isLight = brightness == Brightness.light;
    final colorScheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFF3B5BDB),
      brightness: brightness,
    );

    final scaffoldBg = isLight
        ? const Color(0xFFF5F7FB)
        : const Color(0xFF0E1117);
    final cardBg = isLight
        ? Colors.white
        : colorScheme.surfaceContainerLow;

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: scaffoldBg,
      cardTheme: CardThemeData(
        color: cardBg,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
      ),
      chipTheme: ChipThemeData(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(999),
        ),
        side: BorderSide.none,
        backgroundColor: isLight
            ? Colors.white
            : colorScheme.surfaceContainerHigh,
        selectedColor: colorScheme.primaryContainer,
        labelStyle: TextStyle(
          fontWeight: FontWeight.w600,
          color: colorScheme.onSurface,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          side: BorderSide(
            color: colorScheme.outlineVariant.withValues(alpha: 0.7),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: isLight
            ? Colors.white
            : colorScheme.surfaceContainerHigh,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(
            color: colorScheme.outlineVariant.withValues(alpha: 0.6),
          ),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(
            color: colorScheme.outlineVariant.withValues(alpha: 0.6),
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: colorScheme.primary, width: 1.6),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: isLight ? Colors.white : colorScheme.surfaceContainer,
        surfaceTintColor: Colors.transparent,
        indicatorColor: colorScheme.primaryContainer,
        elevation: 0,
        height: 68,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      ),
      dividerTheme: DividerThemeData(
        color: colorScheme.outlineVariant.withValues(alpha: 0.5),
        thickness: 1,
      ),
      appBarTheme: AppBarTheme(
        centerTitle: false,
        scrolledUnderElevation: 0,
        backgroundColor: scaffoldBg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'score-it',
      debugShowCheckedModeBanner: false,
      navigatorKey: _navigatorKey,
      navigatorObservers: <NavigatorObserver>[_routeObserver],
      theme: _buildTheme(Brightness.light),
      darkTheme: _buildTheme(Brightness.dark),
      themeMode: _themeMode,
      initialRoute: AppRoutes.home,
      onGenerateRoute: _onGenerateRoute,
      builder: (context, child) {
        if (_forcedUpdateResult != null) {
          return ForceUpdateScreen(
            result: _forcedUpdateResult!,
            onOpenUpdateUrl: _appUpdateService.openUpdateUrl,
            onRetryCheck: _checkForAppUpdate,
          );
        }
        return child ?? const SizedBox.shrink();
      },
    );
  }
}

class _RouteTrackerObserver extends NavigatorObserver {
  String? currentRouteName = AppRoutes.home;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    currentRouteName = route.settings.name;
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    currentRouteName = previousRoute?.settings.name;
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    currentRouteName = newRoute?.settings.name;
  }
}
