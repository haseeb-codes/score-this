import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';

import 'repositories/decision_repository.dart';
import 'repositories/firebase_decision_repository.dart';
import 'repositories/local_decision_repository.dart';
import 'screens/home_decide_screen.dart';
import 'services/gemini_decisions_service.dart';
import 'services/image_input_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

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

  final decisionsService = GeminiDecisionsService(
    apiKeyProvider: localRepository.getCustomApiKey,
  );
  final imageInputService = ImageInputService();

  runApp(
    ScoreThisApp(
      localRepository: localRepository,
      firebaseRepository: firebaseRepository,
      initialStorageMode: initialMode,
      initialThemeMode: initialThemeMode,
      decisionsService: decisionsService,
      imageInputService: imageInputService,
    ),
  );
}

class ScoreThisApp extends StatefulWidget {
  final LocalDecisionRepository localRepository;
  final FirebaseDecisionRepository firebaseRepository;
  final StorageMode initialStorageMode;
  final ThemeMode initialThemeMode;
  final GeminiDecisionsService decisionsService;
  final ImageInputService imageInputService;

  const ScoreThisApp({
    super.key,
    required this.localRepository,
    required this.firebaseRepository,
    required this.initialStorageMode,
    this.initialThemeMode = ThemeMode.light,
    required this.decisionsService,
    required this.imageInputService,
  });

  @override
  State<ScoreThisApp> createState() => _ScoreThisAppState();
}

class _ScoreThisAppState extends State<ScoreThisApp> {
  late ThemeMode _themeMode;

  @override
  void initState() {
    super.initState();
    _themeMode = widget.initialThemeMode == ThemeMode.dark
        ? ThemeMode.dark
        : ThemeMode.light;
  }

  Future<void> _handleThemeModeChanged(ThemeMode nextMode) async {
    final normalized =
        nextMode == ThemeMode.dark ? ThemeMode.dark : ThemeMode.light;
    if (_themeMode == normalized) return;
    setState(() => _themeMode = normalized);
    await widget.localRepository.setSavedThemeMode(normalized);
  }

  ThemeData _buildTheme(Brightness brightness) {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFF2563EB),
      brightness: brightness,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: brightness == Brightness.light
            ? colorScheme.surfaceContainerLow
            : colorScheme.surfaceContainerHigh,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: colorScheme.outlineVariant),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: colorScheme.outlineVariant),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: colorScheme.primary, width: 1.6),
        ),
      ),
      appBarTheme: const AppBarTheme(
        centerTitle: false,
        scrolledUnderElevation: 0,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ScoreThis',
      debugShowCheckedModeBanner: false,
      theme: _buildTheme(Brightness.light),
      darkTheme: _buildTheme(Brightness.dark),
      themeMode: _themeMode,
      home: HomeDecideScreen(
        localRepository: widget.localRepository,
        firebaseRepository: widget.firebaseRepository,
        initialStorageMode: widget.initialStorageMode,
        decisionsService: widget.decisionsService,
        imageInputService: widget.imageInputService,
        themeMode: _themeMode,
        onThemeModeChanged: _handleThemeModeChanged,
      ),
    );
  }
}
