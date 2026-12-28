import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../state/app_state.dart';
import '../common.dart';

/// Erledigte Sätze je Muskelgruppe im gewählten Zeitraum. Die Karte erklärt
/// ihre Datengrundlage und öffnet pro Gruppe sowie gesamt weitere Details.
class Muskelkarte extends ConsumerWidget {
  final int tage;

  const Muskelkarte({super.key, required this.tage});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final gruppen = ref.watch(muskelkarteProvider(tage)).valueOrNull ?? {};
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final sortiert = gruppen.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final gesamt = sortiert.fold<int>(
      0,
      (summe, eintrag) => summe + eintrag.value,
    );
    if (sortiert.isEmpty) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Text(
            'Noch keine erledigten Sätze im gewählten Zeitraum.',
            style: textTheme.bodyMedium?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ),
      );
    }
    final hoechster = sortiert.first.value;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 12, 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Sätze je Muskelgruppe',
                        style: textTheme.titleLarge,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '$tage Tage, nur als erledigt markierte Sätze. Gruppe und Satzanzahl antippen für Details.',
                        style: textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: () => _details(context, sortiert, gesamt),
                  child: const Text('Details'),
                ),
              ],
            ),
          ),
          for (final eintrag in sortiert)
            InkWell(
              key: Key('muskelgruppe_${eintrag.key}'),
              onTap: () => _gruppenDetails(context, eintrag, gesamt),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          flex: 3,
                          child: Text(eintrag.key, style: textTheme.bodyMedium),
                        ),
                        Expanded(
                          flex: 6,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: LinearProgressIndicator(
                              value: hoechster == 0
                                  ? 0
                                  : eintrag.value / hoechster,
                              minHeight: 8,
                              backgroundColor: scheme.surfaceContainerHighest,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Text(
                          '${eintrag.value}',
                          style: textTheme.bodyMedium?.copyWith(
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                        const SizedBox(width: 4),
                        Icon(
                          Icons.chevron_right,
                          size: 18,
                          color: scheme.onSurfaceVariant,
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Text(
                      '${_anteil(eintrag.value, gesamt)} der erfassten Sätze',
                      style: textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  static String _anteil(int wert, int gesamt) {
    if (gesamt == 0) return '0 %';
    return '${(wert * 100 / gesamt).round()} %';
  }

  static Future<void> _gruppenDetails(
    BuildContext context,
    MapEntry<String, int> eintrag,
    int gesamt,
  ) {
    return vrtxDetailsAnzeigen(
      context,
      titel: eintrag.key,
      untertitel: 'Erledigte Sätze in diesem Zeitraum.',
      eintraege: [
        VrtxDetailEintrag('Erledigte Sätze', '${eintrag.value}'),
        VrtxDetailEintrag(
          'Anteil aller erfassten Sätze',
          _anteil(eintrag.value, gesamt),
        ),
      ],
    );
  }

  static Future<void> _details(
    BuildContext context,
    List<MapEntry<String, int>> sortiert,
    int gesamt,
  ) {
    return vrtxDetailsAnzeigen(
      context,
      titel: 'Muskelgruppen im Detail',
      untertitel: 'Die Auswertung zählt erledigte Sätze, gewichtet aber weder Gewicht noch Intensität.',
      eintraege: [
        VrtxDetailEintrag('Erledigte Sätze gesamt', '$gesamt'),
        VrtxDetailEintrag('Erfasste Muskelgruppen', '${sortiert.length}'),
        for (final eintrag in sortiert)
          VrtxDetailEintrag(
            eintrag.key,
            '${eintrag.value} Sätze, ${_anteil(eintrag.value, gesamt)}',
          ),
      ],
    );
  }
}
