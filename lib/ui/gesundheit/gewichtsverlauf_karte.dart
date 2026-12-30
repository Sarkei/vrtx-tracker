import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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
    return WerteVerlaufKarte(
      key: const Key('gewichtsverlauf_karte'),
      titel: 'Gewichtsverlauf',
      einheit: 'kg',
      dezimalstellen: 1,
      nullBasis: false,
      beschreibung: 'Ausschließlich eigene Körperdaten aus KoerperLogs. Fehlende Messtage werden nicht interpoliert und keine Garmin-Werte angenommen.',
      werte: werte,
      auswahl: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final tage in [30, 90, 365])
            ChoiceChip(
              key: Key('gewichtsverlauf_$tage'),
              label: Text(tage == 365 ? '12 Monate' : '$tage Tage'),
              selected: _bereich == tage,
              onSelected: (_) => setState(() => _bereich = tage),
            ),
        ],
      ),
    );
  }
}
