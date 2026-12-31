import 'package:flutter/material.dart';

/// Sichtbare Herkunft und Aktualität. Fehlende Werte werden nicht als aktuelle
/// Messung oder als Null dargestellt.
class DatenFrische extends StatelessWidget {
  final DateTime? datenStand;
  final DateTime jetzt;
  final String quelle;
  final Duration maxAlter;
  final String fehlendText;

  const DatenFrische({
    super.key,
    required this.datenStand,
    required this.jetzt,
    required this.quelle,
    this.maxAlter = const Duration(hours: 26),
    this.fehlendText = 'Keine Messdaten vorhanden',
  });

  bool get veraltet =>
      datenStand == null || jetzt.difference(datenStand!).abs() > maxAlter;

  @override
  Widget build(BuildContext context) {
    final stand = datenStand;
    final scheme = Theme.of(context).colorScheme;
    final text = stand == null
        ? '$fehlendText. Quelle: $quelle.'
        : veraltet
        ? '$quelle, Stand ${format(stand)}. Daten sind älter als ${maxAlter.inHours} Stunden und gelten nicht als aktuell.'
        : '$quelle, synchronisiert am ${format(stand)}.';
    return Semantics(
      label: text,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            stand == null
                ? Icons.info_outline
                : veraltet
                ? Icons.history_outlined
                : Icons.sync_outlined,
            size: 18,
            color: veraltet ? scheme.onSurfaceVariant : scheme.primary,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ),
        ],
      ),
    );
  }

  static String format(DateTime wert) {
    final lokal = wert.toLocal();
    final tag = lokal.day.toString().padLeft(2, '0');
    final monat = lokal.month.toString().padLeft(2, '0');
    final stunde = lokal.hour.toString().padLeft(2, '0');
    final minute = lokal.minute.toString().padLeft(2, '0');
    return '$tag.$monat.${lokal.year}, $stunde:$minute Uhr';
  }
}
