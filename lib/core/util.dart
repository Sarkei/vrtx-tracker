/// Formathelfer: deutsche Darstellung, lokal bestimmten Tag (Europe/Berlin
/// Verhalten über die lokale Zeit des Geräts).
library;

import 'package:clock/clock.dart';

String ymd(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

DateTime heute() {
  final jetzt = clock.now();
  return DateTime(jetzt.year, jetzt.month, jetzt.day);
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
  'Sonntag'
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
