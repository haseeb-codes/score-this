import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/decision_outcome.dart';

enum SocialPlatform {
  whatsapp,
  twitter,
  linkedin,
  facebook;

  String get label {
    switch (this) {
      case SocialPlatform.whatsapp:
        return 'WhatsApp';
      case SocialPlatform.twitter:
        return 'X / Twitter';
      case SocialPlatform.linkedin:
        return 'LinkedIn';
      case SocialPlatform.facebook:
        return 'Facebook';
    }
  }

  String get shortLabel {
    switch (this) {
      case SocialPlatform.whatsapp:
        return 'WhatsApp';
      case SocialPlatform.twitter:
        return 'X';
      case SocialPlatform.linkedin:
        return 'LinkedIn';
      case SocialPlatform.facebook:
        return 'Facebook';
    }
  }

  Color get brandColor {
    switch (this) {
      case SocialPlatform.whatsapp:
        return const Color(0xFF25D366);
      case SocialPlatform.twitter:
        return const Color(0xFF111827);
      case SocialPlatform.linkedin:
        return const Color(0xFF0A66C2);
      case SocialPlatform.facebook:
        return const Color(0xFF1877F2);
    }
  }
}

typedef ExternalUriLauncher = Future<bool> Function(Uri uri);
typedef SystemShareDelegate = Future<void> Function({
  required String text,
  required String subject,
  Uint8List? imageBytes,
});

class ResultShareService {
  final ExternalUriLauncher? _uriLauncher;
  final SystemShareDelegate? _systemShareDelegate;

  const ResultShareService({
    ExternalUriLauncher? uriLauncher,
    SystemShareDelegate? systemShareDelegate,
  })  : _uriLauncher = uriLauncher,
        _systemShareDelegate = systemShareDelegate;

  String formatShareText(DecisionOutcome outcome) {
    final buffer = StringBuffer();
    if (outcome.isMultiQuestion) {
      buffer.writeln(
        'Help Me Decide • ${outcome.templateName} (${outcome.questionOutcomes.length} questions)',
      );
      buffer.writeln();
      for (var i = 0; i < outcome.questionOutcomes.length; i++) {
        final q = outcome.questionOutcomes[i];
        final scoreSuffix =
            q.score != null ? ' • Score ${q.score!.toStringAsFixed(2)}' : '';
        buffer.writeln(
          '${i + 1}. ${q.questionTitle}: ${q.winningChoice} (${q.winningPercentage}%$scoreSuffix)',
        );
      }
    } else {
      buffer.writeln('Help Me Decide • ${outcome.templateName}');
      if (outcome.prompt.trim().isNotEmpty) {
        buffer.writeln('Question: ${outcome.prompt.trim()}');
      }
      buffer.writeln(
        'Top Choice: ${outcome.winningChoice} (${outcome.winningPercentage}%)',
      );
      final ranked = outcome.rankedOptions;
      if (ranked.length > 1) {
        buffer.writeln();
        buffer.writeln('Breakdown:');
        final limit = ranked.length > 5 ? 5 : ranked.length;
        for (var i = 0; i < limit; i++) {
          final item = ranked[i];
          buffer.writeln('${i + 1}. ${item.option} — ${item.percentage}%');
        }
        if (ranked.length > limit) {
          buffer.writeln('+${ranked.length - limit} more options');
        }
      }
    }

    buffer.writeln();
    buffer.write('Decided with Help Me Decide #HelpMeDecide');
    return buffer.toString();
  }

  String formatShareSubject(DecisionOutcome outcome) {
    return 'Help Me Decide: ${outcome.templateName} — ${outcome.winningChoice}';
  }

  Uri buildPlatformUri(SocialPlatform platform, String shareText) {
    switch (platform) {
      case SocialPlatform.whatsapp:
        return Uri.https('wa.me', '/', <String, String>{
          'text': shareText,
        });
      case SocialPlatform.twitter:
        return Uri.https('twitter.com', '/intent/tweet', <String, String>{
          'text': shareText,
        });
      case SocialPlatform.linkedin:
        return Uri.https('www.linkedin.com', '/feed/', <String, String>{
          'shareActive': 'true',
          'mini': 'true',
          'text': shareText,
        });
      case SocialPlatform.facebook:
        return Uri.https(
          'www.facebook.com',
          '/sharer/sharer.php',
          <String, String>{
            'u': 'https://helpmedecide.app',
            'quote': shareText,
          },
        );
    }
  }

  Future<bool> shareToPlatform(
    SocialPlatform platform,
    DecisionOutcome outcome,
  ) async {
    final text = formatShareText(outcome);
    final uri = buildPlatformUri(platform, text);
    final launcher = _uriLauncher;
    if (launcher != null) {
      return launcher(uri);
    }
    return launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> shareViaSystem(
    DecisionOutcome outcome, {
    Uint8List? cardImageBytes,
  }) async {
    final text = formatShareText(outcome);
    final subject = formatShareSubject(outcome);
    final delegate = _systemShareDelegate;
    if (delegate != null) {
      await delegate(
        text: text,
        subject: subject,
        imageBytes: cardImageBytes,
      );
      return;
    }

    final files = (cardImageBytes != null && cardImageBytes.isNotEmpty)
        ? <XFile>[
            XFile.fromData(
              cardImageBytes,
              mimeType: 'image/png',
              name: 'help_me_decide_result.png',
            ),
          ]
        : null;

    await SharePlus.instance.share(
      ShareParams(
        text: text,
        subject: subject,
        files: files,
      ),
    );
  }
}
