import 'package:flutter/material.dart';

/// VRTX-Farbmarke: Akzent #1E7A4D (Grün), Hell ist Startzustand,
/// Dunkel über Einstellungen (Dauervorgabe).
class VrtxFarben {
  static const akzent = Color(0xFF1E7A4D);
  static const akzentDunkel = Color(0xFF57B887);
  static const flaecheHell = Color(0xFFF3F4F6);
  static const fensterDunkel = Color(0xFF0D1210);
  static const text = Color(0xFF161B18);
}

ThemeData vrtxThemeLight() {
  const farbe = ColorScheme(
    brightness: Brightness.light,
    primary: VrtxFarben.akzent,
    onPrimary: Colors.white,
    secondary: VrtxFarben.akzentDunkel,
    onSecondary: Colors.white,
    error: Color(0xFFB3261E),
    onError: Colors.white,
    surface: Colors.white,
    onSurface: VrtxFarben.text,
    surfaceContainerHighest: VrtxFarben.flaecheHell,
    onSurfaceVariant: Color(0xFF4A524D),
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: farbe,
    scaffoldBackgroundColor: VrtxFarben.flaecheHell,
    appBarTheme: const AppBarTheme(
      backgroundColor: VrtxFarben.flaecheHell,
      foregroundColor: VrtxFarben.text,
      elevation: 0,
      centerTitle: false,
    ),
    navigationBarTheme: const NavigationBarThemeData(
      backgroundColor: Colors.white,
      indicatorColor: VrtxFarben.akzent,
    ),
    cardTheme: const CardThemeData(
      color: Colors.white,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(16)),
        side: BorderSide(color: Color(0xFFE4E8E5)),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(12)),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFFE4E8E5)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFFE4E8E5)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: VrtxFarben.akzent, width: 2),
      ),
    ),
  );
}

ThemeData vrtxThemeDark() {
  const farbe = ColorScheme(
    brightness: Brightness.dark,
    primary: VrtxFarben.akzentDunkel,
    onPrimary: Color(0xFF0D1210),
    secondary: VrtxFarben.akzent,
    onSecondary: Colors.white,
    error: Color(0xFFF2B8B5),
    onError: Color(0xFF601410),
    surface: Color(0xFF141A16),
    onSurface: Color(0xFFE6EAE7),
    surfaceContainerHighest: Color(0xFF1B231E),
    onSurfaceVariant: Color(0xFFAFB8B1),
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: farbe,
    scaffoldBackgroundColor: VrtxFarben.fensterDunkel,
    appBarTheme: const AppBarTheme(
      backgroundColor: VrtxFarben.fensterDunkel,
      foregroundColor: Color(0xFFE6EAE7),
      elevation: 0,
    ),
    navigationBarTheme: const NavigationBarThemeData(
      backgroundColor: Color(0xFF141A16),
      indicatorColor: VrtxFarben.akzentDunkel,
    ),
    cardTheme: const CardThemeData(
      color: Color(0xFF141A16),
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(16)),
        side: BorderSide(color: Color(0xFF232B26)),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(12)),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: const Color(0xFF1B231E),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFF2A332D)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFF2A332D)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: VrtxFarben.akzentDunkel, width: 2),
      ),
    ),
  );
}
