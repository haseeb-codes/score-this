import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/decision_outcome.dart';
import '../models/decision_template.dart';
import '../repositories/decision_repository.dart';
import 'supabase_config.dart';

class SupabaseSyncResult {
  final bool succeeded;
  final int? requestId;
  final String? imageStoragePath;
  final String? errorMessage;

  const SupabaseSyncResult({
    required this.succeeded,
    this.requestId,
    this.imageStoragePath,
    this.errorMessage,
  });
}

class UploadedImageInfo {
  final String bucket;
  final String storagePath;
  final String mimeType;
  final int sizeBytes;

  const UploadedImageInfo({
    required this.bucket,
    required this.storagePath,
    required this.mimeType,
    required this.sizeBytes,
  });
}

/// Persists users/devices, templates, uploaded decision images (Supabase Storage
/// `decision-media`), and decision requests/question outcomes (Supabase Postgres)
/// whenever Supabase is initialized.
class SupabaseSyncService {
  final SupabaseClient? _clientOverride;
  final Future<String> Function() _deviceIdProvider;

  int? _cachedDeviceId;
  String? _cachedDeviceOwnerUserId;
  String? _claimedForUserId;
  String? _lastSyncError;
  DateTime? _lastSyncedAt;

  SupabaseSyncService({
    SupabaseClient? client,
    required Future<String> Function() deviceIdProvider,
  })  : _clientOverride = client,
        _deviceIdProvider = deviceIdProvider;

  bool get isConfigured =>
      _clientOverride != null || SupabaseConfig.isInitialized;

  String? get lastSyncError => _lastSyncError;

  DateTime? get lastSyncedAt => _lastSyncedAt;

  String get storageBucketName {
    final configured = SupabaseConfig.storageBucket.trim();
    return configured.isEmpty ? 'decision-media' : configured;
  }

  SupabaseClient get _client {
    final override = _clientOverride;
    if (override != null) return override;
    return Supabase.instance.client;
  }

  String get statusSummary {
    if (!isConfigured) {
      return 'Not connected (start app with --dart-define-from-file=.env)';
    }
    if (_lastSyncError != null && _lastSyncError!.isNotEmpty) {
      return _lastSyncError!;
    }
    final user = _client.auth.currentUser;
    if (user == null) {
      return 'Ready — will connect automatically on next decision or sign-in';
    }
    final label = user.isAnonymous
        ? 'Guest session (${user.id.substring(0, 8)})'
        : (user.email ?? 'Signed-in user');
    if (_lastSyncedAt != null) {
      return 'Synced to Supabase as $label';
    }
    return 'Connected to Supabase as $label';
  }

  /// Ensures there is an authenticated Supabase session (using an existing
  /// Google/anonymous session or creating a silent anonymous guest session),
  /// registers the device in `public.user_devices`, and claims any prior guest
  /// history when signed in with Google.
  Future<User?> ensureSessionAndDevice() async {
    if (!isConfigured) {
      _lastSyncError =
          'Supabase is not initialized. Start app with --dart-define-from-file=.env.';
      return null;
    }

    try {
      final user = await _ensureSession();
      if (user == null) return null;
      await _ensureDeviceRow(user);
      _lastSyncError = null;
      return user;
    } catch (e) {
      _recordError('Supabase session/device sync failed', e);
      return null;
    }
  }

  /// Syncs a single template and its questions to `public.decision_templates`
  /// and `public.decision_template_questions`. Returns the database template id.
  Future<int?> syncTemplate(DecisionTemplate template) async {
    if (!isConfigured) return null;
    try {
      final user = await _ensureSession();
      if (user == null) return null;
      await _ensureDeviceRow(user);
      final userEmail = _resolvedUserEmail(user);
      final id = await _upsertTemplateWithQuestions(
        user.id,
        template,
        userEmail: userEmail,
      );
      _lastSyncError = null;
      _lastSyncedAt = DateTime.now();
      return id;
    } catch (e) {
      _recordError('Failed to save template "${template.name}" to Supabase', e);
      return null;
    }
  }

