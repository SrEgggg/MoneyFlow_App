import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:savings_app/app/theme.dart';

void main() {
  double contrast(Color a, Color b) {
    final x = a.computeLuminance();
    final y = b.computeLuminance();
    return ((x > y ? x : y) + .05) / ((x > y ? y : x) + .05);
  }

  for (final entry in [('dark', AppTheme.dark), ('light', AppTheme.light)]) {
    test('${entry.$1} theme keeps text readable on semantic surfaces', () {
      final c = entry.$2.colorScheme;
      for (final pair in [
        (c.primary, c.onPrimary),
        (c.secondary, c.onSecondary),
        (c.error, c.onError),
        (c.surfaceContainer, c.onSurfaceVariant),
      ]) {
        expect(contrast(pair.$1, pair.$2), greaterThanOrEqualTo(4.5));
      }
    });
  }
}
