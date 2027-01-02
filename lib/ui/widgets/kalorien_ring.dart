// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../core/kalorien_block.dart';
import '../../core/makro.dart';
import '../../core/util.dart';

class KalorienRingKarte extends StatelessWidget {
  final KalorienBlock block;
  final double eiweissG;
  final double kohlenhydrateG;
  final double fettG;
  final MakroZiele ziele;
  final VoidCallback? onMahlzeit;
  final bool makrosAnzeigen;

  const KalorienRingKarte({
    super.key,
    required this.block,
    required this.eiweissG,
    required this.kohlenhydrateG,
    required this.fettG,
    required this.ziele,
    this.onMahlzeit,
    this.makrosAnzeigen = true,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      key: const Key('kalorien_ring_karte'),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            LayoutBuilder(
              builder: (context, constraints) {
                final ring = _bauRing(context);
                final textSpalte = _bauTextSpalte(context);
                if (constraints.maxWidth < 380) {
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ring,
                      const SizedBox(height: 16),
                      SizedBox(width: double.infinity, child: textSpalte),
                    ],
                  );
                }
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    ring,
                    const SizedBox(width: 16),
                    Expanded(child: textSpalte),
                  ],
                );
              },
            ),
            if (makrosAnzeigen) ...[
              const SizedBox(height: 16),
              _MakroBalken(
                label: 'Eiweiß',
                ist: eiweissG,
                ziel: ziele.eiweissG,
              ),
              const SizedBox(height: 12),
              _MakroBalken(
                label: 'Kohlenhydrate',
                ist: kohlenhydrateG,
                ziel: ziele.kohlenhydrateG,
              ),
              const SizedBox(height: 12),
              _MakroBalken(label: 'Fett', ist: fettG, ziel: ziele.fettG),
            ],
            if (onMahlzeit != null) ...[
              const SizedBox(height: 16),
              Align(
                alignment: Alignment.centerLeft,
                child: FilledButton.icon(
                  onPressed: onMahlzeit,
                  icon: const Icon(Icons.add),
                  label: const Text('Mahlzeit erfassen'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _bauRing(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final gesamt = block.gesamt;
    final hatSplit = block.aktiv != null || block.passiv != null;
    final aktivAnteil = gesamt != null && gesamt > 0
        ? ((block.aktiv ?? 0) / gesamt).clamp(0.0, 1.0).toDouble()
        : 0.0;

    return SizedBox(
      width: 120,
      height: 120,
      child: Stack(
        alignment: Alignment.center,
        children: [
          SizedBox.expand(
            child: CircularProgressIndicator(
              value: 1,
              strokeWidth: 10,
              color: colorScheme.surfaceContainerHighest,
            ),
          ),
          if (hatSplit && gesamt != null && gesamt > 0)
            SizedBox.expand(
              child: CircularProgressIndicator(
                value: aktivAnteil,
                strokeWidth: 10,
                color: colorScheme.primary,
              ),
            ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                gesamt == null ? '–' : ganzzahlText(gesamt),
                key: const Key('kalorien_ring_gesamt'),
                style: textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text('kcal', style: textTheme.bodySmall),
            ],
          ),
        ],
      ),
    );
  }

  Widget _bauTextSpalte(BuildContext context) {
    final zeilen = <String>[];
    final anteile = <String>[
      if (block.aktiv != null) 'Aktiv ${ganzzahlText(block.aktiv!)} kcal',
      if (block.passiv != null) 'Passiv ${ganzzahlText(block.passiv!)} kcal',
    ];
    if (anteile.isNotEmpty) zeilen.add(anteile.join(' · '));

    final quelle = _quellenName(block.quelle);
    if (quelle != null) {
      final schreiber = block.quelleName;
      zeilen.add(
        'Quelle: $quelle${schreiber != null && schreiber.isNotEmpty ? ' ($schreiber)' : ''}',
      );
    }

    final stand = block.stand;
    if (stand != null) zeilen.add('Datenstand: ${_datenstandText(stand)}');

    final stil = Theme.of(context).textTheme.bodySmall
        ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < zeilen.length; i++) ...[
          if (i > 0) const SizedBox(height: 4),
          Text(zeilen[i], style: stil),
        ],
      ],
    );
  }

  static String? _quellenName(String? quelle) {
    switch (quelle) {
      case 'healthConnect':
        return 'Health Connect';
      case 'garmin':
        return 'Garmin';
      default:
        return null;
    }
  }

  static String _datenstandText(DateTime stand) {
    final tag = stand.day.toString().padLeft(2, '0');
    final monat = stand.month.toString().padLeft(2, '0');
    final jahr = stand.year.toString().padLeft(4, '0');
    final stunde = stand.hour.toString().padLeft(2, '0');
    final minute = stand.minute.toString().padLeft(2, '0');
    return '$tag.$monat.$jahr $stunde:$minute';
  }
}

class _MakroBalken extends StatelessWidget {
  final String label;
  final double ist;
  final int ziel;

  const _MakroBalken({
    required this.label,
    required this.ist,
    required this.ziel,
  });

  @override
  Widget build(BuildContext context) {
    final fortschritt = ziel <= 0 || ist <= 0 || ist.isNaN
        ? 0.0
        : (ist / ziel).clamp(0.0, 1.0).toDouble();
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: Text(label)),
            const SizedBox(width: 8),
            Text('${ganzzahlText(ist)} g'),
          ],
        ),
        const SizedBox(height: 4),
        LinearProgressIndicator(value: fortschritt, minHeight: 6),
      ],
    );
  }
}
