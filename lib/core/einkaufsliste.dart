/// Einkaufsliste aus Rezepten (C7): reine Aggregations- und Parsing-Logik.
///
/// Die Zutaten der Rezepte liegen strukturiert vor (MealTemplateItems mit
/// Name, Gramm bzw. Portionsmenge + Einheit, siehe recipe_scaling.dart);
/// sie werden nicht aus Freitext geparst. Nur manuelle Eingaben in der
/// Einkaufsliste laufen über den konservativen Zeilen-Parser
/// [parseZutatenZeile].
///
/// Aggregationsregeln:
/// - Namen werden normalisiert verglichen (trim, Kleinschreibung,
///   Mehrfach-Leerzeichen zusammengezogen). Anzeigename ist die erste
///   gesehene Schreibweise.
/// - Mengen werden nur summiert, wenn beide numerisch sind und die
///   normalisierte Einheit gleich ist. Einheiten werden nur auf
///   Synonyme vereinheitlicht (z. B. „Gramm“ → „g“), NICHT umgerechnet:
///   „1 kg Mehl“ und „500 g Mehl“ bleiben zwei Einträge.
/// - Einträge ohne Menge verschmelzen nur mit Einträgen ohne Menge
///   (gleicher Name, gleiche Einheit).
library;

import 'dart:convert';

import 'recipe_scaling.dart';

/// Eine einzelne Zutat als Eingabe für die Aggregation, z. B. aus einem
/// Rezept oder aus einer manuell geparsten Zeile.
class EinkaufsZutat {
  final String name;
  final double? menge;
  final String? einheit;

  /// Herkunft, z. B. der Rezeptname; leer bei manuellen Einträgen.
  final String quelle;

  const EinkaufsZutat({
    required this.name,
    this.menge,
    this.einheit,
    this.quelle = '',
  });
}

/// Ein aggregierter Eintrag der Einkaufsliste.
class EinkaufsEintrag {
  final String name;
  final double? menge;
  final String? einheit;
  final bool erledigt;

  /// Rezeptnamen, aus denen dieser Eintrag stammt (ohne Duplikate, in
  /// Reihenfolge des ersten Auftretens). Manuelle Einträge: leer.
  final List<String> quellen;

  const EinkaufsEintrag({
    required this.name,
    this.menge,
    this.einheit,
    this.erledigt = false,
    this.quellen = const [],
  });

  EinkaufsEintrag copyWith({
    String? name,
    double? menge,
    String? einheit,
    bool? erledigt,
    List<String>? quellen,
  }) => EinkaufsEintrag(
    name: name ?? this.name,
    menge: menge ?? this.menge,
    einheit: einheit ?? this.einheit,
    erledigt: erledigt ?? this.erledigt,
    quellen: quellen ?? this.quellen,
  );

  Map<String, dynamic> toJson() => {
    'name': name,
    'menge': menge,
    'einheit': einheit,
    'erledigt': erledigt,
    'quellen': quellen,
  };

  /// Tolerantes Lesen: Felder mit falschem Typ fallen auf Defaults
  /// zurück statt zu werfen; der Aufrufer verwirft Einträge ohne Namen.
  factory EinkaufsEintrag.fromJson(Map<String, dynamic> json) =>
      EinkaufsEintrag(
        name: (json['name'] as String?)?.trim() ?? '',
        menge: (json['menge'] as num?)?.toDouble(),
        einheit: (json['einheit'] as String?)?.trim().isNotEmpty == true
            ? (json['einheit'] as String).trim()
            : null,
        erledigt: json['erledigt'] == true,
        quellen: [
          for (final q in (json['quellen'] as List?) ?? const [])
            if (q is String && q.trim().isNotEmpty) q.trim(),
        ],
      );

  /// Anzeigetext der Menge, z. B. „500 g“ oder „2 Stück“; leer, wenn
  /// keine Menge hinterlegt ist.
  String get mengenText {
    if (menge == null) return '';
    final zahl = mengeTextZahl(menge!);
    return einheit == null ? zahl : '$zahl $einheit';
  }
}

