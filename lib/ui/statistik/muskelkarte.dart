import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../state/app_state.dart';

/// Muskelkarte: erledigte Sätze je Muskelgruppe der letzten sieben Tage,
/// abgeleitet aus den Übungen der Datenbank. Der Erholungsstatus zeigt,
/// welche Gruppen zuletzt stark belastet wurden.
class Muskelkarte extends ConsumerWidget {
  const Muskelkarte({super.key});

  static const _empfehlung = {
    'Brust': 10,
    'Rücken': 12,
    'Beine': 14,
    'Schultern': 9,
    'Bizeps': 6,
    'Trizeps': 6,
    'Bauch': 6,
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final gruppen = ref.watch(muskelkarteProvider).value ?? {};
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final sortiert = gruppen.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    if (sortiert.isEmpty) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Text(
            'Noch keine Sätze in den letzten sieben Tagen erfasst.',
            style: textTheme.bodyMedium
                ?.copyWith(color: scheme.onSurfaceVariant),
          ),
        ),
      );
    }
    final hoechster = sortiert.first.value;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Sätze je Muskelgruppe (7 Tage)',
                style: textTheme.titleMedium),
            const SizedBox(height: 12),
            for (final eintrag in sortiert) ...[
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
                  Expanded(
                    flex: 2,
                    child: Text(
                      eintrag.value.toString(),
                      textAlign: TextAlign.right,
                      style: textTheme.bodyMedium?.copyWith(
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                _status(eintrag.key, eintrag.value),
                style: textTheme.bodySmall
                    ?.copyWith(color: scheme.onSurfaceVariant),
              ),
              const SizedBox(height: 8),
            ],
          ],
        ),
      ),
    );
  }

  static String _status(String gruppe, int saetze) {
    final soll = _empfehlung[gruppe];
    if (saetze == 0) return 'Keine Belastung erfasst.';
    if (soll == null) return 'Erfasste Sätze: $saetze.';
    if (saetze >= soll * 2) return 'Sehr hohe Belastung: hohe Erholungszeit einplanen.';
    if (saetze >= soll) return 'Ausreichend belastet: gut für Fortschritt.';
    return 'Wenig Belastung: Ziel etwa $soll Sätze pro Woche.';
  }
}
