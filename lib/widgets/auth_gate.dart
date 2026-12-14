import 'package:flutter/material.dart';

import '../screens/auth_screen.dart';
import '../services/supabase_auth_service.dart';

/// Named routes for the application.
///
/// Core app routes ([home], [templates], [recent], [market]) are usable
/// immediately without signing in. Only routes in [protectedRoutes] require
/// Google authentication via Supabase Auth.
abstract final class AppRoutes {
  static const String home = '/';
  static const String templates = '/templates';
  static const String recent = '/recent';
  static const String market = '/market';
  static const String login = '/login';
  static const String account = '/account';

  static const Set<String> protectedRoutes = <String>{
    account,
  };

  static bool isProtected(String? routeName) {
    return routeName != null && protectedRoutes.contains(routeName);
  }
}

/// Guards an account-only screen behind Supabase Auth.
///
/// Subscribes to [authService.authStateChanges] so any sign-out or session
/// revocation immediately locks the protected screen and presents [AuthScreen].
class ProtectedRoute extends StatelessWidget {
  final SupabaseAuthService authService;
  final Widget Function(BuildContext context, SupabaseAuthUser user) builder;
  final String? redirectMessage;
  final VoidCallback? onAuthenticated;
  final VoidCallback? onContinueWithoutSignIn;

  const ProtectedRoute({
    super.key,
    required this.authService,
    required this.builder,
    this.redirectMessage,
    this.onAuthenticated,
    this.onContinueWithoutSignIn,
  });

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<SupabaseAuthUser?>(
      stream: authService.authStateChanges,
      initialData: authService.currentUser,
      builder: (context, snapshot) {
        final user = snapshot.data ?? authService.currentUser;
        if (user != null) {
          return builder(context, user);
        }

        return AuthScreen(
          authService: authService,
          redirectMessage: redirectMessage,
          onAuthenticated: onAuthenticated,
          onContinueWithoutSignIn: onContinueWithoutSignIn,
        );
      },
    );
  }
}
