import 'package:flutter/material.dart';

/// Web builds track usage via the Microsoft Clarity script in `web/index.html`
/// because `clarity_flutter` is Android/iOS only.
Widget buildClarityApp({
  required Widget app,
  required String projectId,
}) {
  return app;
}
