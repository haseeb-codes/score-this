import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/ai_model_config.dart';
import 'supabase_config.dart';

enum AiProxyOperation {
  decisions('decisions'),
  generateContent('generate_content'),
  chat('chat');

  final String wireValue;
  const AiProxyOperation(this.wireValue);
}

class SupabaseAiProxyException implements Exception {
  final String message;
  final int? statusCode;
  final bool isTimeout;

  const SupabaseAiProxyException(
    this.message, {
    this.statusCode,
    this.isTimeout = false,
  });

  @override
  String toString() => message;
}

/// Calls the `ai-proxy` Supabase Edge Function so AI provider keys remain
/// exclusively on the backend (`public.ai_provider_keys`) and can be rotated or
/// disabled without updating the app.
class SupabaseAiProxyService {
  static const String functionName = 'ai-proxy';

  final SupabaseClient? _clientOverride;
  final http.Client _httpClient;
  final String? _baseUrlOverride;
  final String? _publishableKeyOverride;
  final Future<String?> Function()? _accessTokenProvider;

  SupabaseAiProxyService({
    SupabaseClient? client,
    http.Client? httpClient,
    String? baseUrl,
    String? publishableKey,
    Future<String?> Function()? accessTokenProvider,
  })  : _clientOverride = client,
        _httpClient = httpClient ?? http.Client(),
        _baseUrlOverride = baseUrl?.trim(),
        _publishableKeyOverride = publishableKey?.trim(),
        _accessTokenProvider = accessTokenProvider;

  String get _baseUrl =>
      (_baseUrlOverride != null && _baseUrlOverride.isNotEmpty)
          ? _baseUrlOverride.replaceAll(RegExp(r'/+$'), '')
          : SupabaseConfig.url.trim().replaceAll(RegExp(r'/+$'), '');

  String get _publishableKey =>
      (_publishableKeyOverride != null && _publishableKeyOverride.isNotEmpty)
          ? _publishableKeyOverride
          : SupabaseConfig.publishableKey.trim();

  bool get isConfigured =>
      _baseUrl.isNotEmpty &&
      _publishableKey.isNotEmpty &&
      (_accessTokenProvider != null ||
          _clientOverride != null ||
          SupabaseConfig.isInitialized);

  Uri get functionUri => Uri.parse('$_baseUrl/functions/v1/$functionName');

  SupabaseClient get _client => _clientOverride ?? Supabase.instance.client;

  Future<String?> _resolveAccessToken({bool forceRefresh = false}) async {
    if (_accessTokenProvider != null) {
      return _accessTokenProvider();
    }
    if (!isConfigured) return null;

    var session = _client.auth.currentSession;
    if (session != null && (forceRefresh || session.isExpired)) {
      try {
        final refreshed = await _client.auth.refreshSession();
        session = refreshed.session ?? _client.auth.currentSession;
      } catch (_) {
        // Fall through to current/anonymous session resolution.
      }
    }

    if (session == null) {
      try {
        final authResponse = await _client.auth.signInAnonymously();
        session = authResponse.session ?? _client.auth.currentSession;
      } on AuthException catch (e) {
        throw SupabaseAiProxyException(
          'Could not establish a Supabase session for AI proxy: ${e.message}',
          statusCode: 401,
        );
      }
    }

    return session?.accessToken;
  }

  /// Forwards an AI request through the Supabase `ai-proxy` Edge Function and
  /// returns the raw HTTP response from the upstream provider (or proxy error).
  Future<http.Response> invoke({
    required AiProvider provider,
    required AiProxyOperation operation,
    required String model,
    required Map<String, dynamic> payload,
    Duration timeout = const Duration(seconds: 35),
  }) async {
    if (!isConfigured) {
      throw const SupabaseAiProxyException(
        'Supabase AI proxy is not configured for this build.',
      );
    }

    final token = await _resolveAccessToken();
    if (token == null || token.isEmpty) {
      throw const SupabaseAiProxyException(
        'Could not obtain an active Supabase session token. Please sign in and try again.',
        statusCode: 401,
      );
    }

    final encodedBody = jsonEncode(<String, dynamic>{
      'provider': provider.name,
      'operation': operation.wireValue,
      'model': model,
      'payload': payload,
    });

    Future<http.Response> sendWithToken(String bearerToken) {
      return _httpClient
          .post(
            functionUri,
            headers: <String, String>{
              'Content-Type': 'application/json',
              'apikey': _publishableKey,
              'Authorization': 'Bearer $bearerToken',
            },
            body: encodedBody,
          )
          .timeout(timeout);
    }

    http.Response response;
    try {
      response = await sendWithToken(token);
      if (response.statusCode == 401 && _accessTokenProvider == null) {
        final refreshedToken = await _resolveAccessToken(forceRefresh: true);
        if (refreshedToken != null &&
            refreshedToken.isNotEmpty &&
            refreshedToken != token) {
          response = await sendWithToken(refreshedToken);
        }
      }
    } on TimeoutException {
      throw const SupabaseAiProxyException(
        'The AI request timed out while waiting for the server. Please try again.',
        isTimeout: true,
      );
    } catch (e) {
      throw SupabaseAiProxyException(
        'Could not reach the Supabase AI proxy. Check your internet connection. ($e)',
      );
    }

    return response;
  }
}
