import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/trainingslast.dart';
import '../../state/app_state.dart';
import '../common.dart';
import '../widgets/werte_verlauf.dart';

/// Volumenverlauf mit sichtbarer Formel und Ausschlussregeln.
class TrainingslastKarte extends ConsumerWidget {
  final int tage;

  const TrainingslastKarte({super.key, required this.tage});

  static const _beschreibung =
      'Summe aus Gewicht × Wiederholungen erledigter lokaler Sätze. Offene Sätze sowie fehlende oder unplausible Angaben sind ausgeschlossen. Kein Garmin-Wert.';

  Future<void> _details(BuildContext context, TrainingslastDaten daten) {
    return vrtxDetailsAnzeigen(
      context,
      titel: 'Trainingslast (Volumen)',
      untertitel: _beschreibung,
      eintraege: [
        VrtxDetailEintrag('Einbezogene Sätze', '${daten.einbezogeneSaetze}'),
        VrtxDetailEintrag(
          'Ausgeschlossene Sätze',
          '${daten.ausgeschlosseneSaetze}',
        ),
        const VrtxDetailEintrag('Formel', 'Gewicht in kg × Wiederholungen'),
        const VrtxDetailEintrag(
          'Ausschluss',
          'Nur erledigte Sätze mit Gewicht über 0 kg und Wiederholungen über 0.',
        ),
        for (final wert in daten.werte.reversed)
          VrtxDetailEintrag(
            vrtxDatumText(wert.$1),
            '${vrtxZahlText(wert.$2)} kg',
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(trainingslastProvider(tage));
    return async.when(
      data: (daten) => WerteVerlaufKarte(
        key: const Key('trainingslast_karte'),
        titel: 'Trainingslast (Volumen)',
        einheit: 'kg',
        beschreibung: _beschreibung,
        werte: daten.werte,
        nullBasis: true,
        onDetails: daten.werte.isEmpty ? null : () => _details(context, daten),
      ),
      loading: () => Card(
        key: const Key('trainingslast_laden'),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Trainingslast (Volumen)',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              const Text(_beschreibung),
              const SizedBox(height: 20),
              const LinearProgressIndicator(minHeight: 6),
            ],
          ),
        ),
      ),
      error: (_, __) => const VrtxStatusBand(
        art: VrtxStatusArt.fehler,
        text: 'Die Trainingslast konnte nicht geladen werden. Die lokalen Trainingsdaten bleiben erhalten. Öffne die Statistiken erneut, um es zu versuchen.',
      ),
    );
  }
}
