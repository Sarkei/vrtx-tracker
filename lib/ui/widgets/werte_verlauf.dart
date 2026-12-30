import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../common.dart';

String vrtxDatumText(DateTime datum) =>
    '${datum.day.toString().padLeft(2, '0')}.${datum.month.toString().padLeft(2, '0')}.${datum.year}';

String vrtxZahlText(num wert, {int dezimalstellen = 0}) {
  final text = wert.toStringAsFixed(dezimalstellen).replaceAll('.', ',');
  final teile = text.split(',');
  teile[0] = teile[0].replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (match) => '.',
  );
  return teile.join(',');
}

class WerteVerlaufDiagramm extends StatelessWidget {
  final List<(DateTime, double)> werte;
  final String einheit;
  final int dezimalstellen;
  final bool nullBasis;
  final void Function(DateTime datum, double wert)? onWertGetippt;

  const WerteVerlaufDiagramm({
    super.key,
    required this.werte,
    required this.einheit,
    this.dezimalstellen = 0,
    this.nullBasis = true,
    this.onWertGetippt,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final zahlen = werte.map((wert) => wert.$2).toList();
    final minimum = zahlen.reduce(math.min);
    final maximum = zahlen.reduce(math.max);
    final spanne = maximum - minimum;
    final polster = spanne == 0
        ? math.max(1, maximum.abs() * 0.1)
        : spanne * 0.15;
    final minY = nullBasis ? 0.0 : math.max(0, minimum - polster).toDouble();
    final maxY = maximum + polster;
    final intervall = _achsenIntervall(minY, maxY);
    final ersteMs = werte.first.$1.millisecondsSinceEpoch;
    final letzteMs = werte.last.$1.millisecondsSinceEpoch;
    final minX = werte.length == 1 ? ersteMs - 43200000 : ersteMs;
    final maxX = werte.length == 1 ? letzteMs + 43200000 : letzteMs;

    String format(double wert) =>
        '${vrtxZahlText(wert, dezimalstellen: dezimalstellen)} $einheit';

    return Semantics(
      label:
          'Werteachse in $einheit, Datumsachse von ${vrtxDatumText(werte.first.$1)} bis ${vrtxDatumText(werte.last.$1)}.',
      child: SizedBox(
        height: 240,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final plotBreite = math.max(0, constraints.maxWidth - 56);
            final maxBeschriftungen = plotBreite < 220
                ? 2
                : plotBreite < 400
                ? 3
                : 5;
            final tage = werte
                .map(
                  (wert) => DateTime(wert.$1.year, wert.$1.month, wert.$1.day),
                )
                .toSet()
                .length;
            final beschriftungen = tage >= maxBeschriftungen
                ? maxBeschriftungen
                : tage == 4
                ? 3
                : tage;
            final xSpanne = (maxX - minX).toDouble();
            final xIntervall = beschriftungen <= 1
                ? xSpanne
                : xSpanne / (beschriftungen - 1);
            return LineChart(
              LineChartData(
                baselineX: minX.toDouble(),
                minX: minX.toDouble(),
                maxX: maxX.toDouble(),
                minY: minY,
                maxY: maxY,
                titlesData: FlTitlesData(
                  topTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  rightTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  leftTitles: AxisTitles(
                    axisNameWidget: Text(
                      einheit,
                      style: textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 56,
                      interval: intervall,
                      getTitlesWidget: (wert, meta) => Text(
                        vrtxZahlText(
                          wert,
                          dezimalstellen: intervall < 1 ? 1 : 0,
                        ),
                        style: textTheme.bodySmall?.copyWith(fontSize: 10),
                      ),
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    axisNameWidget: Text(
                      'Datum',
                      style: textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 36,
                      interval: xIntervall,
                      minIncluded: true,
                      maxIncluded: beschriftungen > 1,
                      getTitlesWidget: (wert, meta) {
                        final datum = DateTime.fromMillisecondsSinceEpoch(
                          wert.round(),
                        );
                        return Text(
                          '${datum.day.toString().padLeft(2, '0')}.${datum.month.toString().padLeft(2, '0')}.',
                          style: textTheme.bodySmall?.copyWith(fontSize: 10),
                        );
                      },
                    ),
                  ),
                ),
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  horizontalInterval: intervall,
                  getDrawingHorizontalLine: (wert) => FlLine(
                    color: scheme.outlineVariant.withValues(alpha: 0.55),
                    strokeWidth: 1,
                  ),
                ),
                borderData: FlBorderData(
                  show: true,
                  border: Border(
                    left: BorderSide(color: scheme.outlineVariant),
                    bottom: BorderSide(color: scheme.outlineVariant),
                  ),
                ),
                lineTouchData: LineTouchData(
                  touchCallback: (event, response) {
                    if (event is! FlTapUpEvent ||
                        response?.lineBarSpots?.isNotEmpty != true) {
                      return;
                    }
                    final spot = response!.lineBarSpots!.first;
                    final datum = DateTime.fromMillisecondsSinceEpoch(
                      spot.x.round(),
                    );
                    onWertGetippt?.call(datum, spot.y);
                  },
                  touchTooltipData: LineTouchTooltipData(
                    maxContentWidth: 240,
                    fitInsideHorizontally: true,
                    fitInsideVertically: true,
                    getTooltipColor: (spot) => scheme.surfaceContainerHighest,
                    getTooltipItems: (spots) => [
                      for (final spot in spots)
                        LineTooltipItem(
                          '${vrtxDatumText(DateTime.fromMillisecondsSinceEpoch(spot.x.round()))}\n${format(spot.y)}',
                          textTheme.bodySmall!.copyWith(
                            color: scheme.onSurface,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                    ],
                  ),
                ),
                lineBarsData: [
                  LineChartBarData(
                    spots: [
                      for (final (datum, wert) in werte)
                        FlSpot(datum.millisecondsSinceEpoch.toDouble(), wert),
                    ],
                    isCurved: false,
                    barWidth: 2.5,
                    color: scheme.primary,
                    dotData: FlDotData(show: werte.length <= 31),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  static double _achsenIntervall(double min, double max) {
    final roh = math.max((max - min) / 4, 0.001);
    final potens = math.pow(10, (math.log(roh) / math.ln10).floor()).toDouble();
    final normiert = roh / potens;
    final faktor = normiert <= 1
        ? 1
        : normiert <= 2
        ? 2
        : normiert <= 5
        ? 5
        : 10;
    return faktor * potens;
  }
}

class WerteVerlaufKarte extends StatelessWidget {
  final String titel;
  final String einheit;
  final String beschreibung;
  final List<(DateTime, double)> werte;
  final int dezimalstellen;
  final bool nullBasis;
  final Widget? auswahl;
  final Future<void> Function()? onDetails;

  const WerteVerlaufKarte({
    super.key,
    required this.titel,
    required this.einheit,
    required this.beschreibung,
    required this.werte,
    this.dezimalstellen = 0,
    this.nullBasis = true,
    this.auswahl,
    this.onDetails,
  });

  Future<void> _details(BuildContext context) async {
    if (onDetails != null) return onDetails!();
    if (werte.isEmpty) {
      return vrtxDetailsAnzeigen(
        context,
        titel: titel,
        untertitel: 'Für diesen Zeitraum sind keine Messwerte gespeichert.',
      );
    }
    final zahlen = werte.map((wert) => wert.$2).toList();
    final minimum = zahlen.reduce(math.min);
    final maximum = zahlen.reduce(math.max);
    final schnitt =
        zahlen.fold<double>(0, (summe, wert) => summe + wert) / zahlen.length;
    String format(double wert) =>
        '${vrtxZahlText(wert, dezimalstellen: dezimalstellen)} $einheit';
    return vrtxDetailsAnzeigen(
      context,
      titel: titel,
      untertitel: beschreibung,
      eintraege: [
        VrtxDetailEintrag('Anzahl Messwerte', '${werte.length}'),
        VrtxDetailEintrag('Durchschnitt', format(schnitt)),
        VrtxDetailEintrag('Niedrigster Wert', format(minimum)),
        VrtxDetailEintrag('Höchster Wert', format(maximum)),
        VrtxDetailEintrag('Erster Messwert', vrtxDatumText(werte.first.$1)),
        VrtxDetailEintrag('Letzter Messwert', vrtxDatumText(werte.last.$1)),
        for (final wert in werte.reversed)
          VrtxDetailEintrag(vrtxDatumText(wert.$1), format(wert.$2)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(titel, style: textTheme.titleLarge),
                      const SizedBox(height: 4),
                      Text(
                        beschreibung,
                        style: textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: werte.isEmpty ? null : () => _details(context),
                  child: const Text('Details'),
                ),
              ],
            ),
            if (auswahl != null) ...[const SizedBox(height: 16), auswahl!],
            const SizedBox(height: 20),
            if (werte.isEmpty)
              Text(
                'Keine Daten im gewählten Bereich.',
                style: textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              )
            else
              WerteVerlaufDiagramm(
                werte: werte,
                einheit: einheit,
                dezimalstellen: dezimalstellen,
                nullBasis: nullBasis,
                onWertGetippt: (datum, wert) => vrtxDetailsAnzeigen(
                  context,
                  titel: titel,
                  untertitel: beschreibung,
                  eintraege: [
                    VrtxDetailEintrag('Datum', vrtxDatumText(datum)),
                    VrtxDetailEintrag(
                      'Wert',
                      '${vrtxZahlText(wert, dezimalstellen: dezimalstellen)} $einheit',
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
