import 'package:flutter/material.dart';

import '../../features/shared/brand.dart';

abstract final class AppTheme {
  static ThemeData light() => _build(Brightness.light);

  static ThemeData dark() => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final light = brightness == Brightness.light;
    final seeded = ColorScheme.fromSeed(
      seedColor: Brand.green,
      brightness: brightness,
    );
    final colorScheme = light
        ? seeded.copyWith(
            primary: Brand.green,
            primaryContainer: const Color(0xFFC9F2E1),
            onPrimaryContainer: Brand.deepGreen,
            secondaryContainer: const Color(0xFFFFEBB0),
            onSecondaryContainer: const Color(0xFF3F2E00),
          )
        : seeded;
    final base = ThemeData(brightness: brightness, fontFamily: 'Rubik');
    TextStyle? strong(TextStyle? style) =>
        style?.copyWith(fontWeight: FontWeight.w700, letterSpacing: -.3);
    TextStyle? plain(TextStyle? style) => style?.copyWith(letterSpacing: 0);
    final text = base.textTheme;
    final textTheme = text.copyWith(
      headlineMedium: strong(text.headlineMedium),
      headlineSmall: strong(text.headlineSmall),
      titleLarge: strong(text.titleLarge),
      titleMedium: plain(text.titleMedium),
      titleSmall: plain(text.titleSmall),
      bodyLarge: plain(text.bodyLarge),
      bodyMedium: plain(text.bodyMedium),
      bodySmall: plain(text.bodySmall),
      labelLarge: plain(text.labelLarge),
      labelMedium: plain(text.labelMedium),
    );

    final inputBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
    );
    final buttonStyle = ButtonStyle(
      minimumSize: const WidgetStatePropertyAll(Size(48, 48)),
      shape: WidgetStatePropertyAll(
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );

    return ThemeData(
      useMaterial3: true,
      fontFamily: 'Rubik',
      textTheme: textTheme,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: brightness == Brightness.light
          ? const Color(0xFFF5F9F6)
          : null,
      appBarTheme: const AppBarTheme(
        centerTitle: false,
        scrolledUnderElevation: 0,
      ),
      visualDensity: VisualDensity.standard,
      cardTheme: CardThemeData(
        elevation: 0,
        margin: EdgeInsets.zero,
        color: brightness == Brightness.light
            ? Colors.white
            : colorScheme.surfaceContainer,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: colorScheme.outlineVariant),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: brightness == Brightness.light
            ? Colors.white
            : colorScheme.surfaceContainer,
        border: inputBorder,
        enabledBorder: inputBorder.copyWith(
          borderSide: BorderSide(color: colorScheme.outline),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(style: buttonStyle),
      outlinedButtonTheme: OutlinedButtonThemeData(style: buttonStyle),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: light ? Colors.white : null,
        elevation: light ? 8 : null,
        shadowColor: Colors.black45,
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: light ? Colors.white : null,
      ),
      chipTheme: ChipThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      dialogTheme: DialogThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      ),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}