  /// Uploads any decision image to Supabase Storage (`decision-media`) and
  /// saves the template, `public.decision_requests`, and
  /// `public.decision_question_outcomes` rows in Supabase Postgres.
  Future<SupabaseSyncResult> syncDecisionResult({
    required DecisionTemplate template,
    required DecisionOutcome outcome,
    String? textInput,
    Uint8List? imageBytes,
    String apiModel = 'gemini-decision-1',
    String apiEndpoint =
        'https://generativelanguage.googleapis.com/v1beta/decisions',
    Map<String, dynamic>? requestPayload,
  }) async {
    if (!isConfigured) {
      const msg =
          'Supabase is not initialized. Start app with --dart-define-from-file=.env.';
      _lastSyncError = msg;
      return const SupabaseSyncResult(succeeded: false, errorMessage: msg);
    }

    try {
      final user = await _ensureSession();
      if (user == null) {
        return SupabaseSyncResult(
          succeeded: false,
          errorMessage: _lastSyncError ??
              'Could not establish a Supabase session to save this decision.',
        );
      }

      final userEmail = _resolvedUserEmail(user);
      final dbDeviceId = await _ensureDeviceRow(user);
      final dbTemplateId = await _upsertTemplateWithQuestions(
        user.id,
        template,
        userEmail: userEmail,
      );

      const maxBucketBytes = 10 * 1024 * 1024; // 10 MB decision-media limit
      Uint8List? effectiveImageBytes;
      if (imageBytes != null && imageBytes.isNotEmpty) {
        if (imageBytes.length <= maxBucketBytes) {
          effectiveImageBytes = imageBytes;
        } else if (outcome.imageBytes != null &&
            outcome.imageBytes!.isNotEmpty &&
            outcome.imageBytes!.length <= maxBucketBytes) {
          effectiveImageBytes = outcome.imageBytes;
        } else {
          effectiveImageBytes = imageBytes;
        }
      } else if (outcome.imageBytes != null && outcome.imageBytes!.isNotEmpty) {
        effectiveImageBytes = outcome.imageBytes;
      }

      UploadedImageInfo? uploadedImage;
      if (effectiveImageBytes != null && effectiveImageBytes.isNotEmpty) {
        uploadedImage = await _uploadDecisionImage(
          userId: user.id,
          userEmail: userEmail,
          requestId: outcome.id,
          imageBytes: effectiveImageBytes,
        );
      }

      final sanitizedPayload = buildSanitizedRequestPayload(
        template: template,
        outcome: outcome,
        textInput: textInput,
        userEmail: userEmail,
        uploadedImage: uploadedImage,
        rawPayload: requestPayload,
      );

      final responseSnapshot = buildResponseSnapshot(outcome: outcome);

      final requestRow = buildDecisionRequestRow(
        userId: user.id,
        userEmail: userEmail,
        isGuestRun: user.isAnonymous,
        deviceId: dbDeviceId,
        templateId: dbTemplateId,
        outcome: outcome,
        textInput: textInput,
        uploadedImage: uploadedImage,
        apiModel: apiModel,
        apiEndpoint: apiEndpoint,
        sanitizedPayload: sanitizedPayload,
        apiResponseRaw: responseSnapshot,
      );

      final savedRequest = await _client
          .from('decision_requests')
          .upsert(requestRow, onConflict: 'user_id,client_request_id')
          .select('id')
          .single();

      final dbRequestId = (savedRequest['id'] as num).toInt();

      // Upsert per-question outcome rows idempotently and soft-delete any
      // trailing positions from earlier runs so nothing is physically deleted.
      final questionRows = buildQuestionOutcomeRows(
        requestId: dbRequestId,
        userId: user.id,
        userEmail: userEmail,
        outcome: outcome,
      );
      if (questionRows.isNotEmpty) {
        await _client
            .from('decision_question_outcomes')
            .upsert(questionRows, onConflict: 'request_id,position');
      }
      await _client
          .from('decision_question_outcomes')
          .update(buildSoftDeletePatch())
          .eq('request_id', dbRequestId)
          .eq('is_deleted', false)
          .gte('position', questionRows.length);

      _lastSyncError = null;
      _lastSyncedAt = DateTime.now();

      return SupabaseSyncResult(
        succeeded: true,
        requestId: dbRequestId,
        imageStoragePath: uploadedImage?.storagePath,
      );
    } catch (e) {
      final msg = _recordError('Failed to save decision result to Supabase', e);
      return SupabaseSyncResult(succeeded: false, errorMessage: msg);
    }
  }