/// Zahl für die Anzeige: auf eine Nachkommastelle gerundet (Muster wie
/// in recipe_scaling.dart), ohne überflüssige „,0“, mit deutschem
/// Dezimalkomma.
String mengeTextZahl(double wert) {
  final gerundet = (wert * 10).round() / 10;
  if (gerundet == gerundet.roundToDouble()) {
    return gerundet.round().toString();
  }
  return gerundet.toStringAsFixed(1).replaceAll('.', ',');
}

/// Vergleichsform eines Zutatennamens: getrimmt, Kleinschreibung,
/// Mehrfach-Leerzeichen und Tabs zu einem Leerzeichen zusammengezogen.
String zutatNameNormalisieren(String name) =>
    name.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

const _einheitSynonyme = <String, String>{
  'g': 'g',
  'gramm': 'g',
  'kg': 'kg',
  'kilogramm': 'kg',
  'ml': 'ml',
  'milliliter': 'ml',
  'l': 'l',
  'liter': 'l',
  'stück': 'Stück',
  'stueck': 'Stück',
  'stk': 'Stück',
  'stk.': 'Stück',
  'el': 'EL',
  'esslöffel': 'EL',
  'essloeffel': 'EL',
  'tl': 'TL',
  'teelöffel': 'TL',
  'teeloeffel': 'TL',
  'prise': 'Prise',
  'prisen': 'Prise',
  'packung': 'Packung',
  'päckchen': 'Päckchen',
  'paeckchen': 'Päckchen',
  'dose': 'Dose',
  'dosen': 'Dose',
  'bund': 'Bund',
  'zehe': 'Zehe',
  'zehen': 'Zehe',
  'scheibe': 'Scheibe',
  'scheiben': 'Scheibe',
  'becher': 'Becher',
  'glas': 'Glas',
  'flasche': 'Flasche',
};

/// Vergleichs- und Anzeigeform einer Einheit: getrimmt, bekannte
/// Synonyme auf die kanonische Schreibweise abgebildet, unbekannte
/// Einheiten bleiben (kleingeschrieben) bestehen. Null/leer → null.
/// Es findet keine Umrechnung statt (kg ≠ g).
String? einheitNormalisieren(String? einheit) {
  final roh = einheit?.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
  if (roh == null || roh.isEmpty) return null;
  return _einheitSynonyme[roh] ?? roh;
}

String _schluessel(String name, String? einheit) =>
    '${zutatNameNormalisieren(name)}|${einheit ?? ''}';

List<String> _quellenErweitern(List<String> vorhanden, String quelle) {
  final q = quelle.trim();
  if (q.isEmpty || vorhanden.contains(q)) return vorhanden;
  return [...vorhanden, q];
}

/// Aggregiert Zutaten zu einer Einkaufsliste nach den Regeln im
/// Datei-Kommentar. Ergebnis sortiert nach normalisiertem Namen, dann
/// Einheit; Einträge mit Menge stehen vor Einträgen ohne Menge.
List<EinkaufsEintrag> einkaufslisteAggregieren(
  Iterable<EinkaufsZutat> zutaten,
) {
  // Schlüssel → Index in [eintraege]; getrennte Indizes für Einträge mit
  // und ohne Menge, damit eine Mengenangabe nie mit einer fehlenden
  // Menge verschmilzt.
  final mitMenge = <String, int>{};
  final ohneMenge = <String, int>{};
  final eintraege = <EinkaufsEintrag>[];
  for (final zutat in zutaten) {
    final name = zutat.name.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (name.isEmpty) continue;
    final einheit = einheitNormalisieren(zutat.einheit);
    final schluessel = _schluessel(name, einheit);
    final index = zutat.menge == null
        ? ohneMenge[schluessel]
        : mitMenge[schluessel];
    if (index == null) {
      final neu = EinkaufsEintrag(
        name: name,
        menge: zutat.menge == null
            ? null
            : (zutat.menge! * 10).round() / 10,
        einheit: einheit,
        quellen: _quellenErweitern(const [], zutat.quelle),
      );
      (zutat.menge == null ? ohneMenge : mitMenge)[schluessel] =
          eintraege.length;
      eintraege.add(neu);
    } else {
      final alt = eintraege[index];
      eintraege[index] = alt.copyWith(
        menge: alt.menge == null
            ? null
            : ((alt.menge! + zutat.menge!) * 10).round() / 10,
        quellen: _quellenErweitern(alt.quellen, zutat.quelle),
      );
    }
  }
  eintraege.sort((a, b) {
    final nameVergleich = zutatNameNormalisieren(
      a.name,
    ).compareTo(zutatNameNormalisieren(b.name));
    if (nameVergleich != 0) return nameVergleich;
    final einheitVergleich = (a.einheit ?? '').compareTo(b.einheit ?? '');
    if (einheitVergleich != 0) return einheitVergleich;
    if (a.menge == null && b.menge != null) return 1;
    if (a.menge != null && b.menge == null) return -1;
    return 0;
  });
  return eintraege;
}

