import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'supabase_config.dart';

/// Minimal authenticated user projection derived strictly from Supabase Auth
/// session state (never from user-editable `user_metadata` for authorization).
class SupabaseAuthUser {
  final String id;
  final String? email;
  final bool isAnonymous;

  const SupabaseAuthUser({
    required this.id,
    this.email,
    this.isAnonymous = false,
  });

  String get displayLabel {
    final trimmed = email?.trim();
    if (trimmed != null && trimmed.isNotEmpty) return trimmed;
    final shortId = id.length > 8 ? id.substring(0, 8) : id;
    return isAnonymous ? 'Guest ($shortId)' : 'Google User ($shortId)';
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is SupabaseAuthUser &&
            other.id == id &&
            other.email == email &&
            other.isAnonymous == isAnonymous);
  }

  @override
  int get hashCode => Object.hash(id, email, isAnonymous);
}

class SupabaseAuthException implements Exception {
  final String message;

  const SupabaseAuthException(this.message);

  @override
  String toString() => message;
}

/// Manages Google (Gmail) OAuth authentication via Supabase Auth.
class SupabaseAuthService {
  final SupabaseClient? _clientOverride;

  SupabaseAuthService({SupabaseClient? client}) : _clientOverride = client;

  bool get isConfigured =>
      _clientOverride != null || SupabaseConfig.isInitialized;

  SupabaseClient get _client {
    final client = _clientOverride;
    if (client != null) return client;
    if (!SupabaseConfig.isInitialized) {
      throw const SupabaseAuthException(
        'Supabase is not configured. Run with --dart-define-from-file=.env and valid SUPABASE_URL & SUPABASE_PUBLISHABLE_KEY values.',
      );
    }
    return Supabase.instance.client;
  }

  /// Returns the currently signed-in permanent (Google) user, or `null` when
  /// signed out or using an anonymous guest session.
  SupabaseAuthUser? get currentUser {
    final sessionUser = activeSessionUser;
    if (sessionUser == null || sessionUser.isAnonymous) return null;
    return sessionUser;
  }

  /// Returns the active Supabase Auth session user, including anonymous guest
  /// sessions used for cloud telemetry/storage sync.
  SupabaseAuthUser? get activeSessionUser {
    if (!isConfigured) return null;
    final session = _client.auth.currentSession;
    final user = session?.user ?? _client.auth.currentUser;
    if (session == null || user == null) return null;
    return _mapUser(user);
  }

  bool get isAuthenticated => currentUser != null;

  /// Reactive stream of permanent (non-anonymous) authenticated user state
  /// changes. Emits `null` for signed-out or anonymous guest sessions.
  Stream<SupabaseAuthUser?> get authStateChanges {
    if (!isConfigured) {
      return Stream<SupabaseAuthUser?>.value(null);
    }
    return _client.auth.onAuthStateChange.map((authState) {
      final session = authState.session;
      final user = session?.user;
      if (session == null || user == null) return null;
      final mapped = _mapUser(user);
      return mapped.isAnonymous ? null : mapped;
    });
  }

  /// Launches Google (Gmail) OAuth sign-in through Supabase Auth.
  ///
  /// On Web, redirects back to the current origin (`redirectTo: null`).
  /// On Android/iOS, returns via deep link (`com.scorethis.app://login-callback/`).
  Future<bool> signInWithGoogle() async {
    try {
      final launched = await _client.auth.signInWithOAuth(
        OAuthProvider.google,
        redirectTo: kIsWeb ? null : SupabaseConfig.mobileRedirectUrl,
      );
      if (!launched) {
        throw const SupabaseAuthException(
          'Could not launch Google sign-in. Please check your browser and try again.',
        );
      }
      return true;
    } on AuthException catch (e) {
      throw SupabaseAuthException(e.message);
    } on SupabaseAuthException {
      rethrow;
    } catch (e) {
      throw SupabaseAuthException('Google sign-in failed: $e');
    }
  }

  Future<void> signOut({SignOutScope scope = SignOutScope.local}) async {
    if (!isConfigured) return;
    try {
      await _client.auth.signOut(scope: scope);
    } on AuthException catch (e) {
      throw SupabaseAuthException(e.message);
    } catch (e) {
      throw SupabaseAuthException('Could not sign out: $e');
    }
  }

  SupabaseAuthUser _mapUser(User user) {
    return SupabaseAuthUser(
      id: user.id,
      email: user.email,
      isAnonymous: user.isAnonymous,
    );
  }
}