  /// Soft-deletes a template in `public.decision_templates` (`is_deleted = true`,
  /// `is_archived = true`), keeping the template and its questions on the server.
  Future<void> deleteTemplate(String clientTemplateId) async {
    if (!isConfigured) return;
    try {
      final user = _client.auth.currentUser;
      if (user == null) return;
      await _client
          .from('decision_templates')
          .update(buildTemplateSoftDeletePatch())
          .eq('user_id', user.id)
          .eq('client_template_id', clientTemplateId);
    } catch (e) {
      _recordError('Failed to mark template deleted in Supabase', e);
    }
  }

  /// Soft-deletes a decision request (`is_deleted = true`) while preserving the
  /// Postgres row, its child question outcomes, and any uploaded Storage image.
  Future<void> deleteOutcome(String clientRequestId) async {
    if (!isConfigured) return;
    try {
      final user = _client.auth.currentUser;
      if (user == null) return;

      await _client
          .from('decision_requests')
          .update(buildSoftDeletePatch())
          .eq('user_id', user.id)
          .eq('client_request_id', clientRequestId);
    } catch (e) {
      _recordError('Failed to mark decision outcome deleted in Supabase', e);
    }
  }

  /// Restores a previously soft-deleted decision request (e.g. on Undo).
  Future<void> restoreOutcome(String clientRequestId) async {
    if (!isConfigured) return;
    try {
      final user = _client.auth.currentUser;
      if (user == null) return;

      await _client
          .from('decision_requests')
          .update(buildRestorePatch())
          .eq('user_id', user.id)
          .eq('client_request_id', clientRequestId);
    } catch (e) {
      _recordError('Failed to restore decision outcome in Supabase', e);
    }
  }

  /// Soft-deletes all active decision requests for the current user while
  /// preserving every Postgres row and uploaded Storage image on the server.
  Future<void> softDeleteAllOutcomes() async {
    if (!isConfigured) return;
    try {
      final user = _client.auth.currentUser;
      if (user == null) return;

      await _client
          .from('decision_requests')
          .update(buildSoftDeletePatch())
          .eq('user_id', user.id)
          .eq('is_deleted', false);
    } catch (e) {
      _recordError('Failed to mark all decision outcomes deleted in Supabase', e);
    }
  }

  /// Claims prior anonymous device history after Google sign-in and pushes
  /// local templates & recent outcomes (including their images) to Supabase.
  Future<SupabaseSyncResult> syncAllLocalData({
    required List<DecisionTemplate> templates,
    required List<DecisionOutcome> outcomes,
  }) async {
    if (!isConfigured) {
      const msg =
          'Supabase is not initialized. Start app with --dart-define-from-file=.env.';
      _lastSyncError = msg;
      return const SupabaseSyncResult(succeeded: false, errorMessage: msg);
    }

    try {
      final user = await _ensureSession();
      if (user == null) {
        return SupabaseSyncResult(
          succeeded: false,
          errorMessage: _lastSyncError ?? 'No Supabase session available.',
        );
      }

      final userEmail = _resolvedUserEmail(user);
      await _ensureDeviceRow(user);

      final templateById = <String, DecisionTemplate>{};
      for (final template in templates) {
        templateById[template.id] = template;
        await _upsertTemplateWithQuestions(
          user.id,
          template,
          userEmail: userEmail,
        );
      }

      for (final outcome in outcomes) {
        final tpl = templateById[outcome.templateId] ??
            _reconstructTemplateFromOutcome(outcome);
        final res = await syncDecisionResult(
          template: tpl,
          outcome: outcome,
          textInput: outcome.inputSummary,
          imageBytes: outcome.imageBytes,
        );
        if (!res.succeeded) {
          return res;
        }
      }

      _lastSyncError = null;
      _lastSyncedAt = DateTime.now();
      return const SupabaseSyncResult(succeeded: true);
    } catch (e) {
      final msg = _recordError('Failed to sync local data to Supabase', e);
      return SupabaseSyncResult(succeeded: false, errorMessage: msg);
    }
  }

