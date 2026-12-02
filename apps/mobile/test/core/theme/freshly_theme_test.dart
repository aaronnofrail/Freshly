import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:freshly_mobile/core/theme/freshly_theme.dart';

void main() {
  test('buildFreshlyTheme returns a Material 3 theme with themed cards', () {
    final theme = buildFreshlyTheme();

    expect(theme.useMaterial3, isTrue);
    expect(theme.cardTheme.shape, isA<RoundedRectangleBorder>());
    expect(theme.dialogTheme.shape, isA<RoundedRectangleBorder>());
  });
}
