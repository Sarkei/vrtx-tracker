import 'dart:convert';

import '../data/db.dart';
import 'gesundheit_merge.dart';

class KalorienBlock {
  final int? gesamt;
  final int? aktiv;
  final int? passiv;
  final String? quelle;
  final String? quelleName;
  final DateTime? stand;

  const KalorienBlock({
    this.gesamt,
    this.aktiv,
    this.passiv,
    this.quelle,
    this.quelleName,
    this.stand,
  });

  bool get hatWert => gesamt != null;
}

class _KcalBlockJson {
  final String? quelleName;
  final DateTime? stand;

  const _KcalBlockJson({this.quelleName, this.stand});
}

_KcalBlockJson? _kcalBlockAusJson(String? syncStatusJson) {
  if (syncStatusJson == null || syncStatusJson.trim().isEmpty) {
    return null;
  }
  try {
    final decoded = jsonDecode(syncStatusJson);
    if (decoded is! Map) return null;
    final roh = decoded['kcalBlock'];
    if (roh is! Map) return null;
    final quelleName = roh['quelleName'];
    final stand = roh['stand'];
    return _KcalBlockJson(
      quelleName: quelleName is String ? quelleName : null,
      stand: stand is String ? DateTime.tryParse(stand) : null,
    );
  } catch (_) {
    return null;
  }
}

KalorienBlock kalorienBlockAufloesen(HealthDay? tag) {
  if (tag == null || tag.kcalGesamt == null) {
    return const KalorienBlock();
  }

  final gesamt = tag.kcalGesamt!;
  final json = tag.syncStatusJson;
  final quelleGesamt = quelleFuerFeld(json, 'kcalGesamt');

  if (quelleGesamt == quelleHealthConnect) {
    var aktiv = quelleFuerFeld(json, 'kcalAktiv') == quelleHealthConnect
        ? tag.kcalAktiv
        : null;
    var passiv = quelleFuerFeld(json, 'kcalRuhe') == quelleHealthConnect
        ? tag.kcalRuhe
        : null;

    if (aktiv != null && passiv == null) {
      final abgeleitet = gesamt - aktiv;
      if (abgeleitet >= 0) passiv = abgeleitet;
    } else if (passiv != null && aktiv == null) {
      final abgeleitet = gesamt - passiv;
      if (abgeleitet >= 0) aktiv = abgeleitet;
    }

    final kcalBlock = _kcalBlockAusJson(json);
    return KalorienBlock(
      gesamt: gesamt,
      aktiv: aktiv,
      passiv: passiv,
      quelle: quelleHealthConnect,
      quelleName: kcalBlock?.quelleName,
      stand: kcalBlock?.stand ?? tag.aktualisiert,
    );
  }

  return KalorienBlock(
    gesamt: gesamt,
    aktiv: tag.kcalAktiv,
    passiv: tag.kcalRuhe,
    quelle: quelleGarmin,
    stand: DateTime.tryParse(tag.datenBis ?? '') ?? tag.aktualisiert,
  );
}