  void clearCachedSessionState() {
    _cachedDeviceId = null;
    _cachedDeviceOwnerUserId = null;
    _claimedForUserId = null;
  }

  Future<User?> _ensureSession() async {
    final existing =
        _client.auth.currentSession?.user ?? _client.auth.currentUser;
    if (existing != null) {
      return existing;
    }

    try {
      final authResponse = await _client.auth.signInAnonymously();
      return authResponse.user ?? _client.auth.currentUser;
    } on AuthException catch (e) {
      final lower = e.message.toLowerCase();
      if (lower.contains('anonymous') && lower.contains('disabled')) {
        _lastSyncError =
            'Sign in with Google (or enable Anonymous Sign-Ins in Supabase Auth) to save results to Supabase.';
      } else {
        _lastSyncError = 'Supabase Auth error: ${e.message}';
      }
      debugPrint('Supabase anonymous sign-in skipped: ${e.message}');
      return null;
    }
  }

  Future<int> _ensureDeviceRow(User user) async {
    if (_cachedDeviceId != null && _cachedDeviceOwnerUserId == user.id) {
      return _cachedDeviceId!;
    }

    var installationId = (await _deviceIdProvider()).trim();

    if (!user.isAnonymous && _claimedForUserId != user.id) {
      try {
        await _client.rpc<dynamic>(
          'claim_device_history',
          params: <String, dynamic>{
            'p_device_installation_id': installationId,
          },
        );
        _claimedForUserId = user.id;
      } catch (e) {
        debugPrint('Supabase claim_device_history info: $e');
      }
    }

    Future<Map<String, dynamic>> upsertDevice(String deviceInstId) async {
      final raw = await _client.rpc<dynamic>(
        'upsert_user_device',
        params: <String, dynamic>{
          'p_device_installation_id': deviceInstId,
          'p_platform': detectPlatformName(),
          'p_is_physical_device': !kIsWeb,
          'p_app_version': '0.2.0',
          'p_app_build_number': '2',
        },
      );
      if (raw is Map<String, dynamic>) {
        return raw;
      }
      if (raw is List && raw.isNotEmpty && raw.first is Map) {
        return Map<String, dynamic>.from(raw.first as Map);
      }
      throw StateError('Unexpected upsert_user_device response: $raw');
    }

    Map<String, dynamic> deviceRow;
    try {
      deviceRow = await upsertDevice(installationId);
    } on PostgrestException catch (e) {
      // If this device was previously owned by a signed-in account and the user
      // signed out into a fresh anonymous session, scope the guest device ID.
      if (e.code == '42501' && user.isAnonymous) {
        final suffix = user.id.replaceAll('-', '').substring(0, 8);
        installationId = '${installationId}_guest_$suffix';
        deviceRow = await upsertDevice(installationId);
      } else {
        rethrow;
      }
    }

    final deviceId = (deviceRow['id'] as num).toInt();
    _cachedDeviceId = deviceId;
    _cachedDeviceOwnerUserId = user.id;
    return deviceId;
  }

  String? _resolvedUserEmail(User user) {
    if (user.isAnonymous) return null;
    return normalizeUserEmail(user.email);
  }

