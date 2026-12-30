import 'package:flutter/material.dart';

import 'akzent.dart';

/// Dark Lab: Graphit, Voltgrün und kompakte, gut lesbare Arbeitsdaten.
class VrtxFarben {
  static const akzent = Color(0xFF385000);
  static const akzentDunkel = Color(0xFFC7F464);
  static const flaecheHell = Color(0xFFE9ECE7);
  static const karteHell = Color(0xFFF7F8F4);
  static const fensterDunkel = Color(0xFF0B0D0C);
  static const karteDunkel = Color(0xFF141816);
  static const text = Color(0xFF151814);
  static const textDunkel = Color(0xFFF1F5EC);
  static const sekundaer = Color(0xFF4B5348);
  static const sekundaerDunkel = Color(0xFFA8B3A4);
  static const linieHell = Color(0xFFCBD1C7);
  static const linieDunkel = Color(0xFF303830);
  static const volt = Color(0xFFC7F464);
  static const warnung = Color(0xFFFFB86B);
}

class VrtxSchlafFarben extends ThemeExtension<VrtxSchlafFarben> {
  final Color tief;
  final Color leicht;
  final Color rem;
  final Color wach;

  const VrtxSchlafFarben({
    required this.tief,
    required this.leicht,
    required this.rem,
    required this.wach,
  });

  static const hell = VrtxSchlafFarben(
    tief: Color(0xFF24548A),
    leicht: Color(0xFF3E7C59),
    rem: Color(0xFF76528F),
    wach: Color(0xFFA84B16),
  );

  static const dunkel = VrtxSchlafFarben(
    tief: Color(0xFF8FB7E8),
    leicht: Color(0xFF8BC7A5),
    rem: Color(0xFFC5A3E0),
    wach: Color(0xFFFFB59B),
  );

  @override
  VrtxSchlafFarben copyWith({
    Color? tief,
    Color? leicht,
    Color? rem,
    Color? wach,
  }) {
    return VrtxSchlafFarben(
      tief: tief ?? this.tief,
      leicht: leicht ?? this.leicht,
      rem: rem ?? this.rem,
      wach: wach ?? this.wach,
    );
  }

  @override
  VrtxSchlafFarben lerp(ThemeExtension<VrtxSchlafFarben>? other, double t) {
    if (other is! VrtxSchlafFarben) return this;
    return VrtxSchlafFarben(
      tief: Color.lerp(tief, other.tief, t)!,
      leicht: Color.lerp(leicht, other.leicht, t)!,
      rem: Color.lerp(rem, other.rem, t)!,
      wach: Color.lerp(wach, other.wach, t)!,
    );
  }
}

ThemeData vrtxThemeLight([VrtxAkzent akzent = VrtxAkzent.gruen]) =>
    _theme(akzent.akzentAnwenden(_lightScheme));
ThemeData vrtxThemeDark([VrtxAkzent akzent = VrtxAkzent.gruen]) =>
    _theme(akzent.akzentAnwenden(_darkScheme));

const _lightScheme = ColorScheme(
  brightness: Brightness.light,
  primary: VrtxFarben.akzent,
  onPrimary: Colors.white,
  primaryContainer: Color(0xFFDCE8C8),
  onPrimaryContainer: Color(0xFF1E2B00),
  secondary: Color(0xFF4B5348),
  onSecondary: Colors.white,
  secondaryContainer: Color(0xFFDDE3D8),
  onSecondaryContainer: Color(0xFF252B22),
  error: Color(0xFF9C2F24),
  onError: Colors.white,
  errorContainer: Color(0xFFF9DED8),
  onErrorContainer: Color(0xFF57160F),
  surface: VrtxFarben.karteHell,
  onSurface: VrtxFarben.text,
  surfaceContainerLowest: Color(0xFFFCFDF9),
  surfaceContainerLow: VrtxFarben.karteHell,
  surfaceContainer: VrtxFarben.flaecheHell,
  surfaceContainerHigh: Color(0xFFE1E5DD),
  surfaceContainerHighest: Color(0xFFD7DCD2),
  onSurfaceVariant: VrtxFarben.sekundaer,
  outline: Color(0xFF66705F),
  outlineVariant: VrtxFarben.linieHell,
);

const _darkScheme = ColorScheme(
  brightness: Brightness.dark,
  primary: VrtxFarben.akzentDunkel,
  onPrimary: Color(0xFF11170A),
  primaryContainer: Color(0xFF2A351D),
  onPrimaryContainer: Color(0xFFE5FFB8),
  secondary: Color(0xFFA8B3A4),
  onSecondary: Color(0xFF141816),
  secondaryContainer: Color(0xFF293229),
  onSecondaryContainer: Color(0xFFE1E9DC),
  error: Color(0xFFFFB4AB),
  onError: Color(0xFF561E17),
  errorContainer: Color(0xFF561E17),
  onErrorContainer: Color(0xFFFFDAD5),
  surface: VrtxFarben.karteDunkel,
  onSurface: VrtxFarben.textDunkel,
  surfaceContainerLowest: Color(0xFF070908),
  surfaceContainerLow: Color(0xFF101411),
  surfaceContainer: VrtxFarben.fensterDunkel,
  surfaceContainerHigh: Color(0xFF1C231D),
  surfaceContainerHighest: Color(0xFF273027),
  onSurfaceVariant: VrtxFarben.sekundaerDunkel,
  outline: Color(0xFF7F8B7B),
  outlineVariant: VrtxFarben.linieDunkel,
);

