import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import 'supabase_config.dart';

enum AppInstallSource {
  playStore,
  website,
  unknown,
}

class AppVersionInfo {
  final String version;
  final int buildNumber;
  final AppInstallSource installSource;

  const AppVersionInfo({
    required this.version,
    required this.buildNumber,
    this.installSource = AppInstallSource.unknown,
  });

  String get displayLabel => 'v$version ($buildNumber)';
}

class AppReleaseConfig {
  final String platform;
  final String minSupportedVersion;
  final int minSupportedBuild;
  final String latestVersion;
  final int latestBuild;
  final bool forceUpdate;
  final String updateTitle;
  final String updateMessage;
  final String? releaseNotes;
  final String? playStoreUrl;
  final String? websiteDownloadUrl;

  const AppReleaseConfig({
    required this.platform,
    required this.minSupportedVersion,
    required this.minSupportedBuild,
    required this.latestVersion,
    required this.latestBuild,
    required this.forceUpdate,
    required this.updateTitle,
    required this.updateMessage,
    this.releaseNotes,
    this.playStoreUrl,
    this.websiteDownloadUrl,
  });

  factory AppReleaseConfig.fromMap(Map<String, dynamic> map) {
    String? cleanUrl(Object? raw) {
      final value = (raw as String?)?.trim();
      if (value == null || value.isEmpty) return null;
      return value;
    }

    final rawNotes = (map['release_notes'] as String?)?.trim();
    return AppReleaseConfig(
      platform: (map['platform'] as String? ?? 'android').trim().toLowerCase(),
      minSupportedVersion:
          (map['min_supported_version'] as String? ?? '0.1.0').trim(),
      minSupportedBuild: (map['min_supported_build'] as num?)?.toInt() ?? 1,
      latestVersion: (map['latest_version'] as String? ?? '0.2.0').trim(),
      latestBuild: (map['latest_build'] as num?)?.toInt() ?? 2,
      forceUpdate: map['force_update'] == true,
      updateTitle:
          (map['update_title'] as String? ?? 'Update Required').trim(),
      updateMessage: (map['update_message'] as String? ??
              'A new version of score-it is available. Please update to continue.')
          .trim(),
      releaseNotes:
          (rawNotes != null && rawNotes.isNotEmpty) ? rawNotes : null,
      playStoreUrl: cleanUrl(map['play_store_url']),
      websiteDownloadUrl: cleanUrl(map['website_download_url']),
    );
  }
}

enum AppUpdateStatus {
  upToDate,
  optionalAvailable,
  forceRequired,
}

class AppUpdateCheckResult {
  final AppUpdateStatus status;
  final AppVersionInfo currentVersion;
  final AppReleaseConfig config;

  const AppUpdateCheckResult({
    required this.status,
    required this.currentVersion,
    required this.config,
  });

  bool get isForceRequired => status == AppUpdateStatus.forceRequired;
  bool get isOptionalAvailable => status == AppUpdateStatus.optionalAvailable;

  String? get primaryDownloadUrl {
    final playUrl = config.playStoreUrl;
    final webUrl = config.websiteDownloadUrl;
    if (currentVersion.installSource == AppInstallSource.playStore) {
      return playUrl ?? webUrl;
    }
    return webUrl ?? playUrl;
  }

  String get primaryButtonLabel {
    final primary = primaryDownloadUrl;
    if (primary != null && primary == config.playStoreUrl) {
      return 'Update on Google Play';
    }
    if (primary != null && primary == config.websiteDownloadUrl) {
      return 'Download Latest APK';
    }
    return 'Update Now';
  }

  String? get secondaryDownloadUrl {
    final playUrl = config.playStoreUrl;
    final webUrl = config.websiteDownloadUrl;
    final primary = primaryDownloadUrl;
    if (playUrl == null || webUrl == null || playUrl == webUrl) {
      return null;
    }
    return primary == playUrl ? webUrl : playUrl;
  }

  String? get secondaryButtonLabel {
    final secondary = secondaryDownloadUrl;
    if (secondary == null) return null;
    return secondary == config.playStoreUrl
        ? 'Or Update on Google Play'
        : 'Or Download APK from Website';
  }
}

/// Checks `public.app_release_config` in Supabase against the installed app
/// version & build number to enforce required updates or prompt optional ones
/// for both Play Store and direct website APK installs.
class AppUpdateService {
  static const String fallbackVersion = '0.2.0';
  static const int fallbackBuildNumber = 2;
  static const MethodChannel _appInfoChannel =
      MethodChannel('com.scorethis.app/app_info');

  final SupabaseClient? _clientOverride;
  final Future<AppVersionInfo> Function()? _versionInfoProvider;
  final Future<AppReleaseConfig?> Function(String platform)? _configFetcher;
  final Future<bool> Function(Uri uri)? _urlLauncher;

  AppVersionInfo? _cachedVersionInfo;

  AppUpdateService({
    SupabaseClient? client,
    Future<AppVersionInfo> Function()? versionInfoProvider,
    Future<AppReleaseConfig?> Function(String platform)? configFetcher,
    Future<bool> Function(Uri uri)? urlLauncher,
  })  : _clientOverride = client,
        _versionInfoProvider = versionInfoProvider,
        _configFetcher = configFetcher,
        _urlLauncher = urlLauncher;