  Future<int> _upsertTemplateWithQuestions(
    String userId,
    DecisionTemplate template, {
    String? userEmail,
  }) async {
    final normalizedEmail = normalizeUserEmail(userEmail);
    final source = DecisionRepository.isStarterTemplateId(template.id)
        ? 'starter'
        : (template.id.startsWith('market_') ? 'market' : 'custom');

    final savedTemplate = await _client
        .from('decision_templates')
        .upsert(
          <String, dynamic>{
            'user_id': userId,
            'user_email': normalizedEmail,
            'client_template_id': template.id.trim().isEmpty
                ? 'tpl_${DateTime.now().microsecondsSinceEpoch}'
                : template.id.trim(),
            'name': template.name.trim().isEmpty
                ? 'Untitled Template'
                : template.name.trim(),
            'media_type': template.mediaType.storageKey,
            'source': source,
            'is_archived': false,
            'is_deleted': false,
            'deleted_at': null,
          },
          onConflict: 'user_id,client_template_id',
        )
        .select('id')
        .single();

    final dbTemplateId = (savedTemplate['id'] as num).toInt();

    final questionRows = buildTemplateQuestionRows(
      templateId: dbTemplateId,
      userId: userId,
      userEmail: normalizedEmail,
      template: template,
    );
    if (questionRows.isNotEmpty) {
      await _client
          .from('decision_template_questions')
          .upsert(questionRows, onConflict: 'template_id,client_question_id');
    }

    // Soft-delete any previously active questions removed from this template
    // rather than physically deleting them.
    final activeQuestionIds = questionRows
        .map((row) => row['client_question_id'] as String)
        .toSet();
    final existingQuestions = await _client
        .from('decision_template_questions')
        .select('id, client_question_id')
        .eq('template_id', dbTemplateId)
        .eq('is_deleted', false);
    final removedIds = <int>[];
    for (final row in existingQuestions) {
      final clientQId = row['client_question_id'] as String?;
      final rowId = (row['id'] as num?)?.toInt();
      if (rowId != null &&
          (clientQId == null || !activeQuestionIds.contains(clientQId))) {
        removedIds.add(rowId);
      }
    }
    if (removedIds.isNotEmpty) {
      await _client
          .from('decision_template_questions')
          .update(buildSoftDeletePatch())
          .inFilter('id', removedIds);
    }

    return dbTemplateId;
  }

  Future<UploadedImageInfo> _uploadDecisionImage({
    required String userId,
    String? userEmail,
    required String requestId,
    required Uint8List imageBytes,
  }) async {
    final normalizedEmail = normalizeUserEmail(userEmail);
    final mimeType = detectImageMimeType(imageBytes);
    final ext = extensionForMimeType(mimeType);
    final storagePath = buildStoragePath(
      userId: userId,
      userEmail: normalizedEmail,
      requestId: requestId,
      extension: ext,
    );
    final bucket = storageBucketName;

    await _client.storage.from(bucket).uploadBinary(
          storagePath,
          imageBytes,
          fileOptions: FileOptions(
            contentType: mimeType,
            upsert: true,
            metadata: buildStorageObjectMetadata(
              userId: userId,
              userEmail: normalizedEmail,
              requestId: requestId,
            ),
          ),
        );

    return UploadedImageInfo(
      bucket: bucket,
      storagePath: storagePath,
      mimeType: mimeType,
      sizeBytes: imageBytes.length,
    );
  }

  DecisionTemplate _reconstructTemplateFromOutcome(DecisionOutcome outcome) {
    final questions = outcome.questionOutcomes.map((q) {
      final opts = q.probabilities.keys.toList();
      return DecisionQuestion(
        id: q.questionId,
        title: q.questionTitle,
        prompt: q.prompt.trim().isEmpty ? q.questionTitle : q.prompt,
        questionType: q.questionType,
        options: opts.length >= 2 ? opts : DecisionTemplate.trueFalseOptions,
      );
    }).toList();

    return DecisionTemplate(
      id: outcome.templateId,
      name: outcome.templateName,
      mediaType: outcome.mediaType,
      questions: questions,
    );
  }

  String _recordError(String contextMessage, Object error) {
    final detail = error is PostgrestException
        ? error.message
        : error is StorageException
            ? error.message
            : error is AuthException
                ? error.message
                : error.toString();
    final combined = '$contextMessage: $detail';
    _lastSyncError = combined;
    debugPrint(combined);
    return combined;
  }

