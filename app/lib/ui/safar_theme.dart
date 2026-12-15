import 'package:flutter/material.dart';

class SafarColors {
  static const ivory = Color(0xFFFFF8ED);
  static const navy = Color(0xFF191B4C);
  static const mint = Color(0xFFA5E5DB);
  static const peach = Color(0xFFFFD098);
  static const lavender = Color(0xFFD7B8FF);
  static const sand = Color(0xFFF0E6D4);
  static const yellow = Color(0xFFFFCA36);
  static const coral = Color(0xFFFF7C7E);
  static const teal = Color(0xFF51C6B7);
  static const paper = Color(0xFFFFFDFA);
  static const muted = Color(0xFF565570);
  static const line = Color(0xFFD8D3CC);
  static const outline = Color(0xFF777389);
  static const error = Color(0xFF89351D);
  static const errorSurface = Color(0xFFFFE7D7);
}

class SafarTheme {
  static final latin = _build(arabic: false, calm: false);
  static final urdu = _build(arabic: true, calm: false);
  static final latinCalm = _build(arabic: false, calm: true);
  static final urduCalm = _build(arabic: true, calm: true);

  // Keep the scripted stimuli on their original visual and spatial baseline.
  static final trial = ThemeData(
    colorSchemeSeed: const Color(0xFF2E7D6B),
    useMaterial3: true,
    visualDensity: VisualDensity.comfortable,
  );

  static ThemeData _build({required bool arabic, required bool calm}) {
    const ink = SafarColors.navy;
    final scheme = ColorScheme.light(
      primary: ink,
      onPrimary: Colors.white,
      primaryContainer: calm ? SafarColors.sand : SafarColors.mint,
      onPrimaryContainer: ink,
      secondary: ink,
      onSecondary: Colors.white,
      secondaryContainer: calm ? SafarColors.paper : SafarColors.peach,
      onSecondaryContainer: ink,
      tertiary: ink,
      onTertiary: Colors.white,
      tertiaryContainer: calm ? SafarColors.sand : SafarColors.lavender,
      onTertiaryContainer: ink,
      surface: SafarColors.paper,
      onSurface: ink,
      onSurfaceVariant: SafarColors.muted,
      surfaceContainerHighest: calm ? SafarColors.paper : SafarColors.ivory,
      outline: SafarColors.outline,
      outlineVariant: SafarColors.line,
      error: SafarColors.error,
      onError: Colors.white,
      errorContainer: SafarColors.errorSurface,
      onErrorContainer: SafarColors.error,
    );
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      fontFamily: arabic ? 'Noto Sans Arabic' : 'DM Sans',
      fontFamilyFallback: const ['Noto Sans Arabic', 'DM Sans'],
      scaffoldBackgroundColor: calm ? SafarColors.paper : SafarColors.ivory,
      visualDensity: VisualDensity.standard,
      materialTapTargetSize: MaterialTapTargetSize.padded,
    );
    final type = base.textTheme.apply(bodyColor: ink, displayColor: ink);
    TextStyle style(double size, FontWeight weight, {double spacing = 0}) =>
        TextStyle(
          fontSize: size,
          fontWeight: weight,
          letterSpacing: arabic ? 0 : spacing,
          height: arabic ? 1.55 : (size >= 28 ? 1.12 : 1.4),
        );
    final text = type.copyWith(
      displaySmall: type.displaySmall!.merge(
        style(46, FontWeight.w800, spacing: -1.8),
      ),
      headlineLarge: type.headlineLarge!.merge(
        style(36, FontWeight.w800, spacing: -1.1),
      ),
      headlineMedium: type.headlineMedium!.merge(
        style(30, FontWeight.w800, spacing: -.8),
      ),
      headlineSmall: type.headlineSmall!.merge(
        style(25, FontWeight.w700, spacing: -.5),
      ),
      titleLarge: type.titleLarge!.merge(
        style(22, FontWeight.w700, spacing: -.35),
      ),
      titleMedium: type.titleMedium!.merge(style(18, FontWeight.w700)),
      bodyLarge: type.bodyLarge!.merge(style(17, FontWeight.w400)),
      bodyMedium: type.bodyMedium!.merge(style(15, FontWeight.w500)),
      labelLarge: type.labelLarge!.merge(style(15, FontWeight.w700)),
    );
    const shape = StadiumBorder();
    final button = ButtonStyle(
      minimumSize: const WidgetStatePropertyAll(Size(48, 52)),
      padding: const WidgetStatePropertyAll(
        EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      ),
      shape: WidgetStatePropertyAll(shape),
      textStyle: WidgetStatePropertyAll(text.labelLarge),
      side: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.focused)
            ? const BorderSide(color: Color(0xFF00766E), width: 3)
            : null,
      ),
    );
    OutlineInputBorder border(Color color, [double width = 1.3]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: color, width: width),
        );
    return base.copyWith(
      textTheme: text,
      focusColor: ink.withValues(alpha: .18),
      dividerColor: SafarColors.line,
      appBarTheme: const AppBarThemeData(
        backgroundColor: SafarColors.ivory,
        foregroundColor: ink,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
      ),
      filledButtonTheme: FilledButtonThemeData(style: button),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: button.copyWith(
          side: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.disabled)) {
              return const BorderSide(color: SafarColors.line);
            }
            return BorderSide(
              color: ink,
              width: states.contains(WidgetState.focused) ? 3 : 1.3,
            );
          }),
        ),
      ),
      textButtonTheme: TextButtonThemeData(style: button),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          minimumSize: const Size.square(48),
          foregroundColor: ink,
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: SafarColors.paper,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: const BorderSide(color: SafarColors.line),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: SafarColors.paper,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
        titleTextStyle: text.headlineSmall,
      ),
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: SafarColors.paper,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 18,
          vertical: 18,
        ),
        border: border(SafarColors.outline),
        enabledBorder: border(SafarColors.outline),
        focusedBorder: border(ink, 2.5),
        errorBorder: border(SafarColors.error, 2),
        focusedErrorBorder: border(SafarColors.error, 3),
        errorMaxLines: 5,
        errorStyle: text.bodyMedium!.copyWith(color: SafarColors.error),
        labelStyle: text.bodyMedium!.copyWith(color: SafarColors.muted),
        hintStyle: text.bodyLarge!.copyWith(color: SafarColors.muted),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: ink,
        linearTrackColor: SafarColors.mint,
        borderRadius: BorderRadius.all(Radius.circular(8)),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: SafarColors.paper,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
    );
  }
}
