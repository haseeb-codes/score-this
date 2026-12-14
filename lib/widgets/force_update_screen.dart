import 'package:flutter/material.dart';

import '../services/app_update_service.dart';

/// Full-screen non-dismissible gate displayed when a required update is
/// configured in Supabase (`public.app_release_config`).
class ForceUpdateScreen extends StatefulWidget {
  final AppUpdateCheckResult result;
  final Future<bool> Function(String? url) onOpenUpdateUrl;
  final Future<void> Function() onRetryCheck;

  const ForceUpdateScreen({
    super.key,
    required this.result,
    required this.onOpenUpdateUrl,
    required this.onRetryCheck,
  });

  @override
  State<ForceUpdateScreen> createState() => _ForceUpdateScreenState();
}

class _ForceUpdateScreenState extends State<ForceUpdateScreen> {
  bool _isChecking = false;
  String? _launchError;

  Future<void> _handleOpenUrl(String? url) async {
    setState(() => _launchError = null);
    final opened = await widget.onOpenUpdateUrl(url);
    if (!mounted) return;
    if (!opened) {
      setState(() {
        _launchError =
            'Could not open the update link automatically. Please check your browser or Play Store.';
      });
    }
  }

  Future<void> _handleRetry() async {
    if (_isChecking) return;
    setState(() {
      _isChecking = true;
      _launchError = null;
    });
    try {
      await widget.onRetryCheck();
    } finally {
      if (mounted) {
        setState(() => _isChecking = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final config = widget.result.config;
    final primaryUrl = widget.result.primaryDownloadUrl;
    final secondaryUrl = widget.result.secondaryDownloadUrl;
    final secondaryLabel = widget.result.secondaryButtonLabel;

    return PopScope(
      canPop: false,
      child: Scaffold(
        key: const Key('force_update_screen'),
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 72,
                        height: 72,
                        decoration: BoxDecoration(
                          color: colorScheme.primaryContainer,
                          borderRadius: BorderRadius.circular(24),
                        ),
                        child: Icon(
                          Icons.system_update_rounded,
                          size: 36,
                          color: colorScheme.onPrimaryContainer,
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      config.updateTitle,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      config.updateMessage,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                        height: 1.45,
                      ),
                    ),
                    const SizedBox(height: 18),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: colorScheme.surfaceContainerHighest
                            .withValues(alpha: 0.6),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Wrap(
                        alignment: WrapAlignment.center,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          Text(
                            'Installed: ${widget.result.currentVersion.displayLabel}',
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const Icon(Icons.arrow_forward_rounded, size: 16),
                          Text(
                            'Latest: v${config.latestVersion} (${config.latestBuild})',
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: colorScheme.primary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (config.releaseNotes != null) ...[
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: colorScheme.primaryContainer
                              .withValues(alpha: 0.35),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              "What's New",
                              style: theme.textTheme.labelLarge?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: colorScheme.onPrimaryContainer,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              config.releaseNotes!,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colorScheme.onSurface,
                                height: 1.4,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    if (_launchError != null) ...[
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: colorScheme.errorContainer,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          _launchError!,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colorScheme.onErrorContainer,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 24),
                    if (primaryUrl != null)
                      FilledButton.icon(
                        key: const Key('force_update_primary_button'),
                        onPressed: () => _handleOpenUrl(primaryUrl),
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 15),
                        ),
                        icon: Icon(
                          primaryUrl == config.playStoreUrl
                              ? Icons.shop_rounded
                              : Icons.download_rounded,
                        ),
                        label: Text(
                          widget.result.primaryButtonLabel,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    if (secondaryUrl != null && secondaryLabel != null) ...[
                      const SizedBox(height: 10),
                      OutlinedButton.icon(
                        key: const Key('force_update_secondary_button'),
                        onPressed: () => _handleOpenUrl(secondaryUrl),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                        icon: Icon(
                          secondaryUrl == config.playStoreUrl
                              ? Icons.shop_outlined
                              : Icons.download_outlined,
                          size: 18,
                        ),
                        label: Text(secondaryLabel),
                      ),
                    ],
                    const SizedBox(height: 12),
                    TextButton.icon(
                      key: const Key('force_update_retry_button'),
                      onPressed: _isChecking ? null : _handleRetry,
                      icon: _isChecking
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.refresh_rounded, size: 18),
                      label: const Text('Check Again'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