  bool get isConfigured =>
      _configFetcher != null ||
      _clientOverride != null ||
      SupabaseConfig.isInitialized;

  SupabaseClient get _client => _clientOverride ?? Supabase.instance.client;

  static String currentPlatformKey() {
    if (kIsWeb) return 'web';
    switch (defaultTargetPlatform) {
      case TargetPlatform.iOS:
        return 'ios';
      case TargetPlatform.android:
      default:
        return 'android';
    }
  }

  Future<AppVersionInfo> getInstalledVersionInfo() async {
    if (_cachedVersionInfo != null) return _cachedVersionInfo!;
    if (_versionInfoProvider != null) {
      _cachedVersionInfo = await _versionInfoProvider();
      return _cachedVersionInfo!;
    }

    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      try {
        final raw =
            await _appInfoChannel.invokeMapMethod<String, dynamic>('getAppInfo');
        if (raw != null) {
          final versionName =
              (raw['versionName'] as String?)?.trim() ?? fallbackVersion;
          final buildNumber =
              (raw['buildNumber'] as num?)?.toInt() ?? fallbackBuildNumber;
          final sourceStr = (raw['installSource'] as String?)?.trim();
          final source = sourceStr == 'play_store'
              ? AppInstallSource.playStore
              : AppInstallSource.website;
          _cachedVersionInfo = AppVersionInfo(
            version: versionName.isEmpty ? fallbackVersion : versionName,
            buildNumber: buildNumber > 0 ? buildNumber : fallbackBuildNumber,
            installSource: source,
          );
          return _cachedVersionInfo!;
        }
      } catch (_) {
        // Fallback to compiled version metadata if channel is unavailable.
      }
    }

    _cachedVersionInfo = const AppVersionInfo(
      version: fallbackVersion,
      buildNumber: fallbackBuildNumber,
      installSource: AppInstallSource.unknown,
    );
    return _cachedVersionInfo!;
  }

  Future<AppUpdateCheckResult?> checkForUpdate() async {
    if (!isConfigured) return null;
    try {
      final installed = await getInstalledVersionInfo();
      final platform = currentPlatformKey();
      final config = _configFetcher != null
          ? await _configFetcher(platform)
          : await _fetchConfigFromSupabase(platform);
      if (config == null) return null;
      return evaluateUpdate(installed: installed, config: config);
    } catch (e) {
      debugPrint('App update check skipped: $e');
      return null;
    }
  }

  Future<AppReleaseConfig?> _fetchConfigFromSupabase(String platform) async {
    final row = await _client
        .from('app_release_config')
        .select()
        .eq('platform', platform)
        .maybeSingle();
    if (row == null) return null;
    return AppReleaseConfig.fromMap(row);
  }

  /// Launches a validated external update URL (Play Store or Website APK).
  Future<bool> openUpdateUrl(String? rawUrl) async {
    final trimmed = rawUrl?.trim();
    if (trimmed == null || trimmed.isEmpty) return false;
    final uri = Uri.tryParse(trimmed);
    if (uri == null) return false;
    final scheme = uri.scheme.toLowerCase();
    if (scheme != 'https' && scheme != 'http' && scheme != 'market') {
      return false;
    }
    if (_urlLauncher != null) {
      return _urlLauncher(uri);
    }
    return launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  static AppUpdateCheckResult evaluateUpdate({
    required AppVersionInfo installed,
    required AppReleaseConfig config,
  }) {
    final belowMinimum = isVersionBelow(
      currentVersion: installed.version,
      currentBuild: installed.buildNumber,
      targetVersion: config.minSupportedVersion,
      targetBuild: config.minSupportedBuild,
    );
    final belowLatest = isVersionBelow(
      currentVersion: installed.version,
      currentBuild: installed.buildNumber,
      targetVersion: config.latestVersion,
      targetBuild: config.latestBuild,
    );

    final AppUpdateStatus status;
    if (belowMinimum || (config.forceUpdate && belowLatest)) {
      status = AppUpdateStatus.forceRequired;
    } else if (belowLatest) {
      status = AppUpdateStatus.optionalAvailable;
    } else {
      status = AppUpdateStatus.upToDate;
    }

    return AppUpdateCheckResult(
      status: status,
      currentVersion: installed,
      config: config,
    );
  }

  static bool isVersionBelow({
    required String currentVersion,
    required int currentBuild,
    required String targetVersion,
    required int targetBuild,
  }) {
    final semverComparison =
        compareSemanticVersions(currentVersion, targetVersion);
    if (semverComparison < 0) return true;
    if (semverComparison > 0) return false;
    return currentBuild < targetBuild;
  }

  static int compareSemanticVersions(String a, String b) {
    final partsA = _parseSemver(a);
    final partsB = _parseSemver(b);
    for (var i = 0; i < 3; i++) {
      if (partsA[i] != partsB[i]) {
        return partsA[i].compareTo(partsB[i]);
      }
    }
    return 0;
  }

  static List<int> _parseSemver(String raw) {
    final core = raw.split('+').first.split('-').first.trim();
    final segments = core.split('.');
    return List<int>.generate(3, (index) {
      if (index >= segments.length) return 0;
      return int.tryParse(segments[index].trim()) ?? 0;
    });
  }
}