/// Übernimmt neue Zutaten in eine bestehende Liste: passende offene
/// Einträge (gleicher normalisierter Name + gleiche Einheit, beide mit
/// oder beide ohne Menge) werden summiert bzw. zusammengeführt, der
/// Rest wird angehängt. Bereits erledigte Einträge bleiben unverändert;
/// eine passende neue Zutat erzeugt dann einen neuen offenen Eintrag.
List<EinkaufsEintrag> einkaufslisteErweitern(
  List<EinkaufsEintrag> bestand,
  Iterable<EinkaufsZutat> neueZutaten,
) {
  final ergebnis = [...bestand];
  for (final neu in einkaufslisteAggregieren(neueZutaten)) {
    var treffer = -1;
    for (var i = 0; i < ergebnis.length; i++) {
      final alt = ergebnis[i];
      if (alt.erledigt) continue;
      if (_schluessel(alt.name, alt.einheit) !=
          _schluessel(neu.name, neu.einheit)) {
        continue;
      }
      if ((alt.menge == null) != (neu.menge == null)) continue;
      treffer = i;
      break;
    }
    if (treffer < 0) {
      ergebnis.add(neu);
    } else {
      final alt = ergebnis[treffer];
      var quellen = alt.quellen;
      for (final q in neu.quellen) {
        quellen = _quellenErweitern(quellen, q);
      }
      ergebnis[treffer] = alt.copyWith(
        menge: alt.menge == null
            ? null
            : ((alt.menge! + neu.menge!) * 10).round() / 10,
        quellen: quellen,
      );
    }
  }
  return ergebnis;
}

/// Wandelt die (strukturierten) Zutaten eines Rezepts in
/// Einkaufs-Zutaten um. Mit [zielPortionen] wird vorher über die
/// vorhandene Rezeptskalierung umgerechnet. Gramm-Angaben gewinnen
/// gegenüber Portionsangaben; ohne beides bleibt die Menge offen und
/// nur Name (+ ggf. Portionseinheit) wird übernommen.
List<EinkaufsZutat> zutatenAusRezept(Rezept rezept, {double? zielPortionen}) {
  final basis = zielPortionen == null
      ? rezept
      : rezept.skalierenAufPortionen(zielPortionen);
  final sortiert = List<RezeptZutat>.of(basis.zutaten)
    ..sort((a, b) => a.sortIndex.compareTo(b.sortIndex));
  return [
    for (final zutat in sortiert)
      if (zutat.name.trim().isNotEmpty)
        EinkaufsZutat(
          name: zutat.name,
          menge: zutat.gramm ?? zutat.portionAmount,
          einheit: zutat.gramm != null ? 'g' : zutat.portionUnit,
          quelle: basis.name,
        ),
  ];
}

final _mengenMuster = RegExp(
  r'^(\d+\s*/\s*\d+|\d+(?:[.,]\d+)?)\s*([A-Za-zÄÖÜäöüß.]+)?\s+(.+)$',
);
final _mengenMusterEnde = RegExp(
  r'^(.+?)\s+(\d+\s*/\s*\d+|\d+(?:[.,]\d+)?)\s*([A-Za-zÄÖÜäöüß.]+)?$',
);

