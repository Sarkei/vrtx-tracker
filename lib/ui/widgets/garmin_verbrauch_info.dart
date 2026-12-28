import 'package:flutter/material.dart';

import '../../core/util.dart';
import '../../data/db.dart';

class GarminVerbrauchInfo extends StatelessWidget {
  final HealthDay? tag;
  final bool mitDatenstand;

  const GarminVerbrauchInfo({
    super.key,
    required this.tag,
    this.mitDatenstand = true,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final gesamt = tag?.kcalGesamt;
    final aktiv = tag?.kcalAktiv;
    final ruhe = tag?.kcalRuhe;
    return Container(
      key: key,
      width: double.infinity,
      padding: EdgeInsets.all(gesamt == null ? 12 : 16),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.local_fire_department_outlined,
            color: scheme.primary,
            size: gesamt == null ? 22 : 28,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Garmin-Gesamtverbrauch',
                  style: gesamt == null
                      ? textTheme.titleSmall
                      : textTheme.titleMedium,
                ),
                if (gesamt == null)
                  Text(
                    'Noch kein Tageswert gespeichert. Es werden keine 0 kcal angenommen.',
                    style: textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  )
                else ...[
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        '${ganzzahlText(gesamt)} kcal',
                        maxLines: 1,
                        style: textTheme.displaySmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    aktiv == null && ruhe == null
                        ? 'Aktiv- und Ruheanteil sind nicht gespeichert.'
                        : [
                            if (aktiv != null)
                              'Aktiv ${ganzzahlText(aktiv)} kcal',
                            if (ruhe != null) 'Ruhe ${ganzzahlText(ruhe)} kcal',
                          ].join('  |  '),
                    style: textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  if (mitDatenstand && tag?.datenBis != null)
                    Text(
                      'Datenstand: ${tag!.datenBis}',
                      style: textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  const SizedBox(height: 4),
                  Text(
                    'Tageswert aus Garmin. Das Essensbudget bleibt separat.',
                    style: textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
