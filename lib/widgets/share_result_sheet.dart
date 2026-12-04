import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

import '../models/decision_outcome.dart';
import '../services/result_share_service.dart';

class ShareResultSheet extends StatefulWidget {
  final DecisionOutcome outcome;
  final ResultShareService shareService;

  const ShareResultSheet({
    super.key,
    required this.outcome,
    this.shareService = const ResultShareService(),
  });

  static Future<void> show(
    BuildContext context, {
    required DecisionOutcome outcome,
    ResultShareService shareService = const ResultShareService(),
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => ShareResultSheet(
        outcome: outcome,
        shareService: shareService,
      ),
    );
  }

  @override
  State<ShareResultSheet> createState() => _ShareResultSheetState();
}

class _ShareResultSheetState extends State<ShareResultSheet> {
  final GlobalKey _cardBoundaryKey = GlobalKey();
  bool _includeImageCard = true;
  bool _isSharing = false;
  String? _statusMessage;

  Future<Uint8List?> _captureResultCardBytes() async {
    try {
      final renderObject = _cardBoundaryKey.currentContext?.findRenderObject();
      if (renderObject is! RenderRepaintBoundary) return null;
      final image = await renderObject.toImage(pixelRatio: 2.5);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      return byteData?.buffer.asUint8List();
    } catch (_) {
      return null;
    }
  }

