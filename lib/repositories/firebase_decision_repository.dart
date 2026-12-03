import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

import '../models/decision_outcome.dart';
import '../models/decision_template.dart';
import 'decision_repository.dart';
import 'local_decision_repository.dart';

class FirebaseNotConfiguredException implements Exception {
  final String message;

  const FirebaseNotConfiguredException(this.message);

  @override
  String toString() => message;
}

class FirebaseStatus {
  final bool isConfigured;
  final bool isSignedIn;
  final String? userId;
  final String? userEmail;
  final bool isAnonymous;
  final String? statusMessage;

  const FirebaseStatus({
    required this.isConfigured,
    this.isSignedIn = false,
    this.userId,
    this.userEmail,
    this.isAnonymous = true,
    this.statusMessage,
  });
}

class FirebaseDecisionRepository implements DecisionRepository {
  bool _isConfigured = false;
  String? _lastInitError;

  @override
  String get storageLabel => 'Firebase Sync';

  bool get isConfigured => _isConfigured && Firebase.apps.isNotEmpty;

  String? get lastInitError => _lastInitError;

  /// Attempts to initialize Firebase safely.
  /// Returns true if Firebase is available; returns false without throwing
  /// when `google-services.json` is not configured yet so the app runs offline.
  Future<bool> tryInitialize() async {
    if (Firebase.apps.isNotEmpty) {
      _isConfigured = true;
      _lastInitError = null;
      return true;
    }

    try {
      await Firebase.initializeApp();
      _isConfigured = Firebase.apps.isNotEmpty;
      _lastInitError = null;
      return _isConfigured;
    } catch (e) {
      _isConfigured = false;
      _lastInitError =
          'Firebase is not configured for this build yet. Add android/app/google-services.json to enable cloud sync.';
      return false;
    }
  }

  FirebaseStatus getStatus() {
    if (!isConfigured) {
      return FirebaseStatus(
        isConfigured: false,
        statusMessage: _lastInitError ??
            'Add android/app/google-services.json to enable Firebase Cloud Sync.',
      );
    }

    final user = FirebaseAuth.instance.currentUser;
    return FirebaseStatus(
      isConfigured: true,
      isSignedIn: user != null,
      userId: user?.uid,
      userEmail: user?.email,
      isAnonymous: user?.isAnonymous ?? true,
      statusMessage: user != null
          ? (user.email != null
              ? 'Signed in as ${user.email}'
              : 'Synced anonymously (${user.uid.substring(0, user.uid.length.clamp(0, 8))}...)')
          : 'Ready to sign in and sync with Cloud Firestore.',
    );
  }

  /// Ensures Firebase is configured and signs in anonymously if needed.
  Future<User> ensureSignedIn() async {
    if (!isConfigured) {
      final initialized = await tryInitialize();
      if (!initialized) {
        throw FirebaseNotConfiguredException(
          _lastInitError ??
              'Firebase is not configured. Please add android/app/google-services.json.',
        );
      }
    }

    final auth = FirebaseAuth.instance;
    if (auth.currentUser != null) {
      return auth.currentUser!;
    }

    final credential = await auth.signInAnonymously();
    final user = credential.user;
    if (user == null) {
      throw const FirebaseNotConfiguredException(
        'Could not create an anonymous Firebase session.',
      );
    }
    return user;
  }

  /// Uploads existing local templates and recent history into Firestore when
  /// the user enables Firebase Sync for the first time.
  Future<void> syncFromLocal(LocalDecisionRepository localRepository) async {
    final user = await ensureSignedIn();
    final userDoc = FirebaseFirestore.instance.collection('users').doc(user.uid);

    final remoteTemplatesSnap = await userDoc.collection('templates').get();
    final existingIds = remoteTemplatesSnap.docs.map((d) => d.id).toSet();

    final localTemplates = await localRepository.getTemplates();
    final batch = FirebaseFirestore.instance.batch();
    var hasWrites = false;

    for (final template in localTemplates) {
      if (!existingIds.contains(template.id)) {
        batch.set(
          userDoc.collection('templates').doc(template.id),
          template.toJson(),
          SetOptions(merge: true),
        );
        hasWrites = true;
      }
    }

    final localHistory = await localRepository.getHistory(limit: 25);
    for (final outcome in localHistory) {
      batch.set(
        userDoc.collection('history').doc(outcome.id),
        _toFirestoreOutcomeJson(outcome),
        SetOptions(merge: true),
      );
      hasWrites = true;
    }

    if (hasWrites) {
      await batch.commit();
    }
  }

  Future<CollectionReference<Map<String, dynamic>>> _templatesCollection() async {
    final user = await ensureSignedIn();
    return FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .collection('templates');
  }

  Future<CollectionReference<Map<String, dynamic>>> _historyCollection() async {
    final user = await ensureSignedIn();
    return FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .collection('history');
  }

  @override
  Future<List<DecisionTemplate>> getTemplates() async {
    final col = await _templatesCollection();
    final snap = await col.orderBy('createdAt').get();
    if (snap.docs.isEmpty) {
      final starters = DecisionRepository.buildStarterTemplates();
      for (final template in starters) {
        await col.doc(template.id).set(template.toJson());
      }
      return starters;
    }
    return snap.docs
        .map((doc) => DecisionTemplate.fromJson(doc.data()))
        .toList();
  }

  @override
  Future<void> saveTemplate(DecisionTemplate template) async {
    final col = await _templatesCollection();
    await col.doc(template.id).set(template.toJson(), SetOptions(merge: true));
  }

  @override
  Future<void> deleteTemplate(String templateId) async {
    final col = await _templatesCollection();
    await col.doc(templateId).delete();
  }

  @override
  Future<List<DecisionOutcome>> getHistory({int limit = 50}) async {
    final col = await _historyCollection();
    final snap = await col
        .orderBy('timestamp', descending: true)
        .limit(limit)
        .get();
    return snap.docs
        .map((doc) => DecisionOutcome.fromJson(doc.data()))
        .toList();
  }

  static const int _maxFirestoreImageBase64Length = 650000;

  Map<String, dynamic> _toFirestoreOutcomeJson(DecisionOutcome outcome) {
    final data = outcome.toJson();
    final imageBase64 = data['imageBase64'] as String?;
    if (imageBase64 != null &&
        imageBase64.length > _maxFirestoreImageBase64Length) {
      data.remove('imageBase64');
    }
    return data;
  }

  @override
  Future<void> saveOutcome(DecisionOutcome outcome) async {
    final col = await _historyCollection();
    await col
        .doc(outcome.id)
        .set(_toFirestoreOutcomeJson(outcome), SetOptions(merge: true));
  }

  @override
  Future<void> deleteOutcome(String outcomeId) async {
    final col = await _historyCollection();
    await col.doc(outcomeId).delete();
  }

  @override
  Future<void> clearHistory() async {
    final col = await _historyCollection();
    final snap = await col.get();
    if (snap.docs.isEmpty) return;
    final batch = FirebaseFirestore.instance.batch();
    for (final doc in snap.docs) {
      batch.delete(doc.reference);
    }
    await batch.commit();
  }
}
