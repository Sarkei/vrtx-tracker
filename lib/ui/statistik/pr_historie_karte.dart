import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/pr_verlauf.dart';
import '../../l10n/app_localizations.dart';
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

  Future<void> _details(
    BuildContext context,
    String uebung,
    PrHistorie historie,
  ) {
    final l10n = AppLocalizations.of(context);
    String kg(double wert) => '${vrtxZahlText(wert, dezimalstellen: 1)} kg';
    return vrtxDetailsAnzeigen(
      context,
      titel: l10n.prHistorieVerlaufTitel(uebung),
      untertitel: l10n.prHistorieBeschreibung,
      eintraege: [
        if (historie.prE1RmKg != null)
          VrtxDetailEintrag(
            l10n.prHistorieBestleistungLabel,
            l10n.prHistorieWertAm(
              kg(historie.prE1RmKg!),
              vrtxDatumText(historie.prDatum!),
            ),
          ),
        if (historie.schwerstesGewichtKg != null)
          VrtxDetailEintrag(
            l10n.prHistorieSchwersterSatzLabel,
            l10n.prHistorieWertAm(
              kg(historie.schwerstesGewichtKg!),
              vrtxDatumText(historie.schwerstesDatum!),
            ),
          ),
        VrtxDetailEintrag(
          l10n.statistikEinbezogeneSaetze,
          '${historie.einbezogeneSaetze}',
        ),
        VrtxDetailEintrag(
          l10n.statistikAusgeschlosseneSaetze,
          '${historie.ausgeschlosseneSaetze}',
        ),
        for (final wert in historie.werte.reversed)
          VrtxDetailEintrag(vrtxDatumText(wert.$1), kg(wert.$2)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final async = ref.watch(prHistorienProvider);
    return async.when(
      data: (historien) {
        if (historien.isEmpty) {
          return Card(
            key: const Key('pr_historie_leer'),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l10n.prHistorieTitel),
                  const SizedBox(height: 8),
                  Text(l10n.prHistorieLeer),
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
          titel: l10n.prHistorieTitel,
          einheit: 'kg',
          beschreibung: l10n.prHistorieBeschreibung,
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
                  l10n.prHistoriePrText(
                        vrtxZahlText(
                          historie.prE1RmKg!,
                          dezimalstellen: 1,
                        ),
                        vrtxDatumText(historie.prDatum!),
                      ) +
                      (historie.schwerstesGewichtKg == null
                          ? ''
                          : l10n.prHistorieSchwersterAnhang(
                              vrtxZahlText(
                                historie.schwerstesGewichtKg!,
                                dezimalstellen: 1,
                              ),
                            )),
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
            ],
          ),
        );
      },
      loading: () => Card(
        key: const Key('pr_historie_laden'),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.prHistorieTitel),
              const SizedBox(height: 8),
              Text(l10n.prHistorieBeschreibung),
              const SizedBox(height: 20),
              const LinearProgressIndicator(minHeight: 6),
            ],
          ),
        ),
      ),
      error: (_, __) => VrtxStatusBand(
        art: VrtxStatusArt.fehler,
        text: l10n.prHistorieFehler,
      ),
    );
  }
}
