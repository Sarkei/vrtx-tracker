import 'package:flutter/material.dart';

/// Wählbare Akzentfarben der App. Jede Farbe definiert ein komplettes
/// Primär-Set für helles und dunkles Design (Primär-, Vordergrund- und
/// Behälterfarben), damit die Kontraste in beiden Designs erhalten
/// bleiben. Persistiert wird der Enum-Name als String.
enum VrtxAkzent {
  gruen,
  blau,
  gelb,
  orange,
  rot,
  lila,
  rosa;

  /// Anzeigename in der Oberfläche.
  String get titel => switch (this) {
    VrtxAkzent.gruen => 'Grün',
    VrtxAkzent.blau => 'Blau',
    VrtxAkzent.gelb => 'Gelb',
    VrtxAkzent.orange => 'Orange',
    VrtxAkzent.rot => 'Rot',
    VrtxAkzent.lila => 'Lila',
    VrtxAkzent.rosa => 'Rosa',
  };

  /// Persistenzschlüssel in den Einstellungen.
  String get schluessel => name;

  /// Auswahlfarbe im hellen Design (Primärfarbe).
  Color get swatch => _hellPaletten[this]!.primary;

  /// Primärfarbe dieser Palette im gewünschten Design.
  Color farbe(Brightness hellOderDunkel) =>
      (hellOderDunkel == Brightness.dark
              ? _dunkelPaletten
              : _hellPaletten)[this]!
          .primary;

  /// Vordergrundfarbe auf der Primärfläche im gewünschten Design.
  Color vordergrund(Brightness hellOderDunkel) =>
      (hellOderDunkel == Brightness.dark
              ? _dunkelPaletten
              : _hellPaletten)[this]!
          .onPrimary;

  /// Ersetzt die Primärfarben des Schemas durch diese Akzentfarbe.
  ColorScheme akzentAnwenden(ColorScheme schema) {
    final set = schema.brightness == Brightness.dark
        ? _dunkelPaletten
        : _hellPaletten;
    final farben = set[this]!;
    return schema.copyWith(
      primary: farben.primary,
      onPrimary: farben.onPrimary,
      primaryContainer: farben.primaryContainer,
      onPrimaryContainer: farben.onPrimaryContainer,
    );
  }

  static VrtxAkzent? ausSchluessel(String? wert) {
    if (wert == null) return null;
    for (final a in VrtxAkzent.values) {
      if (a.schluessel == wert) return a;
    }
    return null;
  }
}

class _AkzentSet {
  final Color primary;
  final Color onPrimary;
  final Color primaryContainer;
  final Color onPrimaryContainer;
  const _AkzentSet({
    required this.primary,
    required this.onPrimary,
    required this.primaryContainer,
    required this.onPrimaryContainer,
  });
}

const _hellPaletten = <VrtxAkzent, _AkzentSet>{
  VrtxAkzent.gruen: _AkzentSet(
    primary: Color(0xFF385000),
    onPrimary: Color(0xFFFFFFFF),
    primaryContainer: Color(0xFFDCE8C8),
    onPrimaryContainer: Color(0xFF1E2B00),
  ),
  VrtxAkzent.blau: _AkzentSet(
    primary: Color(0xFF0B57CF),
    onPrimary: Color(0xFFFFFFFF),
    primaryContainer: Color(0xFFD9E2FF),
    onPrimaryContainer: Color(0xFF001945),
  ),
  VrtxAkzent.gelb: _AkzentSet(
    primary: Color(0xFFF2B300),
    onPrimary: Color(0xFF332600),
    primaryContainer: Color(0xFFFFE082),
    onPrimaryContainer: Color(0xFF271A00),
  ),
  VrtxAkzent.orange: _AkzentSet(
    primary: Color(0xFFC2410C),
    onPrimary: Color(0xFFFFFFFF),
    primaryContainer: Color(0xFFFFDBCC),
    onPrimaryContainer: Color(0xFF3B0F00),
  ),
  VrtxAkzent.rot: _AkzentSet(
    primary: Color(0xFFBE123C),
    onPrimary: Color(0xFFFFFFFF),
    primaryContainer: Color(0xFFFFE4E6),
    onPrimaryContainer: Color(0xFF4C0519),
  ),
  VrtxAkzent.lila: _AkzentSet(
    primary: Color(0xFF6750A4),
    onPrimary: Color(0xFFFFFFFF),
    primaryContainer: Color(0xFFEADDFF),
    onPrimaryContainer: Color(0xFF21005D),
  ),
  VrtxAkzent.rosa: _AkzentSet(
    primary: Color(0xFFAD1457),
    onPrimary: Color(0xFFFFFFFF),
    primaryContainer: Color(0xFFFFD9E4),
    onPrimaryContainer: Color(0xFF3F0723),
  ),
};

const _dunkelPaletten = <VrtxAkzent, _AkzentSet>{
  VrtxAkzent.gruen: _AkzentSet(
    primary: Color(0xFFC7F464),
    onPrimary: Color(0xFF11170A),
    primaryContainer: Color(0xFF2A351D),
    onPrimaryContainer: Color(0xFFE5FFB8),
  ),
  VrtxAkzent.blau: _AkzentSet(
    primary: Color(0xFFAEC6FF),
    onPrimary: Color(0xFF002A78),
    primaryContainer: Color(0xFF0041AF),
    onPrimaryContainer: Color(0xFFD9E2FF),
  ),
  VrtxAkzent.gelb: _AkzentSet(
    primary: Color(0xFFFFE16D),
    onPrimary: Color(0xFF3F2E00),
    primaryContainer: Color(0xFF5B4300),
    onPrimaryContainer: Color(0xFFFFE16D),
  ),
  VrtxAkzent.orange: _AkzentSet(
    primary: Color(0xFFFFB59B),
    onPrimary: Color(0xFF531B00),
    primaryContainer: Color(0xFF8A2E00),
    onPrimaryContainer: Color(0xFFFFDBCC),
  ),
  VrtxAkzent.rot: _AkzentSet(
    primary: Color(0xFFFF7A90),
    onPrimary: Color(0xFF4C0519),
    primaryContainer: Color(0xFF881337),
    onPrimaryContainer: Color(0xFFFFE4E6),
  ),
  VrtxAkzent.lila: _AkzentSet(
    primary: Color(0xFFD0BCFF),
    onPrimary: Color(0xFF381E72),
    primaryContainer: Color(0xFF4F378B),
    onPrimaryContainer: Color(0xFFEADDFF),
  ),
  VrtxAkzent.rosa: _AkzentSet(
    primary: Color(0xFFFFB1C4),
    onPrimary: Color(0xFF5E0A30),
    primaryContainer: Color(0xFF7D2950),
    onPrimaryContainer: Color(0xFFFFD9E4),
  ),
};