double? _mengeParsen(String roh) {
  final text = roh.replaceAll(' ', '');
  if (text.contains('/')) {
    final teile = text.split('/');
    final zaehler = double.tryParse(teile[0]);
    final nenner = double.tryParse(teile[1]);
    if (zaehler == null || nenner == null || nenner == 0) return null;
    return zaehler / nenner;
  }
  return double.tryParse(text.replaceAll(',', '.'));
}

/// Parst eine manuell eingegebene Zeile konservativ zu einer Zutat:
/// „200 g Mehl“, „Mehl 200 g“, „2 Eier“ oder nur „Mehl“. Erkannt werden
/// eine führende oder abschließende Mengenangabe (Zahl, Dezimalzahl mit
/// Komma/Punkt oder einfacher Bruch wie 1/2) und eine direkt daneben
/// stehende bekannte Einheit. Alles andere gilt als Name.
///
/// Grenzen (bewusst): Keine Bereiche („2–3 Eier“), keine Zusätze wie
/// „ca.“/„etwa“, keine Mengenangaben mitten im Namen und keine
/// Umrechnung zwischen Einheiten. Im Zweifel bleibt die ganze Zeile
/// der Name, statt falsch zu zerlegen. Leere Eingabe → null.
EinkaufsZutat? parseZutatenZeile(String zeile) {
  final text = zeile.trim().replaceAll(RegExp(r'\s+'), ' ');
  if (text.isEmpty) return null;

  final vorne = _mengenMuster.firstMatch(text);
  if (vorne != null) {
    final menge = _mengeParsen(vorne.group(1)!);
    final einheitRoh = vorne.group(2);
    final name = vorne.group(3)!.trim();
    if (menge != null && menge > 0 && name.isNotEmpty) {
      final einheit = einheitRoh == null
          ? null
          : einheitNormalisieren(einheitRoh);
      // Steht an der Einheiten-Position ein unbekanntes Wort, gehört es
      // vermutlich zum Namen („2 reife Bananen“): dann ohne Einheit
      // übernehmen und das Wort dem Namen voranstellen.
      if (einheitRoh != null &&
          !_einheitSynonyme.containsKey(einheitRoh.toLowerCase())) {
        return EinkaufsZutat(name: '$einheitRoh $name', menge: menge);
      }
      return EinkaufsZutat(name: name, menge: menge, einheit: einheit);
    }
  }

  final hinten = _mengenMusterEnde.firstMatch(text);
  if (hinten != null) {
    final menge = _mengeParsen(hinten.group(2)!);
    final einheitRoh = hinten.group(3);
    final name = hinten.group(1)!.trim();
    if (menge != null &&
        menge > 0 &&
        name.isNotEmpty &&
        (einheitRoh == null ||
            _einheitSynonyme.containsKey(einheitRoh.toLowerCase()))) {
      return EinkaufsZutat(
        name: name,
        menge: menge,
        einheit: einheitRoh == null
            ? null
            : einheitNormalisieren(einheitRoh),
      );
    }
  }

  return EinkaufsZutat(name: text);
}

/// Serialisiert die Liste als JSON (Persistenz in den
/// SharedPreferences, siehe state/einkaufsliste.dart).
String einkaufslisteZuJson(List<EinkaufsEintrag> eintraege) =>
    jsonEncode([for (final e in eintraege) e.toJson()]);

/// Liest die Liste aus JSON. Defekte oder leere Inhalte ergeben eine
/// leere Liste statt eines Fehlers; Einträge ohne Namen werden
/// verworfen.
List<EinkaufsEintrag> einkaufslisteAusJson(String? roh) {
  if (roh == null || roh.trim().isEmpty) return const [];
  try {
    final daten = jsonDecode(roh);
    if (daten is! List) return const [];
    return [
      for (final eintrag in daten)
        if (eintrag is Map<String, dynamic>)
          if (EinkaufsEintrag.fromJson(eintrag).name.isNotEmpty)
            EinkaufsEintrag.fromJson(eintrag),
    ];
  } catch (_) {
    return const [];
  }
}
