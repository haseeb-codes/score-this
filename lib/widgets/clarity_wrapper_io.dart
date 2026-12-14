import 'dart:io';

import 'package:clarity_flutter/clarity_flutter.dart';
import 'package:flutter/material.dart';

/// Wraps [app] with Microsoft Clarity's [ClarityWidget] on Android & iOS.
Widget buildClarityApp({
  required Widget app,
  required String projectId,
}) {
  if (Platform.isAndroid || Platform.isIOS) {
    final config = ClarityConfig(
      projectId: projectId,
      logLevel: LogLevel.None,
    );
    return ClarityWidget(
      app: app,
      clarityConfig: config,
    );
  }
  return app;
}
