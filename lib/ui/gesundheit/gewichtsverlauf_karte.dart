import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/util.dart';
import '../../l10n/app_localizations.dart';
import '../../state/app_state.dart';
import '../widgets/werte_verlauf.dart';

/// Eigene Gewichtsmessungen, bewusst getrennt von Garmin-Gesundheitswerten.
class GewichtsverlaufKarte extends ConsumerStatefulWidget {
  const GewichtsverlaufKarte({super.key});

  @override
  ConsumerState<GewichtsverlaufKarte> createState() =>
      _GewichtsverlaufKarteState();
}

class _GewichtsverlaufKarteState extends ConsumerState<GewichtsverlaufKarte> {
  int _bereich = 90;

  @override
  Widget build(BuildContext context) {
    final reihe = ref.watch(koerperReiheProvider(_bereich));
    final logs = reihe.valueOrNull ?? const [];
    final werte = [
      for (final log in logs)
        if (log.gewichtKg != null) (DateTime.parse(log.tagYmd), log.gewichtKg!),
    ];
    final koerperfettLogs = logs
        .where((log) => log.koerperFettProzent != null)
        .toList();
    final letzterKoerperfettLog = koerperfettLogs.isEmpty
        ? null
        : koerperfettLogs.reduce(
            (alt, neu) =>
                DateTime.parse(neu.tagYmd).isAfter(DateTime.parse(alt.tagYmd))
                ? neu
                : alt,
          );
    final koerperfett = letzterKoerperfettLog?.koerperFettProzent;
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        WerteVerlaufKarte(
          key: const Key('gewichtsverlauf_karte'),
          titel: l10n.gewichtsverlaufTitel,
          einheit: 'kg',
          dezimalstellen: 1,
          nullBasis: false,
          beschreibung: l10n.gewichtsverlaufBeschreibung,
          werte: werte,
          auswahl: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final tage in [30, 90, 365])
                ChoiceChip(
                  key: Key('gewichtsverlauf_$tage'),
                  label: Text(
                    tage == 365
                        ? l10n.gewichtsverlaufMonate
                        : l10n.gewichtsverlaufTage(tage),
                  ),
                  selected: _bereich == tage,
                  onSelected: (_) => setState(() => _bereich = tage),
                ),
            ],
          ),
        ),
        if (koerperfett != null)
          Text(
            '${l10n.gesundheitKoerperfett}: ${dezimalText(koerperfett, 1)} %',
            key: const Key('gewichtsverlauf_koerperfett'),
          ),
      ],
    );
  }
}
