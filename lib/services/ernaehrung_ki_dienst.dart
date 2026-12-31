import 'package:clock/clock.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/ernaehrung_entwurf.dart';
import '../core/recipe_scaling.dart';
import '../data/api.dart';
import '../state/settings.dart';

class RezeptKiErgebnis {
  final Rezept rezept;
  final List<String> warnungen;

  const RezeptKiErgebnis({required this.rezept, required this.warnungen});
}

/// Kapselt die optionalen Server-KI-Aufrufe. Die UI speichert niemals direkt
/// aus dieser Schicht, sondern zeigt die Entwürfe zuerst zur Bearbeitung an.
class ErnaehrungKiDienst {
  final ApiClient _api;

  const ErnaehrungKiDienst(this._api);

  Future<List<ErnaehrungEntwurf>> text(String text) async {
    final antwort = await _api.ernaehrungText(text);
    return _liste(antwort['lebensmittel']);
  }

  Future<RezeptKiErgebnis> rezept({
    String? text,
    List<Map<String, dynamic>> suchtreffer = const [],
    List<String> barcodes = const [],
    String? bildBase64,
    String? mimeType,
    String? hinweis,
  }) async {
    final antwort = await _api.rezeptGenerieren(
      text: text,
      suchtreffer: suchtreffer,
      barcodes: barcodes,
      bildBase64: bildBase64,
      mimeType: mimeType,
      hinweis: hinweis,
    );
    final roh = antwort['rezept'];
    if (roh is! Map) {
      throw const ApiException(
        'Der Server lieferte kein gültiges Rezept.',
        502,
      );
    }
    final rezeptJson = Map<String, dynamic>.from(roh);
    final zutaten = _liste(rezeptJson['zutaten'])
        .asMap()
        .entries
        .map(
          (entry) => RezeptZutat.fromEntwurf(entry.value, sortIndex: entry.key),
        )
        .toList();
    final konfidenz = rezeptJson['kiKonfidenz'];
    return RezeptKiErgebnis(
      rezept: Rezept(
        clientId: 'r-${clock.now().microsecondsSinceEpoch}',
        name: rezeptJson['name']?.toString() ?? '',
        mahlzeit: rezeptJson['mahlzeit']?.toString() ?? 'mittag',
        portionen: _zahl(rezeptJson['portionen']) ?? 1,
        anleitung: rezeptJson['anleitung']?.toString(),
        quelle: rezeptJson['quelle']?.toString() ?? 'ki-rezept',
        kiKonfidenz: _zahl(konfidenz),
        kiHinweis: (rezeptJson['kiHinweis'] ?? antwort['hinweis'])?.toString(),
        zutaten: zutaten,
      ),
      warnungen: ((antwort['warnungen'] as List?) ?? [])
          .map((wert) => wert.toString())
          .toList(),
    );
  }

  static List<ErnaehrungEntwurf> _liste(Object? roh) {
    if (roh is! List) {
      throw const ApiException('Der Server lieferte keine gültige Liste.', 502);
    }
    return roh.map((wert) {
      if (wert is! Map) {
        throw const ApiException('Ungültiger Ernährungsentwurf.', 502);
      }
      return ErnaehrungEntwurf.fromJson(Map<String, dynamic>.from(wert));
    }).toList();
  }
}

final ernaehrungKiDienstProvider = Provider<ErnaehrungKiDienst>((ref) {
  return ErnaehrungKiDienst(ref.watch(apiClientProvider));
});

double? _zahl(Object? wert) {
  if (wert is num) return wert.toDouble();
  return double.tryParse(wert?.toString() ?? '');
}