  Future<void> _shareToSocial(SocialPlatform platform) async {
    if (_isSharing) return;
    setState(() {
      _isSharing = true;
      _statusMessage = null;
    });

    try {
      final text = widget.shareService.formatShareText(widget.outcome);
      if (platform == SocialPlatform.facebook) {
        // Facebook's web/app sharer sometimes ignores prefilled quote text,
        // so copying to clipboard ensures users can paste immediately.
        await Clipboard.setData(ClipboardData(text: text));
      }
      final launched = await widget.shareService.shareToPlatform(
        platform,
        widget.outcome,
      );
      if (!mounted) return;
      if (launched) {
        setState(() {
          _isSharing = false;
          _statusMessage = platform == SocialPlatform.facebook
              ? 'Opened Facebook (summary also copied to clipboard).'
              : 'Opened ${platform.label}.';
        });
      } else {
        setState(() {
          _isSharing = false;
          _statusMessage =
              'Could not open ${platform.label}. Try "More Apps" or "Copy Text".';
        });
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isSharing = false;
        _statusMessage =
            'Could not launch ${platform.label}. Try "More Apps" or "Copy Text".';
      });
    }
  }

  Future<void> _shareViaSystem() async {
    if (_isSharing) return;
    setState(() {
      _isSharing = true;
      _statusMessage = null;
    });

    try {
      final cardBytes =
          _includeImageCard ? await _captureResultCardBytes() : null;
      await widget.shareService.shareViaSystem(
        widget.outcome,
        cardImageBytes: cardBytes,
      );
      if (!mounted) return;
      setState(() {
        _isSharing = false;
        _statusMessage = 'Opened system share sheet.';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSharing = false;
        _statusMessage = 'Unable to share right now: $e';
      });
    }
  }

  Future<void> _copySummary() async {
    final text = widget.shareService.formatShareText(widget.outcome);
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    setState(() {
      _statusMessage = 'Result summary copied to clipboard.';
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final shareText = widget.shareService.formatShareText(widget.outcome);

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.78,
      minChildSize: 0.5,
      maxChildSize: 0.94,
      builder: (context, scrollController) {
        return SingleChildScrollView(
          controller: scrollController,
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: colorScheme.outlineVariant,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Icon(Icons.share_rounded, color: colorScheme.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Share Decision Result',
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Share directly to',
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: SocialPlatform.values.map((platform) {
                  return Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(
                        right: platform == SocialPlatform.values.last ? 0 : 8,
                      ),
                      child: _SocialShareButton(
                        platform: platform,
                        disabled: _isSharing,
                        onTap: () => _shareToSocial(platform),
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _isSharing ? null : _shareViaSystem,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                      ),
                      icon: _isSharing
                          ? SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: colorScheme.onPrimary,
                              ),
                            )
                          : const Icon(Icons.ios_share_rounded, size: 18),
                      label: const Text('More Apps'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _isSharing ? null : _copySummary,
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                      ),
                      icon: const Icon(Icons.copy_rounded, size: 18),
                      label: const Text('Copy Text'),
                    ),
                  ),
                ],
              ),
              if (_statusMessage != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: colorScheme.secondaryContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.info_outline_rounded,
                        size: 18,
                        color: colorScheme.onSecondaryContainer,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _statusMessage!,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSecondaryContainer,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 14),
              RepaintBoundary(
                key: _cardBoundaryKey,
                child: _ShareableResultCard(outcome: widget.outcome),
              ),
              const SizedBox(height: 6),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                value: _includeImageCard,
                onChanged: (value) => setState(() => _includeImageCard = value),
                title: Text(
                  'Attach result card image',
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                subtitle: Text(
                  'Includes this visual card when using More Apps share',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Text Preview',
                style: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: colorScheme.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: colorScheme.outlineVariant),
                ),
                child: SelectableText(
                  shareText,
                  style: theme.textTheme.bodySmall?.copyWith(
                    height: 1.4,
                    color: colorScheme.onSurface,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _SocialShareButton extends StatelessWidget {
  final SocialPlatform platform;
  final bool disabled;
  final VoidCallback onTap;

  const _SocialShareButton({
    required this.platform,
    required this.disabled,
    required this.onTap,
  });

  Widget _buildGlyph() {
    switch (platform) {
      case SocialPlatform.whatsapp:
        return const Icon(Icons.chat_rounded, color: Colors.white, size: 22);
      case SocialPlatform.twitter:
        return const Text(
          'X',
          style: TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.w900,
          ),
        );
      case SocialPlatform.linkedin:
        return const Text(
          'in',
          style: TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.w900,
          ),
        );
      case SocialPlatform.facebook:
        return const Text(
          'f',
          style: TextStyle(
            color: Colors.white,
            fontSize: 20,
            fontWeight: FontWeight.w900,
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Material(
      color: colorScheme.surfaceContainerLow,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: disabled ? null : onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: colorScheme.outlineVariant),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: platform.brandColor,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: _buildGlyph(),
              ),
              const SizedBox(height: 6),
              Text(
                platform.shortLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ShareableResultCard extends StatelessWidget {
  final DecisionOutcome outcome;

  const _ShareableResultCard({required this.outcome});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: <Color>[
            colorScheme.primaryContainer,
            colorScheme.secondaryContainer,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: colorScheme.primary.withValues(alpha: 0.35),
          width: 1.4,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: colorScheme.primary,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.auto_awesome_rounded,
                      size: 13,
                      color: colorScheme.onPrimary,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'Help Me Decide',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colorScheme.onPrimary,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  outcome.templateName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.end,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: colorScheme.onPrimaryContainer,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (outcome.isMultiQuestion)
            ...outcome.questionOutcomes.take(3).map(
                  (q) => Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: colorScheme.surface.withValues(alpha: 0.85),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${q.questionTitle}: ${q.winningChoice}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.labelLarge?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '${q.winningPercentage}%',
                            style: theme.textTheme.labelLarge?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: colorScheme.primary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                )
          else ...[
            if (outcome.prompt.trim().isNotEmpty) ...[
              Text(
                outcome.prompt,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.onPrimaryContainer.withValues(alpha: 0.85),
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),
            ],
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Text(
                    outcome.winningChoice,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: colorScheme.onPrimaryContainer,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  '${outcome.winningPercentage}%',
                  style: theme.textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w900,
                    color: colorScheme.primary,
                  ),
                ),
              ],
            ),
            if (outcome.rankedOptions.length > 1) ...[
              const SizedBox(height: 10),
              ...outcome.rankedOptions.take(3).map(
                    (opt) => Padding(
                      padding: const EdgeInsets.only(bottom: 5),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              opt.option,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: colorScheme.onPrimaryContainer,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '${opt.percentage}%',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: colorScheme.onPrimaryContainer,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
            ],
          ],
        ],
      ),
    );
  }
}
