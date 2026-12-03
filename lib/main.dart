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

  final decisionsService = GeminiDecisionsService(
    apiKeyProvider: localRepository.getCustomApiKey,
  );
  final imageInputService = ImageInputService();

  runApp(
    HelpMeDecideApp(
      localRepository: localRepository,
      firebaseRepository: firebaseRepository,
      initialStorageMode: initialMode,
      decisionsService: decisionsService,
      imageInputService: imageInputService,
    ),
  );
}

class HelpMeDecideApp extends StatelessWidget {
  final LocalDecisionRepository localRepository;
  final FirebaseDecisionRepository firebaseRepository;
  final StorageMode initialStorageMode;
  final GeminiDecisionsService decisionsService;
  final ImageInputService imageInputService;

  const HelpMeDecideApp({
    super.key,
    required this.localRepository,
    required this.firebaseRepository,
    required this.initialStorageMode,
    required this.decisionsService,
    required this.imageInputService,
  });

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
      title: 'Help Me Decide',
      debugShowCheckedModeBanner: false,
      theme: _buildTheme(Brightness.light),
      darkTheme: _buildTheme(Brightness.dark),
      themeMode: ThemeMode.system,
      home: HomeDecideScreen(
        localRepository: localRepository,
        firebaseRepository: firebaseRepository,
        initialStorageMode: initialStorageMode,
        decisionsService: decisionsService,
        imageInputService: imageInputService,
      ),
    );
  }
}
