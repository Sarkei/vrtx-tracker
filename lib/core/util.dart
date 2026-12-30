/// Formathelfer: deutsche Darstellung, lokal bestimmten Tag (Europe/Berlin
/// Verhalten über die lokale Zeit des Geräts).
library;

import 'package:clock/clock.dart';

int _clientIdZaehler = 0;

/// Ergibt auch bei angehaltener Testuhr und schnellem Doppel-Tipp eindeutige IDs.
String neueEindeutigeClientId(String praefix) {
  final zeit = clock.now().microsecondsSinceEpoch.toRadixString(36);
  final zaehler = ++_clientIdZaehler;
  return '${praefix}_${zeit}_${zaehler.toRadixString(36)}';
}

String ymd(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

String? datumKurz(Object? wert) {
  if (wert == null) return null;
  final text = wert.toString();
  if (text.length < 10) return null;
  final datum = text.substring(0, 10);
  final geparst = DateTime.tryParse(datum);
  if (geparst == null || ymd(geparst) != datum) return null;
  if (text.length == 10) return datum;
  if (text[10] != 'T' && text[10] != ' ') return null;
  final isoZeitstempel = RegExp(
    r'^\d{4}-\d{2}-\d{2}[T ]([01]\d|2[0-3]):[0-5]\d'
    r'(?::[0-5]\d(?:\.\d{1,6})?)?'
    r'(?:Z|[+-](?:[01]\d|2[0-3]):?[0-5]\d)?$',
  );
  return isoZeitstempel.hasMatch(text) ? datum : null;
}

DateTime heute() {
  final jetzt = clock.now();
  return DateTime(jetzt.year, jetzt.month, jetzt.day);
}

String _gruppieren(String ziffern) {
  final ergebnis = StringBuffer();
  for (var i = 0; i < ziffern.length; i++) {
    if (i > 0 && (ziffern.length - i) % 3 == 0) ergebnis.write('.');
    ergebnis.write(ziffern[i]);
  }
  return ergebnis.toString();
}

String ganzzahlText(num wert) {
  final gerundet = wert.round();
  final vorzeichen = gerundet < 0 ? '-' : '';
  return '$vorzeichen${_gruppieren(gerundet.abs().toString())}';
}

String dezimalText(double wert, int stellen) {
  final text = wert.toStringAsFixed(stellen);
  final negativ = text.startsWith('-');
  final ohneVorzeichen = negativ ? text.substring(1) : text;
  final teile = ohneVorzeichen.split('.');
  final dezimal = teile.length > 1 ? ',${teile[1]}' : '';
  final vorzeichen = negativ ? '-' : '';
  return '$vorzeichen${_gruppieren(teile[0])}$dezimal';
}

String dauerText(int sekunden) {
  final s = sekunden.abs();
  final h = s ~/ 3600;
  final m = (s % 3600) ~/ 60;
  final sek = s % 60;
  if (h > 0) {
    return '$h:${m.toString().padLeft(2, '0')}:${sek.toString().padLeft(2, '0')}';
  }
  return '${m.toString().padLeft(2, '0')}:${sek.toString().padLeft(2, '0')}';
}

String paceText(double? sekProKm) {
  if (sekProKm == null || sekProKm <= 0 || !sekProKm.isFinite) return '-';
  final min = sekProKm ~/ 60;
  final sek = (sekProKm.round() % 60).toString().padLeft(2, '0');
  return '$min:$sek min/km';
}

String distanzText(double meter) {
  if (meter >= 1000) {
    return '${(meter / 1000).toStringAsFixed(meter >= 10000 ? 1 : 2)} km';
  }
  return '${meter.round()} m';
}

String kcalText(double kcal) => '${kcal.round()} kcal';

const wochentage = [
  'Montag',
  'Dienstag',
  'Mittwoch',
  'Donnerstag',
  'Freitag',
  'Samstag',
  'Sonntag',
];

const mahlzeiten = ['fruehstueck', 'mittag', 'abend', 'snack'];
const mahlzeitNamen = {
  'fruehstueck': 'Frühstück',
  'mittag': 'Mittagessen',
  'abend': 'Abendessen',
  'snack': 'Snack',
};
const cardioTypen = ['laufen', 'radfahren', 'wandern', 'sonstiges'];
const cardioTypNamen = {
  'laufen': 'Laufen',
  'radfahren': 'Radfahren',
  'wandern': 'Wandern',
  'sonstiges': 'Sonstiges',
};
