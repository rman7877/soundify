import 'package:flutter/material.dart';

final lightTheme = _buildTheme(Brightness.light);
final darkTheme = _buildTheme(Brightness.dark);

ColorScheme _colorScheme(Brightness brightness) {
  final colors = ColorScheme.fromSeed(
    seedColor: const Color(0xffb498f3),
    brightness: brightness,
  );

  if (brightness == Brightness.dark) {
    return colors.copyWith(
      surface: const Color(0xff0f1117),
      onSurface: const Color(0xffe9ecf5),
      onSurfaceVariant: const Color(0xffa6aec1),
      surfaceContainerLowest: const Color(0xff0b0d12),
      surfaceContainerLow: const Color(0xff171a23),
      surfaceContainer: const Color(0xff1c202b),
      surfaceContainerHigh: const Color(0xff232735),
      surfaceContainerHighest: const Color(0xff2b3040),
      outline: const Color(0xff787f94),
      outlineVariant: const Color(0xff2b3040),
    );
  }

  return colors.copyWith(
    surface: const Color(0xfff6f7fc),
    onSurface: const Color(0xff1b1e2a),
    onSurfaceVariant: const Color(0xff555d72),
    surfaceContainerLowest: Colors.white,
    surfaceContainerLow: Colors.white,
    surfaceContainer: const Color(0xffeef0f7),
    surfaceContainerHigh: const Color(0xffe8ebf4),
    surfaceContainerHighest: const Color(0xffe0e4ef),
    outline: const Color(0xff777f94),
    outlineVariant: const Color(0xffd8dce8),
  );
}

ThemeData _buildTheme(Brightness brightness) {
  final colors = _colorScheme(brightness);
  final theme = ThemeData(
    useMaterial3: true,
    colorScheme: colors,
    fontFamily: 'Vazirmatn',
  );
  final text = theme.textTheme;
  final typography = text.copyWith(
    displayLarge: _withWeight(text.displayLarge, FontWeight.w800),
    displayMedium: _withWeight(text.displayMedium, FontWeight.w800),
    displaySmall: _withWeight(text.displaySmall, FontWeight.w800),
    headlineLarge: _withWeight(text.headlineLarge, FontWeight.w800),
    headlineMedium: _withWeight(text.headlineMedium, FontWeight.w800),
    headlineSmall: _withWeight(text.headlineSmall, FontWeight.w700),
    titleLarge: _withWeight(text.titleLarge, FontWeight.w700),
    titleMedium: _withWeight(text.titleMedium, FontWeight.w600),
    titleSmall: _withWeight(text.titleSmall, FontWeight.w600),
    labelLarge: _withWeight(text.labelLarge, FontWeight.w600),
    labelMedium: _withWeight(text.labelMedium, FontWeight.w500),
    labelSmall: _withWeight(text.labelSmall, FontWeight.w500),
  );
  final border = BorderSide(color: colors.outlineVariant);
  const pill = StadiumBorder();
  const fieldBorder = OutlineInputBorder(
    borderRadius: BorderRadius.all(Radius.circular(18)),
  );

  return theme.copyWith(
    scaffoldBackgroundColor: colors.surface,
    textTheme: typography,
    appBarTheme: AppBarThemeData(
      backgroundColor: colors.surface,
      foregroundColor: colors.onSurface,
      surfaceTintColor: Colors.transparent,
      titleTextStyle: typography.titleLarge?.copyWith(color: colors.onSurface),
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      color: colors.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: border,
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: colors.surfaceContainerLow,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(28),
        side: border,
      ),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: colors.surfaceContainerHigh,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: border,
      ),
    ),
    inputDecorationTheme: InputDecorationThemeData(
      filled: true,
      fillColor: colors.surfaceContainer,
      border: fieldBorder,
      enabledBorder: fieldBorder.copyWith(borderSide: border),
    ),
    chipTheme: theme.chipTheme.copyWith(shape: pill, side: border),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        shape: pill,
        textStyle: typography.labelLarge,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        shape: pill,
        textStyle: typography.labelLarge,
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: colors.surfaceContainerLow,
      indicatorColor: colors.secondaryContainer,
    ),
  );
}

// Set the variable font's weight axis alongside the Material text weight.
TextStyle? _withWeight(TextStyle? style, FontWeight weight) => style?.copyWith(
  fontWeight: weight,
  fontVariations: [FontVariation('wght', weight.value.toDouble())],
);
