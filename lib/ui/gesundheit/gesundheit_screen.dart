import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme.dart';
import '../../core/util.dart';
import '../../data/db.dart';
import '../../state/app_state.dart';

/// Gesundheitsbereich: alle Kennzahlen, die Garmin liefert. Tageswerte als
/// Karten, Verläufe der letzten Tage als Diagramm, Schlaf mit Phasen.
class GesundheitScreen extends ConsumerWidget {
  const GesundheitScreen({super.key});

  @override
  Widget build(BuildContext context, ref) {
    final heute = ref.watch(gesundheitHeuteProvider);
    final reihe = ref.watch(gesundheitReiheProvider);
    final tag = heute.valueOrNull;

    return Scaffold(
      appBar: AppBar(title: const Text('Gesundheit')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (tag == null)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Keine Garmin-Daten',
                        style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 4),
                    const Text(
                        'Verbinde dein Garmin-Konto in den Einstellungen (Abschnitt Mehr). '
                        'Danach erscheinen hier alle Werte.'),
                  ],
                ),
              ),
            )
          else ...[
            _SchlafKarte(tag: tag),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: _WertKarte('Ruhepuls', '${tag.hfRuhe ?? '-'} bpm')),
                const SizedBox(width: 12),
                Expanded(child: _WertKarte('HRV', '${tag.hrv?.toStringAsFixed(0) ?? '-'} ms')),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: _WertKarte('Stress Ø', '${tag.stressAvg ?? '-'}')),
                const SizedBox(width: 12),
                Expanded(child: _WertKarte('Body Battery', '${tag.bbMax ?? '-'} %')),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: _WertKarte('Etagen', '${tag.etagen ?? '-'}')),
                const SizedBox(width: 12),
                Expanded(child: _WertKarte('SpO₂', '${tag.spo2?.toStringAsFixed(1) ?? '-'} %')),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: _WertKarte('Atemfrequenz', '${tag.atem?.toStringAsFixed(1) ?? '-'} /min')),
                const SizedBox(width: 12),
                Expanded(child: _WertKarte('VO₂max', '${tag.vo2max?.toStringAsFixed(1) ?? '-'}')),
              ],
            ),
            const SizedBox(height: 12),
            if (tag.readiness != null)
              _WertKarte(
                'Training Readiness',
                '${tag.readiness} / 100'
                '${tag.readinessLevel != null ? ' · ${tag.readinessLevel}' : ''}',
                breit: true,
              ),
            const SizedBox(height: 12),
            _VerlaufKarte(reihe: reihe.valueOrNull ?? const <HealthDay>[]),
          ],
        ],
      ),
    );
  }
}

class _SchlafKarte extends StatelessWidget {
  final HealthDay tag;
  const _SchlafKarte({required this.tag});

  @override
  Widget build(BuildContext context) {
    final stunden = (tag.schlafDauerS ?? 0) / 3600;
    final phasen = [
      ('Tief', tag.tiefS ?? 0, const Color(0xFF275D9A)),
      ('REM', tag.remS ?? 0, const Color(0xFF6C4AB6)),
      ('Leicht', tag.leichtS ?? 0, const Color(0xFF57B887)),
      ('Wach', tag.wachS ?? 0, Colors.orange),
    ];
    final gesamt = phasen.fold<int>(0, (s, p) => s + p.$2);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Schlaf',
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        )),
                Text(
                  tag.schlafScore != null
                      ? 'Score ${tag.schlafScore}'
                      : 'keine Daten',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              gesamt > 0
                  ? '${stunden.toStringAsFixed(1)} Stunden (${gesamt ~/ 60} min)'
                  : 'Für heute liegen noch keine Schlafdaten vor.',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            if (gesamt > 0) ...[
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: SizedBox(
                  height: 14,
                  child: Row(
                    children: [
                      for (final (_, sek, farbe) in phasen)
                        if (sek > 0)
                          Expanded(
                            flex: sek,
                            child: Container(color: farbe),
                          ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 12,
                children: [
                  for (final (name, sek, farbe) in phasen)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                            width: 8, height: 8, color: farbe),
                        const SizedBox(width: 4),
                        Text('$name ${(sek / 60).round()} min',
                            style: Theme.of(context).textTheme.bodySmall),
                      ],
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _WertKarte extends StatelessWidget {
  final String titel;
  final String wert;
  final bool breit;
  const _WertKarte(this.titel, this.wert, {this.breit = false});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(titel,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    )),
            const SizedBox(height: 4),
            Text(wert,
                style: Theme.of(context)
                    .textTheme
                    .titleLarge
                    ?.copyWith(fontWeight: FontWeight.w700)),
          ],
        ),
      ),
    );
  }
}

class _VerlaufKarte extends StatelessWidget {
  final List<HealthDay> reihe;
  const _VerlaufKarte({required this.reihe});

  @override
  Widget build(BuildContext context) {
    final tage = reihe.where((t) => t.schritte != null).toList();
    if (tage.isEmpty) {
      return const SizedBox.shrink();
    }
    final letzte = tage.length > 7 ? tage.sublist(tage.length - 7) : tage;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Schritte der letzten ${letzte.length} Tage',
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    )),
            const SizedBox(height: 12),
            SizedBox(
              height: 160,
              child: BarChart(
                BarChartData(
                  alignment: BarChartAlignment.spaceAround,
                  maxY: (letzte.fold<int>(0, (m, t) => m > (t.schritte ?? 0) ? m : (t.schritte ?? 0)) * 1.15)
                      .toDouble(),
                  barTouchData: BarTouchData(
                    touchTooltipData: BarTouchTooltipData(
                      getTooltipItem: (gruppe, nr, stab, stabIndex) =>
                          BarTooltipItem('${stab.toY.round()} Schritte',
                              const TextStyle(color: Colors.white)),
                    ),
                  ),
                  titlesData: FlTitlesData(
                    leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 22,
                        getTitlesWidget: (wert, meta) => Text(
                          wert.toInt() < letzte.length
                              ? '${letzte[wert.toInt()].tagYmd.substring(8)}.${letzte[wert.toInt()].tagYmd.substring(5, 7)}'
                              : '',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                    ),
                  ),
                  gridData: const FlGridData(show: false),
                  borderData: FlBorderData(show: false),
                  barGroups: [
                    for (var i = 0; i < letzte.length; i++)
                      BarChartGroupData(
                        x: i,
                        barRods: [
                          BarChartRodData(
                            toY: (letzte[i].schritte ?? 0).toDouble(),
                            color: VrtxFarben.akzent,
                            width: 18,
                            borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(6)),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