ThemeData _theme(ColorScheme scheme) {
  final dunkel = scheme.brightness == Brightness.dark;
  final basis = ThemeData(useMaterial3: true, colorScheme: scheme);
  final textTheme = basis.textTheme.apply(
    fontFamily: 'IBMPlexSans',
    bodyColor: scheme.onSurface,
    displayColor: scheme.onSurface,
  );
  return basis.copyWith(
    extensions: <ThemeExtension<dynamic>>[
      dunkel ? VrtxSchlafFarben.dunkel : VrtxSchlafFarben.hell,
    ],
    textTheme: textTheme.copyWith(
      headlineLarge: textTheme.headlineLarge?.copyWith(
        fontSize: 34,
        fontWeight: FontWeight.w700,
        letterSpacing: -1.0,
        height: 1.1,
      ),
      headlineMedium: textTheme.headlineMedium?.copyWith(
        fontSize: 28,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.7,
        height: 1.15,
      ),
      titleLarge: textTheme.titleLarge?.copyWith(
        fontSize: 20,
        fontWeight: FontWeight.w600,
        height: 1.25,
      ),
      titleMedium: textTheme.titleMedium?.copyWith(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        height: 1.35,
      ),
      bodyLarge: textTheme.bodyLarge?.copyWith(fontSize: 16, height: 1.5),
      bodyMedium: textTheme.bodyMedium?.copyWith(fontSize: 14, height: 1.5),
      labelLarge: textTheme.labelLarge?.copyWith(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.1,
      ),
    ),
    scaffoldBackgroundColor: dunkel
        ? VrtxFarben.fensterDunkel
        : VrtxFarben.flaecheHell,
    appBarTheme: AppBarTheme(
      backgroundColor: dunkel
          ? VrtxFarben.fensterDunkel
          : VrtxFarben.flaecheHell,
      foregroundColor: scheme.onSurface,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: textTheme.titleLarge,
    ),
    cardTheme: CardThemeData(
      color: scheme.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
    ),
    dividerTheme: DividerThemeData(color: scheme.outlineVariant, thickness: 1),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: scheme.primary,
        foregroundColor: scheme.onPrimary,
        minimumSize: const Size(48, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        textStyle: textTheme.labelLarge,
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: scheme.surfaceContainerHigh,
      selectedColor: scheme.primaryContainer,
      labelStyle: textTheme.labelLarge?.copyWith(color: scheme.onSurface),
      secondaryLabelStyle: textTheme.labelLarge?.copyWith(
        color: scheme.onPrimaryContainer,
      ),
      side: BorderSide(color: scheme.outlineVariant),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: scheme.primary,
      foregroundColor: scheme.onPrimary,
      elevation: 0,
      focusElevation: 0,
      hoverElevation: 0,
      highlightElevation: 0,
      disabledElevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(48, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        side: BorderSide(color: scheme.outline),
        textStyle: textTheme.labelLarge,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: const Size(48, 48),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        textStyle: textTheme.labelLarge,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: scheme.surfaceContainerLow,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      labelStyle: TextStyle(color: scheme.onSurfaceVariant),
      floatingLabelStyle: TextStyle(color: scheme.primary),
      border: _inputBorder(scheme.outlineVariant),
      enabledBorder: _inputBorder(scheme.outlineVariant),
      focusedBorder: _inputBorder(scheme.primary, 2),
      errorBorder: _inputBorder(scheme.error),
      focusedErrorBorder: _inputBorder(scheme.error, 2),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: scheme.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      height: 72,
      indicatorColor: scheme.primaryContainer,
      labelTextStyle: WidgetStatePropertyAll(
        textTheme.labelMedium?.copyWith(fontFamily: 'IBMPlexSans'),
      ),
    ),
    navigationRailTheme: NavigationRailThemeData(
      backgroundColor: scheme.surface,
      indicatorColor: scheme.primaryContainer,
      selectedIconTheme: IconThemeData(color: scheme.primary),
      unselectedIconTheme: IconThemeData(color: scheme.onSurfaceVariant),
      selectedLabelTextStyle: TextStyle(
        color: scheme.primary,
        fontFamily: 'IBMPlexSans',
        fontWeight: FontWeight.w600,
      ),
      unselectedLabelTextStyle: TextStyle(
        color: scheme.onSurfaceVariant,
        fontFamily: 'IBMPlexSans',
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: scheme.inverseSurface,
      contentTextStyle: TextStyle(
        color: scheme.onInverseSurface,
        fontFamily: 'IBMPlexSans',
      ),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: scheme.primary),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: scheme.inverseSurface,
        borderRadius: BorderRadius.circular(6),
      ),
      textStyle: TextStyle(color: scheme.onInverseSurface),
    ),
  );
}

OutlineInputBorder _inputBorder(Color farbe, [double breite = 1]) =>
    OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: BorderSide(color: farbe, width: breite),
    );
