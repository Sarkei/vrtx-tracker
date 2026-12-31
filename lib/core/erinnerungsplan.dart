const int trainingsErinnerungId = 1;
const int wasserErinnerungIdStart = 100;
const int wasserErinnerungAnzahl = 12;

DateTime naechsteTrainingsErinnerung(DateTime jetzt, String zeit) {
  final teile = zeit.split(':');
  final stundeRoh = int.tryParse(teile.isEmpty ? '' : teile[0]);
  final minuteRoh = int.tryParse(teile.length > 1 ? teile[1] : '0');
  final stunde = stundeRoh != null && stundeRoh >= 0 && stundeRoh <= 23
      ? stundeRoh
      : 18;
  final minute = minuteRoh != null && minuteRoh >= 0 && minuteRoh <= 59
      ? minuteRoh
      : 0;
  var termin = DateTime(jetzt.year, jetzt.month, jetzt.day, stunde, minute);
  if (!termin.isAfter(jetzt)) {
    termin = termin.add(const Duration(days: 1));
  }
  return termin;
}

/// Reine Zeitlogik für Erinnerungen. Plugin-Aufrufe und Systemzeit bleiben
/// außerhalb und können dadurch deterministisch geprüft werden.
class ErinnerungsZeitsteuerung {
  DateTime? _letzteTrainingsErinnerung;
  DateTime? _naechsteWasserErinnerung;

  void wasserKonfigurieren(bool aktiv, DateTime jetzt) {
    if (!aktiv) {
      _naechsteWasserErinnerung = null;
      return;
    }
    _naechsteWasserErinnerung ??= jetzt.add(const Duration(hours: 2));
  }

  bool trainingFaellig(DateTime jetzt, String zeit) {
    final termin = DateTime(
      jetzt.year,
      jetzt.month,
      jetzt.day,
      naechsteTrainingsErinnerung(jetzt, zeit).hour,
      naechsteTrainingsErinnerung(jetzt, zeit).minute,
    );
    if (jetzt.isBefore(termin)) return false;
    final letzte = _letzteTrainingsErinnerung;
    if (letzte != null &&
        letzte.year == jetzt.year &&
        letzte.month == jetzt.month &&
        letzte.day == jetzt.day) {
      return false;
    }
    _letzteTrainingsErinnerung = jetzt;
    return true;
  }

  bool wasserFaellig(DateTime jetzt) {
    final termin = _naechsteWasserErinnerung;
    if (termin == null || jetzt.isBefore(termin)) return false;
    _naechsteWasserErinnerung = jetzt.add(const Duration(hours: 2));
    return true;
  }
}
