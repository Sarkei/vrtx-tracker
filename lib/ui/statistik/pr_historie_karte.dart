import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/pr_verlauf.dart';
import '../../state/app_state.dart';
import '../common.dart';
import '../widgets/werte_verlauf.dart';

/// PR-Historie pro Übung (C6): Verlauf des besten geschätzten
/// Ein-Wiederholungs-Maximums (e1RM, Epley) je Trainingstag plus die
/// aktuelle Bestleistung mit Datum. Es gibt keine eigene
/// Übungsdetail-Ansicht im Bestand; die Auswertung (Statistik) ist der
/// Ort, an dem einzelne Übungen mit Verlauf betrachtet werden.
class PrHistorieKarte extends ConsumerStatefulWidget {
  const PrHistorieKarte({super.key});

  @override
  ConsumerState<PrHistorieKarte> createState() => _PrHistorieKarteState();
}

class _PrHistorieKarteState extends ConsumerState<PrHistorieKarte> {
  String? _uebung;

  static const _beschreibung =
      'Bestes geschätztes 1RM (Epley) je Trainingstag aus erledigten Sätzen. Nur Sätze mit Gewicht und 1 bis 20 Wiederholungen zählen.';

  Future<void> _details(
    BuildContext context,
    String uebung,
    PrHistorie historie,
  ) {
    String kg(double wert) => '${vrtxZahlText(wert, dezimalstellen: 1)} kg';
    return vrtxDetailsAnzeigen(
      context,
      titel: 'PR-Verlauf: $uebung',
      untertitel: _beschreibung,
      eintraege: [
        if (historie.prE1RmKg != null)
          VrtxDetailEintrag(
            'Bestleistung (PR, e1RM)',
            '${kg(historie.prE1RmKg!)} am ${vrtxDatumText(historie.prDatum!)}',
          ),
        if (historie.schwerstesGewichtKg != null)
          VrtxDetailEintrag(
            'Schwerster Satz',
            '${kg(historie.schwerstesGewichtKg!)} am ${vrtxDatumText(historie.schwerstesDatum!)}',
          ),
        VrtxDetailEintrag(
          'Einbezogene Sätze',
          '${historie.einbezogeneSaetze}',
        ),
        VrtxDetailEintrag(
          'Ausgeschlossene Sätze',
          '${historie.ausgeschlosseneSaetze}',
        ),
        for (final wert in historie.werte.reversed)
          VrtxDetailEintrag(vrtxDatumText(wert.$1), kg(wert.$2)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(prHistorienProvider);
    return async.when(
      data: (historien) {
        if (historien.isEmpty) {
          return const Card(
            key: Key('pr_historie_leer'),
            child: Padding(
              padding: EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('PR-Historie pro Übung'),
                  SizedBox(height: 8),
                  Text(
                    'Noch keine gültigen Kraftsätze gespeichert. Sobald du Sätze mit Gewicht und Wiederholungen abschließt, erscheint hier der Verlauf deiner Bestleistungen.',
                  ),
                ],
              ),
            ),
          );
        }
        final namen = historien.keys.toList()..sort();
        final gewaehlt = _uebung != null && historien.containsKey(_uebung)
            ? _uebung!
            : namen.first;
        final historie = historien[gewaehlt]!;
        return WerteVerlaufKarte(
          key: const Key('pr_historie_karte'),
          titel: 'PR-Historie pro Übung',
          einheit: 'kg',
          beschreibung: _beschreibung,
          werte: historie.werte,
          dezimalstellen: 1,
          nullBasis: false,
          onDetails: () => _details(context, gewaehlt, historie),
          auswahl: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              DropdownButton<String>(
                key: const Key('pr_historie_uebung'),
                value: gewaehlt,
                isExpanded: true,
                items: [
                  for (final name in namen)
                    DropdownMenuItem(value: name, child: Text(name)),
                ],
                onChanged: (wert) => setState(() => _uebung = wert),
              ),
              const SizedBox(height: 8),
              if (historie.prE1RmKg != null)
                Text(
                  'Bestleistung (PR): ${vrtxZahlText(historie.prE1RmKg!, dezimalstellen: 1)} kg e1RM am ${vrtxDatumText(historie.prDatum!)}'
                  '${historie.schwerstesGewichtKg == null ? '' : ' · Schwerster Satz: ${vrtxZahlText(historie.schwerstesGewichtKg!, dezimalstellen: 1)} kg'}',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
            ],
          ),
        );
      },
      loading: () => const Card(
        key: Key('pr_historie_laden'),
        child: Padding(
          padding: EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('PR-Historie pro Übung'),
              SizedBox(height: 8),
              Text(_beschreibung),
              SizedBox(height: 20),
              LinearProgressIndicator(minHeight: 6),
            ],
          ),
        ),
      ),
      error: (_, __) => const VrtxStatusBand(
        art: VrtxStatusArt.fehler,
        text: 'Die PR-Historie konnte nicht geladen werden. Die lokalen Trainingsdaten bleiben erhalten. Öffne die Statistiken erneut, um es zu versuchen.',
      ),
    );
  }
}
