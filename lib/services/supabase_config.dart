import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class SupabaseConfig {
  static const String url = String.fromEnvironment('SUPABASE_URL');
  static const String _publishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
  );
  static const String _legacyAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
  );
  static const String dbSchema = String.fromEnvironment(
    'SUPABASE_DB_SCHEMA',
    defaultValue: 'public',
  );
  static const String storageBucket = String.fromEnvironment(
    'SUPABASE_STORAGE_BUCKET',
    defaultValue: 'decision-media',
  );
  static const String mobileRedirectUrl = String.fromEnvironment(
    'SUPABASE_AUTH_REDIRECT_URL',
    defaultValue: 'com.scorethis.app://login-callback/',
  );

  static bool _isInitialized = false;

  static String get publishableKey =>
      _publishableKey.isNotEmpty ? _publishableKey : _legacyAnonKey;

  static bool get isConfigured =>
      url.trim().isNotEmpty && publishableKey.trim().isNotEmpty;

  static bool get isInitialized => _isInitialized;

  /// Safely initializes Supabase from `--dart-define-from-file=.env`.
  /// Returns false without throwing if Supabase credentials are not supplied
  /// so local Hive storage continues working offline.
  static Future<bool> tryInitialize() async {
    if (_isInitialized) return true;
    if (!isConfigured) return false;

    final normalizedSchema =
        dbSchema.trim().isEmpty ? 'public' : dbSchema.trim();

    try {
      await Supabase.initialize(
        url: url.trim(),
        publishableKey: publishableKey.trim(),
        authOptions: const FlutterAuthClientOptions(
          authFlowType: AuthFlowType.pkce,
        ),
        postgrestOptions: PostgrestClientOptions(
          schema: normalizedSchema,
        ),
      );
      _isInitialized = true;
      return true;
    } catch (e) {
      debugPrint('Supabase initialization skipped: $e');
      return false;
    }
  }
}
