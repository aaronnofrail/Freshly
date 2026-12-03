import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'freshly_app.dart';
import 'preview/preview_app.dart';
import 'preview/preview_overrides.dart';

void main() {
  if (!kIsWeb) {
    runApp(const ProviderScope(child: FreshlyMobileApp()));
    return;
  }

  runApp(
    ProviderScope(
      overrides: buildFreshlyPreviewOverrides(),
      child: const FreshlyPreviewApp(),
    ),
  );
}