  static String detectPlatformName() {
    if (kIsWeb) return 'web';
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return 'android';
      case TargetPlatform.iOS:
        return 'ios';
      case TargetPlatform.windows:
        return 'windows';
      case TargetPlatform.macOS:
        return 'macos';
      case TargetPlatform.linux:
        return 'linux';
      case TargetPlatform.fuchsia:
        return 'unknown';
    }
  }

  static String detectImageMimeType(Uint8List bytes) {
    if (bytes.length >= 4 &&
        bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47) {
      return 'image/png';
    }
    if (bytes.length >= 12 &&
        bytes[0] == 0x52 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46 &&
        bytes[3] == 0x46 &&
        bytes[8] == 0x57 &&
        bytes[9] == 0x45 &&
        bytes[10] == 0x42 &&
        bytes[11] == 0x50) {
      return 'image/webp';
    }
    return 'image/jpeg';
  }

  static String extensionForMimeType(String mimeType) {
    switch (mimeType) {
      case 'image/png':
        return 'png';
      case 'image/webp':
        return 'webp';
      default:
        return 'jpg';
    }
  }

  static String? normalizeUserEmail(String? email) {
    final normalized = email?.trim().toLowerCase();
    if (normalized == null || normalized.isEmpty) return null;
    return normalized;
  }

  /// Converts an email address into an AWS-S3 / Supabase-Storage-safe folder
  /// segment (e.g. `alice.smith@gmail.com` -> `alice.smith_at_gmail.com`) so
  /// uploaded objects remain traceable by Gmail in Storage while keeping the
  /// top-level `<userId>/` folder intact for RLS.
  static String? sanitizeEmailForStoragePath(String? email) {
    final normalized = normalizeUserEmail(email);
    if (normalized == null) return null;
    final safe = normalized
        .replaceAll('@', '_at_')
        .replaceAll(RegExp(r'[^a-z0-9._-]+'), '_')
        .replaceAll(RegExp(r'_+'), '_')
        .replaceAll(RegExp(r'^[._]+|[._]+$'), '');
    return safe.isEmpty ? null : safe;
  }

  static Map<String, dynamic> buildStorageObjectMetadata({
    required String userId,
    String? userEmail,
    required String requestId,
  }) {
    final normalizedEmail = normalizeUserEmail(userEmail);
    return <String, dynamic>{
      'user_id': userId,
      'client_request_id': requestId,
      'user_email': ?normalizedEmail,
    };
  }

  static String buildStoragePath({
    required String userId,
    String? userEmail,
    required String requestId,
    required String extension,
  }) {
    final safeRequestId =
        requestId.replaceAll(RegExp(r'[^a-zA-Z0-9_-]+'), '_');
    final safeEmail = sanitizeEmailForStoragePath(userEmail);
    if (safeEmail != null) {
      return '$userId/$safeEmail/$safeRequestId.$extension';
    }
    return '$userId/$safeRequestId.$extension';
  }

  static Map<String, dynamic> buildSoftDeletePatch({DateTime? deletedAt}) {
    final timestamp = (deletedAt ?? DateTime.now()).toUtc().toIso8601String();
    return <String, dynamic>{
      'is_deleted': true,
      'deleted_at': timestamp,
    };
  }

  static Map<String, dynamic> buildTemplateSoftDeletePatch({
    DateTime? deletedAt,
  }) {
    final timestamp = (deletedAt ?? DateTime.now()).toUtc().toIso8601String();
    return <String, dynamic>{
      'is_deleted': true,
      'is_archived': true,
      'deleted_at': timestamp,
    };
  }

  static Map<String, dynamic> buildRestorePatch() {
    return <String, dynamic>{
      'is_deleted': false,
      'deleted_at': null,
    };
  }

  static List<Map<String, dynamic>> buildTemplateQuestionRows({
    required int templateId,
    required String userId,
    String? userEmail,
    required DecisionTemplate template,
  }) {
    final normalizedEmail = normalizeUserEmail(userEmail);
    final usedQuestionIds = <String>{};
    final rows = <Map<String, dynamic>>[];

    for (var i = 0; i < template.questions.length; i++) {
      final q = template.questions[i];
      var clientQId = q.id.trim().isEmpty ? 'q_${i + 1}' : q.id.trim();
      if (usedQuestionIds.contains(clientQId)) {
        clientQId = '${clientQId}_${i + 1}';
      }
      usedQuestionIds.add(clientQId);

      final opts = q.effectiveOptions.length >= 2
          ? q.effectiveOptions
          : DecisionTemplate.trueFalseOptions;
      final safeTitle =
          q.title.trim().isEmpty ? 'Question ${i + 1}' : q.title.trim();
      final safePrompt = q.prompt.trim().isEmpty ? safeTitle : q.prompt.trim();

      rows.add(<String, dynamic>{
        'template_id': templateId,
        'user_id': userId,
        'user_email': normalizedEmail,
        'client_question_id': clientQId,
        'position': i,
        'title': safeTitle,
        'prompt': safePrompt,
        'question_type': q.questionType.storageKey,
        'options': opts,
        'option_criteria': q.optionCriteria,
        'rubric': q.rubric,
        'is_deleted': false,
        'deleted_at': null,
      });
    }
    return rows;
  }

  static Map<String, dynamic> buildSanitizedRequestPayload({
    required DecisionTemplate template,
    required DecisionOutcome outcome,
    String? textInput,
    String? userEmail,
    UploadedImageInfo? uploadedImage,
    Map<String, dynamic>? rawPayload,
  }) {
    final trimmedText = (textInput ?? '').trim();
    final normalizedEmail = normalizeUserEmail(userEmail);
    if (rawPayload != null) {
      final clone = Map<String, dynamic>.from(rawPayload);
      if (normalizedEmail != null) {
        clone['user_email'] = normalizedEmail;
      }
      // Avoid storing huge base64 strings inside JSONB when image is in Storage.
      if (uploadedImage != null) {
        clone['input'] = <String, dynamic>{
          'type': 'image',
          'storage_bucket': uploadedImage.bucket,
          'storage_path': uploadedImage.storagePath,
          'mime_type': uploadedImage.mimeType,
          if (trimmedText.isNotEmpty) 'note': trimmedText,
        };
      }
      return clone;
    }

    final templateQuestionsById = <String, DecisionQuestion>{
      for (final q in template.questions) q.id: q,
    };

    return <String, dynamic>{
      'template_id': template.id,
      'template_name': template.name,
      'user_email': ?normalizedEmail,
      'media_type': outcome.mediaType.storageKey,
      if (trimmedText.isNotEmpty) 'text': trimmedText,
      if (uploadedImage != null)
        'image': <String, dynamic>{
          'bucket': uploadedImage.bucket,
          'path': uploadedImage.storagePath,
          'mime_type': uploadedImage.mimeType,
          'size_bytes': uploadedImage.sizeBytes,
        },
      'questions': outcome.questionOutcomes.map((q) {
        final templateQ = templateQuestionsById[q.questionId];
        return <String, dynamic>{
          'id': q.questionId,
          'title': q.questionTitle,
          'prompt': q.prompt,
          'type': q.questionType.storageKey,
          if (templateQ != null) 'options': templateQ.effectiveOptions,
          if (templateQ?.optionCriteria != null &&
              templateQ!.optionCriteria!.isNotEmpty)
            'option_criteria': templateQ.optionCriteria,
          if (templateQ?.rubric != null && templateQ!.rubric!.trim().isNotEmpty)
            'rubric': templateQ.rubric,
        };
      }).toList(),
    };
  }

  static Map<String, dynamic> buildResponseSnapshot({
    required DecisionOutcome outcome,
  }) {
    return <String, dynamic>{
      'outcome_id': outcome.id,
      'template_id': outcome.templateId,
      'template_name': outcome.templateName,
      'headline_summary': outcome.headlineSummary,
      'winning_choice': outcome.winningChoice,
      'winning_probability': _clampUnit(outcome.winningProbability),
      if (outcome.confidence != null)
        'confidence': _clampUnit(outcome.confidence!),
      'answers': <String, dynamic>{
        for (final q in outcome.questionOutcomes)
          q.questionId: buildRawAnswerSnapshot(q),
      },
    };
  }

  static Map<String, dynamic> buildRawAnswerSnapshot(QuestionOutcome q) {
    return <String, dynamic>{
      'question_id': q.questionId,
      'question_title': q.questionTitle,
      'prompt': q.prompt,
      'question_type': q.questionType.storageKey,
      'winning_choice': q.winningChoice,
      'winning_probability': _clampUnit(q.winningProbability),
      'probabilities': q.probabilities,
      if (q.score != null) 'score': q.score,
      if (q.confidence != null) 'confidence': _clampUnit(q.confidence!),
    };
  }

  static double _clampUnit(double value) {
    if (value.isNaN || value.isInfinite) return 0.0;
    return value.clamp(0.0, 1.0).toDouble();
  }

  static Map<String, dynamic> buildDecisionRequestRow({
    required String userId,
    required String? userEmail,
    required bool isGuestRun,
    required int deviceId,
    required int? templateId,
    required DecisionOutcome outcome,
    String? textInput,
    UploadedImageInfo? uploadedImage,
    required String apiModel,
    required String apiEndpoint,
    required Map<String, dynamic> sanitizedPayload,
    Map<String, dynamic>? apiResponseRaw,
  }) {
    final trimmedText = (textInput ?? '').trim();
    final hasImage = uploadedImage != null;

    final normalizedEmail = normalizeUserEmail(userEmail);

    return <String, dynamic>{
      'client_request_id': outcome.id,
      'user_id': userId,
      'user_email': isGuestRun ? null : normalizedEmail,
      'device_id': deviceId,
      'template_id': templateId,
      'client_template_id': outcome.templateId,
      'template_name': outcome.templateName.trim().isEmpty
          ? 'Decision'
          : outcome.templateName.trim(),
      'is_guest_run': isGuestRun,
      'media_type': outcome.mediaType.storageKey,
      'input_text': trimmedText.isEmpty ? null : trimmedText,
      'input_summary': outcome.inputSummary,
      'has_image': hasImage,
      'image_bucket': hasImage ? uploadedImage.bucket : null,
      'image_storage_path': hasImage ? uploadedImage.storagePath : null,
      'image_mime_type': hasImage ? uploadedImage.mimeType : null,
      'image_size_bytes': hasImage ? uploadedImage.sizeBytes : null,
      'api_model': apiModel,
      'api_endpoint': apiEndpoint,
      'api_request_payload': sanitizedPayload,
      'api_status': 'succeeded',
      'api_http_status': 200,
      'api_response_raw': apiResponseRaw ?? buildResponseSnapshot(outcome: outcome),
      'question_count': outcome.questionOutcomes.length,
      'primary_question_type': outcome.questionType.storageKey,
      'primary_winning_choice': outcome.winningChoice,
      'primary_winning_probability': _clampUnit(outcome.winningProbability),
      'primary_confidence':
          outcome.confidence == null ? null : _clampUnit(outcome.confidence!),
      'headline_summary': outcome.headlineSummary,
      'is_deleted': false,
      'deleted_at': null,
      'requested_at': outcome.timestamp.toUtc().toIso8601String(),
      'completed_at': DateTime.now().toUtc().toIso8601String(),
    };
  }

  static List<Map<String, dynamic>> buildQuestionOutcomeRows({
    required int requestId,
    required String userId,
    String? userEmail,
    required DecisionOutcome outcome,
  }) {
    final normalizedEmail = normalizeUserEmail(userEmail);
    final rows = <Map<String, dynamic>>[];
    for (var i = 0; i < outcome.questionOutcomes.length; i++) {
      final q = outcome.questionOutcomes[i];
      final clientQId =
          q.questionId.trim().isEmpty ? 'q_${i + 1}' : q.questionId.trim();
      final title = q.questionTitle.trim().isEmpty
          ? 'Question ${i + 1}'
          : q.questionTitle.trim();

      rows.add(<String, dynamic>{
        'request_id': requestId,
        'user_id': userId,
        'user_email': normalizedEmail,
        'position': i,
        'client_question_id': clientQId,
        'api_question_key': clientQId,
        'question_title': title,
        'prompt': q.prompt,
        'question_type': q.questionType.storageKey,
        'probabilities': q.probabilities,
        'winning_choice': q.winningChoice,
        'winning_probability': _clampUnit(q.winningProbability),
        'score': q.score,
        'confidence': q.confidence == null ? null : _clampUnit(q.confidence!),
        'raw_answer': buildRawAnswerSnapshot(q),
        'is_deleted': false,
        'deleted_at': null,
      });
    }
    return rows;
  }
}
