import 'package:flutter_test/flutter_test.dart';
import 'package:vrtx_tracker/core/erinnerungsplan.dart';

void main() {
  test(
    'Trainingszeit wird auf heute oder morgen und einmal pro Tag begrenzt',
    () {
      final morgens = DateTime(2026, 12, 31, 10);
      expect(
        naechsteTrainingsErinnerung(morgens, '18:30'),
        DateTime(2026, 12, 31, 18, 30),
      );
      expect(
        naechsteTrainingsErinnerung(morgens, '09:00'),
        DateTime(2027, 1, 1, 9),
      );
      expect(
        naechsteTrainingsErinnerung(morgens, 'ungueltig'),
        DateTime(2026, 12, 31, 18),
      );

      final steuerung = ErinnerungsZeitsteuerung();
      expect(
        steuerung.trainingFaellig(DateTime(2026, 12, 31, 17, 59), '18:00'),
        isFalse,
      );
      expect(
        steuerung.trainingFaellig(DateTime(2026, 12, 31, 18), '18:00'),
        isTrue,
      );
      expect(
        steuerung.trainingFaellig(DateTime(2026, 12, 31, 19), '18:00'),
        isFalse,
      );
      expect(
        steuerung.trainingFaellig(DateTime(2027, 1, 1, 18), '18:00'),
        isTrue,
      );
    },
  );

  test('Wassererinnerung startet erst nach zwei Stunden und wiederholt im Intervall', () {
    final start = DateTime(2026, 12, 31, 10);
    final steuerung = ErinnerungsZeitsteuerung();
    steuerung.wasserKonfigurieren(true, start);
    steuerung.wasserKonfigurieren(true, start.add(const Duration(minutes: 30)));
    expect(
      steuerung.wasserFaellig(start.add(const Duration(hours: 1, minutes: 59))),
      isFalse,
    );
    expect(
      steuerung.wasserFaellig(start.add(const Duration(hours: 2))),
      isTrue,
    );
    expect(
      steuerung.wasserFaellig(start.add(const Duration(hours: 2, minutes: 1))),
      isFalse,
    );
    expect(
      steuerung.wasserFaellig(start.add(const Duration(hours: 4))),
      isTrue,
    );
    steuerung.wasserKonfigurieren(false, start.add(const Duration(hours: 5)));
    expect(
      steuerung.wasserFaellig(start.add(const Duration(hours: 6))),
      isFalse,
    );
  });
}
