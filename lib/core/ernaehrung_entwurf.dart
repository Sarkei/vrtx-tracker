/// Bearbeitbarer Ernährungsentwurf aus manueller Eingabe, OpenFoodFacts oder KI.
/// Fehlende Werte bleiben null und dürfen nicht still als 0 gespeichert werden.
library;

class ErnaehrungEntwurf {
  final String name;
  final double? gramm;
  final double? portionAmount;
  final String? portionUnit;
  final double? kcal;
  final double? eiweiss;
  final double? kohlenhydrate;
  final double? fett;
  final double? ballaststoffe;
  final double? zucker;
  final double? salz;
  final String quelle;
  final String? rezeptClientId;
  final double? kiKonfidenz;
  final String? kiHinweis;

  const ErnaehrungEntwurf({
    required this.name,
    this.gramm,
    this.portionAmount,
    this.portionUnit,
    this.kcal,
    this.eiweiss,
    this.kohlenhydrate,
    this.fett,
    this.ballaststoffe,
    this.zucker,
    this.salz,
    this.quelle = 'manuell',
    this.rezeptClientId,
    this.kiKonfidenz,
    this.kiHinweis,
  });

  factory ErnaehrungEntwurf.fromJson(Map<String, dynamic> json) {
    return ErnaehrungEntwurf(
      name: json['name']?.toString().trim() ?? '',
      gramm: _zahl(json['gramm'] ?? json['menge_g'] ?? json['mengeG']),
      portionAmount: _zahl(json['portionAmount'] ?? json['portion_amount']),
      portionUnit: (json['portionUnit'] ?? json['portion_unit'])?.toString(),
      kcal: _zahl(json['kcal']),
      eiweiss: _zahl(json['eiweiss'] ?? json['eiweiss_g'] ?? json['eiweissG']),
      kohlenhydrate: _zahl(
        json['kohlenhydrate'] ??
            json['kohlenhydrate_g'] ??
            json['kohlenhydrateG'],
      ),
      fett: _zahl(json['fett'] ?? json['fett_g'] ?? json['fettG']),
      ballaststoffe: _zahl(json['ballaststoffe'] ?? json['ballaststoffe_g']),
      zucker: _zahl(json['zucker'] ?? json['zucker_g']),
      salz: _zahl(json['salz'] ?? json['salz_g']),
      quelle: json['quelle']?.toString() ?? 'manuell',
      rezeptClientId: json['rezeptClientId']?.toString(),
      kiKonfidenz: _zahl(json['kiKonfidenz'] ?? json['konfidenz']),
      kiHinweis: (json['kiHinweis'] ?? json['hinweis'])?.toString(),
    );
  }

  List<String> validierungsFehler() {
    final fehler = <String>[];
    if (name.trim().isEmpty) fehler.add('Name fehlt');
    if (kcal == null || !kcal!.isFinite || kcal! < 0) {
      fehler.add('Kalorien fehlen');
    }
    if ((gramm == null || gramm! <= 0) &&
        (portionAmount == null || portionAmount! <= 0)) {
      fehler.add('Menge fehlt');
    }
    for (final wert in [
      gramm,
      portionAmount,
      eiweiss,
      kohlenhydrate,
      fett,
      ballaststoffe,
      zucker,
      salz,
    ]) {
      if (wert != null && (!wert.isFinite || wert < 0)) {
        fehler.add('Ungültiger Nährwert');
        break;
      }
    }
    if (kiKonfidenz != null && (kiKonfidenz! < 0 || kiKonfidenz! > 1)) {
      fehler.add('Konfidenz außerhalb 0 bis 1');
    }
    return fehler;
  }

  Map<String, dynamic> toJson() => {
    'name': name,
    'gramm': gramm,
    'portionAmount': portionAmount,
    'portionUnit': portionUnit,
    'kcal': kcal,
    'eiweiss': eiweiss,
    'kohlenhydrate': kohlenhydrate,
    'fett': fett,
    'ballaststoffe': ballaststoffe,
    'zucker': zucker,
    'salz': salz,
    'quelle': quelle,
    'rezeptClientId': rezeptClientId,
    'kiKonfidenz': kiKonfidenz,
    'kiHinweis': kiHinweis,
  };

  static double? _zahl(Object? wert) {
    if (wert == null || wert.toString().trim().isEmpty) return null;
    if (wert is num) return wert.toDouble();
    return double.tryParse(wert.toString().replaceFirst(',', '.'));
  }
}

String ernaehrungQuellenLabel(String quelle) => switch (quelle) {
  'ki-text' => 'KI-Textschätzung',
  'ki-foto' => 'KI-Fotoschätzung',
  'ki-rezept' => 'KI-Rezeptvorschlag',
  'off' => 'OpenFoodFacts',
  'eigene' => 'Eigenes Lebensmittel',
  'lokal' => 'Lokales Lebensmittel',
  'manuell' => 'Manuell erfasst',
  _ => quelle,
};
