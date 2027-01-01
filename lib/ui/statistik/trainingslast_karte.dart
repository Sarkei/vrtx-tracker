import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/trainingslast.dart';
import '../../l10n/app_localizations.dart';
import '../../state/app_state.dart';
import '../common.dart';
import '../widgets/werte_verlauf.dart';

/// Volumenverlauf mit sichtbarer Formel und Ausschlussregeln.
class TrainingslastKarte extends ConsumerWidget {
  final int tage;

  const TrainingslastKarte({super.key, required this.tage});

  Future<void> _details(BuildContext context, TrainingslastDaten daten) {
    final l10n = AppLocalizations.of(context);
    return vrtxDetailsAnzeigen(
      context,
      titel: l10n.trainingslastTitel,
      untertitel: l10n.trainingslastBeschreibung,
      eintraege: [
        VrtxDetailEintrag(
          l10n.statistikEinbezogeneSaetze,
          '${daten.einbezogeneSaetze}',
        ),
        VrtxDetailEintrag(
          l10n.statistikAusgeschlosseneSaetze,
          '${daten.ausgeschlosseneSaetze}',
        ),
        VrtxDetailEintrag(
          l10n.trainingslastFormelLabel,
          l10n.trainingslastFormelWert,
        ),
        VrtxDetailEintrag(
          l10n.trainingslastAusschlussLabel,
          l10n.trainingslastAusschlussWert,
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
    final l10n = AppLocalizations.of(context);
    final async = ref.watch(trainingslastProvider(tage));
    return async.when(
      data: (daten) => WerteVerlaufKarte(
        key: const Key('trainingslast_karte'),
        titel: l10n.trainingslastTitel,
        einheit: 'kg',
        beschreibung: l10n.trainingslastBeschreibung,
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
                l10n.trainingslastTitel,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              Text(l10n.trainingslastBeschreibung),
              const SizedBox(height: 20),
              const LinearProgressIndicator(minHeight: 6),
            ],
          ),
        ),
      ),
      error: (_, __) => VrtxStatusBand(
        art: VrtxStatusArt.fehler,
        text: l10n.trainingslastFehler,
      ),
    );
  }
}
