import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qr_ops/app/theme/app_theme.dart';
import 'package:qr_ops/features/auth/qr_account_page.dart';
import 'package:qr_ops/features/shared/brand.dart';
import 'package:qr_ops/features/shared/content_type_look.dart';
import 'package:qr_ops/features/shared/empty_state.dart';
import 'package:qr_ops/features/shared/save_celebration.dart';

double _contrast(Color a, Color b) {
  final (x, y) = (a.computeLuminance() + .05, b.computeLuminance() + .05);
  return x > y ? x / y : y / x;
}

void main() {
  test('texts of the theme stay readable over their backgrounds', () {
    for (final theme in [AppTheme.light(), AppTheme.dark()]) {
      final c = theme.colorScheme;
      for (final (text, background) in [
        (c.onPrimary, c.primary),
        (c.primary, theme.scaffoldBackgroundColor),
        (c.onPrimaryContainer, c.primaryContainer),
        (c.onSecondaryContainer, c.secondaryContainer),
        (c.onSurface, c.surface),
      ]) {
        expect(_contrast(text, background), greaterThanOrEqualTo(4.5));
      }
      expect(theme.textTheme.bodyMedium?.fontFamily, 'Rubik');
      expect(theme.textTheme.titleLarge?.fontWeight, FontWeight.w700);
    }
    expect(_contrast(Brand.deepGreen, Brand.sun), greaterThanOrEqualTo(4.5));
  });

  testWidgets('type names stay readable over their tints', (tester) async {
    for (final theme in [AppTheme.light(), AppTheme.dark()]) {
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: const Scaffold(body: SizedBox()),
        ),
      );
      await tester.pumpAndSettle();
      final context = tester.element(find.byType(SizedBox).last);
      for (final type in ContentTypeLook.types) {
        final look = ContentTypeLook.of(type);
        expect(
          _contrast(look.color(context), look.tint(context)),
          greaterThanOrEqualTo(4),
          reason: '$type ${theme.brightness}',
        );
      }
    }
  });

  testWidgets('the celebration ends by itself and respects reduced motion', (
    tester,
  ) async {
    Future<void> show(int count, {bool still = false}) => tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: still),
          child: SaveCelebration(count: count, child: const Text('QR')),
        ),
      ),
    );
    await show(0);
    expect(tester.hasRunningAnimations, isFalse);
    await show(1);
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pumpAndSettle();
    expect(tester.hasRunningAnimations, isFalse);
    await show(2, still: true);
    await tester.pump();
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('the empty state fits in a short space with large text', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(2)),
          child: Center(
            child: SizedBox(
              width: 240,
              height: 120,
              child: EmptyState(icon: Icons.history, text: 'Nada por aqui.'),
            ),
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('the dark theme can be turned on without an account', (
    tester,
  ) async {
    ThemeMode? chosen;
    await tester.pumpWidget(
      MaterialApp(
        home: QrAccountPage(
          auth: null,
          onThemeModeChanged: (mode) => chosen = mode,
        ),
      ),
    );
    await tester.tap(find.text('Tema escuro'));
    expect(chosen, ThemeMode.dark);
  });
}
