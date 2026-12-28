import 'dart:math' as math;

import 'package:clock/clock.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/util.dart';
import '../../data/db.dart';
import '../../state/app_state.dart';
import '../common.dart';
import '../shell.dart';
import 'muskelkarte.dart';

/// Wertet Training, Gesundheit und Erholung getrennt, aber in einem
/// gemeinsamen Zeitraum aus. Alle Kennzahlen und Diagramme bieten Details.
class StatistikScreen extends ConsumerStatefulWidget {
  const StatistikScreen({super.key});

  @override
  ConsumerState<StatistikScreen> createState() => _StatistikScreenState();
}

class _StatistikScreenState extends ConsumerState<StatistikScreen> {
  int _bereich = 30;

  static const _bereiche = [7, 30, 90, 365];

  @override
  Widget build(BuildContext context) {
    final reihe = ref.watch(gesundheitReiheProvider);
    final sessions = ref.watch(sessionsVerlaufProvider);
    final tage = reihe.valueOrNull ?? const <HealthDay>[];
    final einheiten = sessions.valueOrNull ?? const <WorkoutSession>[];
    final jetzt = clock.now();
    final heute = DateTime(jetzt.year, jetzt.month, jetzt.day);
    final ab = heute.subtract(Duration(days: _bereich - 1));
    final morgen = heute.add(const Duration(days: 1));
    final fenster = tage.where((tag) {
      final datum = _alsDatum(tag.tagYmd);
      return datum != null && !datum.isBefore(ab) && datum.isBefore(morgen);
    }).toList()..sort((a, b) => a.tagYmd.compareTo(b.tagYmd));
    final einheitenFenster = einheiten.where((session) {
      final beginn = session.startedAt.toLocal();
      return !beginn.isBefore(ab) && beginn.isBefore(morgen);
    }).toList()..sort((a, b) => a.startedAt.compareTo(b.startedAt));
    final leer = fenster.isEmpty && einheitenFenster.isEmpty;

    return Scaffold(
      body: SafeArea(
        child: VrtxPage(
          children: [
            const VrtxSeitenKopf(
              titel: 'Auswertung',
              beschreibung: 'Training, Gesundheit und Erholung im gewählten Zeitraum. Kennzahlen und Diagramme öffnen weitere Details.',
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final tagezahl in _bereiche)
                  ChoiceChip(
                    label: Text(
                      tagezahl == 365 ? '12 Monate' : '$tagezahl Tage',
                    ),
                    selected: _bereich == tagezahl,
                    onSelected: (_) => setState(() => _bereich = tagezahl),
                  ),
              ],
            ),
            if (!leer) ...[
              const SizedBox(height: 12),
              Text(
                _zeitraumText(fenster, einheitenFenster),
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              const VrtxAbschnitt(
                'Training',
                beschreibung:
                    'Einheiten, Wochenumfang und beanspruchte Muskelgruppen.',
              ),
              _TrainingUebersicht(einheiten: einheitenFenster),
              const SizedBox(height: 12),
              Muskelkarte(tage: _bereich),
              const SizedBox(height: 12),
              _WochenKarte(einheiten: einheitenFenster),
              const VrtxAbschnitt(
                'Gesundheit und Erholung',
                beschreibung: 'Schlaf, Aktivität und Körperwerte aus den gespeicherten Garmin-Daten.',
              ),
              _kennzahlenUebersicht(fenster),
              const SizedBox(height: 12),
              Text(
                'Diagramm antippen für den Einzelwert. Über „Details“ öffnet die vollständige Liste.',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 12),
              _TagesKarte(
                titel: 'Schritte pro Tag',
                einheit: 'Schritte',
                beschreibung: 'Tägliche Schrittzahl laut Garmin.',
                tage: _werte(fenster, (tag) => tag.schritte?.toDouble()),
              ),
              const SizedBox(height: 12),
              _TagesKarte(
                titel: 'Schlaf pro Tag',
                einheit: 'Stunden',
                beschreibung: 'Gesamte Schlafdauer in Stunden.',
                dezimalstellen: 1,
                tage: _werte(
                  fenster,
                  (tag) => tag.schlafDauerS == null
                      ? null
                      : tag.schlafDauerS! / 3600,
                ),
              ),
              const SizedBox(height: 12),
              _TagesKarte(
                titel: 'Kalorienverbrauch pro Tag',
                einheit: 'kcal',
                beschreibung: 'Gesamtverbrauch laut Garmin, inklusive Grund- und Aktivumsatz.',
                tage: _werte(fenster, (tag) => tag.kcalGesamt?.toDouble()),
              ),
              const SizedBox(height: 12),
              _TagesKarte(
                titel: 'Ruhepuls pro Tag',
                einheit: 'bpm',
                beschreibung: 'Herzfrequenz in Ruhe in Schlägen pro Minute.',
                nullBasis: false,
                tage: _werte(fenster, (tag) => tag.hfRuhe?.toDouble()),
              ),
            ] else ...[
              const SizedBox(height: 24),
              VrtxLeerZustand(
                icon: Icons.insights_outlined,
                titel: 'Noch keine Daten im gewählten Zeitraum',
                text: 'Übernimm in der Gesundheit den vorhandenen Serververlauf oder schließe eine Trainingseinheit ab. Danach erscheinen hier die Auswertungen.',
                aktionsText: 'Gesundheitsdaten laden',
                onPressed: () => ref.read(appTabProvider.notifier).state = 4,
              ),
            ],
          ],
        ),
      ),
    );
  }

  static DateTime? _alsDatum(String wert) {
    final datum = datumKurz(wert);
    return datum == null ? null : DateTime.parse(datum);
  }

  static List<(DateTime, double)> _werte(
    List<HealthDay> tage,
    double? Function(HealthDay tag) auswahl,
  ) {
    final ergebnis = <(DateTime, double)>[];
    for (final tag in tage) {
      final datum = _alsDatum(tag.tagYmd);
      final wert = auswahl(tag);
      if (datum != null && wert != null) ergebnis.add((datum, wert));
    }
    return ergebnis;
  }

  static String _zeitraumText(
    List<HealthDay> tage,
    List<WorkoutSession> einheiten,
  ) {
    final daten = <DateTime>[
      for (final tag in tage) _alsDatum(tag.tagYmd)!,
      for (final session in einheiten) session.startedAt.toLocal(),
    ]..sort();
    if (daten.length == 1) return 'Datenstand: ${_datum(daten.first)}';
    return 'Daten im gewählten Bereich: ${_datum(daten.first)} bis ${_datum(daten.last)}';
  }

  static String _datum(DateTime datum) =>
      '${datum.day.toString().padLeft(2, '0')}.${datum.month.toString().padLeft(2, '0')}.${datum.year}';

  static String _gruppiert(num wert, {int dezimalstellen = 0}) {
    final text = wert.toStringAsFixed(dezimalstellen).replaceAll('.', ',');
    final teile = text.split(',');
    teile[0] = teile[0].replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (match) => '.',
    );
    return teile.join(',');
  }

  Widget _kennzahlenUebersicht(List<HealthDay> fenster) {
    final schritte = _werte(fenster, (tag) => tag.schritte?.toDouble());
    final schlaf = _werte(
      fenster,
      (tag) => tag.schlafDauerS == null ? null : tag.schlafDauerS! / 3600,
    );
    final verbrauch = _werte(fenster, (tag) => tag.kcalGesamt?.toDouble());
    final ruhepuls = _werte(fenster, (tag) => tag.hfRuhe?.toDouble());
    return LayoutBuilder(
      builder: (context, constraints) => GridView.count(
        crossAxisCount: constraints.maxWidth < 560 ? 2 : 4,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: constraints.maxWidth < 560 ? 1.25 : 1.35,
        children: [
          VrtxKennzahl(
            icon: Icons.directions_walk,
            label: 'Ø Schritte/Tag',
            wert: _durchschnittText(schritte),
            onTap: () => _wertDetails(
              context,
              titel: 'Schritte im Zeitraum',
              einheit: 'Schritte',
              werte: schritte,
              beschreibung: 'Durchschnitt pro Tag mit vorhandenem Messwert.',
            ),
          ),
          VrtxKennzahl(
            icon: Icons.bedtime_outlined,
            label: 'Ø Schlaf/Tag',
            wert: _durchschnittText(schlaf, dezimalstellen: 1, suffix: ' h'),
            onTap: () => _wertDetails(
              context,
              titel: 'Schlaf im Zeitraum',
              einheit: 'Stunden',
              dezimalstellen: 1,
              werte: schlaf,
              beschreibung: 'Durchschnitt pro Nacht mit vorhandenem Messwert.',
            ),
          ),
          VrtxKennzahl(
            icon: Icons.local_fire_department_outlined,
            label: 'Ø kcal/Tag',
            wert: _durchschnittText(verbrauch),
            onTap: () => _wertDetails(
              context,
              titel: 'Kalorienverbrauch im Zeitraum',
              einheit: 'kcal',
              werte: verbrauch,
              beschreibung:
                  'Durchschnittlicher Garmin-Gesamtverbrauch pro Tag.',
            ),
          ),
          VrtxKennzahl(
            icon: Icons.favorite_outline,
            label: 'Ø Ruhepuls',
            wert: _durchschnittText(ruhepuls, suffix: ' bpm'),
            onTap: () => _wertDetails(
              context,
              titel: 'Ruhepuls im Zeitraum',
              einheit: 'bpm',
              werte: ruhepuls,
              beschreibung:
                  'Durchschnitt der täglich gemeldeten Ruheherzfrequenz.',
            ),
          ),
        ],
      ),
    );
  }

  static String _durchschnittText(
    List<(DateTime, double)> werte, {
    int dezimalstellen = 0,
    String suffix = '',
  }) {
    if (werte.isEmpty) return '-';
    final schnitt =
        werte.fold<double>(0, (summe, wert) => summe + wert.$2) / werte.length;
    return '${_gruppiert(schnitt, dezimalstellen: dezimalstellen)}$suffix';
  }

  static Future<void> _wertDetails(
    BuildContext context, {
    required String titel,
    required String einheit,
    required List<(DateTime, double)> werte,
    required String beschreibung,
    int dezimalstellen = 0,
  }) {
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
        '${_gruppiert(wert, dezimalstellen: dezimalstellen)} $einheit';
    return vrtxDetailsAnzeigen(
      context,
      titel: titel,
      untertitel: beschreibung,
      eintraege: [
        VrtxDetailEintrag('Anzahl Messwerte', '${werte.length}'),
        VrtxDetailEintrag('Durchschnitt', format(schnitt)),
        VrtxDetailEintrag('Niedrigster Wert', format(minimum)),
        VrtxDetailEintrag('Höchster Wert', format(maximum)),
        VrtxDetailEintrag('Erster Messwert', _datum(werte.first.$1)),
        VrtxDetailEintrag('Letzter Messwert', _datum(werte.last.$1)),
        for (final wert in werte.reversed)
          VrtxDetailEintrag(_datum(wert.$1), format(wert.$2)),
      ],
    );
  }

  static Future<void> _trainingDetails(
    BuildContext context,
    List<WorkoutSession> einheiten,
  ) {
    final abgeschlossen = einheiten.where((session) => session.endedAt != null);
    final sekunden = einheiten.fold<int>(
      0,
      (summe, session) =>
          summe +
          (session.endedAt?.difference(session.startedAt).inSeconds ?? 0),
    );
    return vrtxDetailsAnzeigen(
      context,
      titel: 'Training im Zeitraum',
      untertitel: 'Begonnene Einheiten und ihre erfasste Dauer.',
      eintraege: [
        VrtxDetailEintrag('Einheiten', '${einheiten.length}'),
        VrtxDetailEintrag('Abgeschlossen', '${abgeschlossen.length}'),
        VrtxDetailEintrag('Erfasste Trainingszeit', dauerText(sekunden)),
        for (final session in einheiten.reversed.take(30))
          VrtxDetailEintrag(
            '${_datum(session.startedAt.toLocal())}, ${session.name}',
            session.endedAt == null
                ? 'nicht abgeschlossen'
                : dauerText(
                    session.endedAt!.difference(session.startedAt).inSeconds,
                  ),
          ),
      ],
    );
  }
}

class _TrainingUebersicht extends StatelessWidget {
  final List<WorkoutSession> einheiten;

  const _TrainingUebersicht({required this.einheiten});

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        leading: const Icon(Icons.fitness_center_outlined),
        title: Text(
          '${einheiten.length} ${einheiten.length == 1 ? 'Einheit' : 'Einheiten'} im Zeitraum',
        ),
        subtitle: const Text('Dauer und abgeschlossene Einheiten ansehen'),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => _StatistikScreenState._trainingDetails(context, einheiten),
      ),
    );
  }
}

class _TagesKarte extends StatelessWidget {
  final String titel;
  final String einheit;
  final String beschreibung;
  final List<(DateTime, double)> tage;
  final int dezimalstellen;
  final bool nullBasis;

  const _TagesKarte({
    required this.titel,
    required this.einheit,
    required this.beschreibung,
    required this.tage,
    this.dezimalstellen = 0,
    this.nullBasis = true,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final kopf = Row(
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
          onPressed: tage.isEmpty
              ? null
              : () => _StatistikScreenState._wertDetails(
                  context,
                  titel: titel,
                  einheit: einheit,
                  dezimalstellen: dezimalstellen,
                  werte: tage,
                  beschreibung: beschreibung,
                ),
          child: const Text('Details'),
        ),
      ],
    );
    if (tage.isEmpty) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              kopf,
              const SizedBox(height: 12),
              Text(
                'Keine Daten im gewählten Bereich.',
                style: textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      );
    }

    final werte = tage.map((tag) => tag.$2).toList();
    final minimum = werte.reduce(math.min);
    final maximum = werte.reduce(math.max);
    final spanne = maximum - minimum;
    final polster = spanne == 0
        ? math.max(1, maximum.abs() * 0.1)
        : spanne * 0.15;
    final minY = nullBasis ? 0.0 : math.max(0, minimum - polster);
    final maxY = maximum + polster;
    final intervall = _achsenIntervall(minY.toDouble(), maxY.toDouble());
    final ersteMs = tage.first.$1.millisecondsSinceEpoch;
    final letzteMs = tage.last.$1.millisecondsSinceEpoch;
    final minX = tage.length == 1 ? ersteMs - 43200000 : ersteMs;
    final maxX = tage.length == 1 ? letzteMs + 43200000 : letzteMs;

    String format(double wert) =>
        '${_StatistikScreenState._gruppiert(wert, dezimalstellen: dezimalstellen)} $einheit';

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            kopf,
            const SizedBox(height: 20),
            Semantics(
              label:
                  '$titel. Werteachse in $einheit, Datumsachse von ${_StatistikScreenState._datum(tage.first.$1)} bis ${_StatistikScreenState._datum(tage.last.$1)}.',
              child: SizedBox(
                height: 230,
                child: LineChart(
                  LineChartData(
                    minX: minX.toDouble(),
                    maxX: maxX.toDouble(),
                    minY: minY.toDouble(),
                    maxY: maxY.toDouble(),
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
                          reservedSize: 52,
                          interval: intervall,
                          getTitlesWidget: (wert, meta) => Text(
                            _StatistikScreenState._gruppiert(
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
                          reservedSize: 34,
                          interval: math.max<double>(
                            86400000,
                            ((maxX - minX) / 86400000 / 4).ceil() * 86400000.0,
                          ),
                          getTitlesWidget: (wert, meta) {
                            final datum = DateTime.fromMillisecondsSinceEpoch(
                              wert.round(),
                            );
                            return Text(
                              '${datum.day.toString().padLeft(2, '0')}.${datum.month.toString().padLeft(2, '0')}.',
                              style: textTheme.bodySmall?.copyWith(
                                fontSize: 10,
                              ),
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
                        _StatistikScreenState._wertDetails(
                          context,
                          titel: titel,
                          einheit: einheit,
                          dezimalstellen: dezimalstellen,
                          werte: [(datum, spot.y)],
                          beschreibung: beschreibung,
                        );
                      },
                      touchTooltipData: LineTouchTooltipData(
                        maxContentWidth: 240,
                        fitInsideHorizontally: true,
                        fitInsideVertically: true,
                        getTooltipColor: (spot) =>
                            scheme.surfaceContainerHighest,
                        getTooltipItems: (spots) => [
                          for (final spot in spots)
                            LineTooltipItem(
                              '${_StatistikScreenState._datum(DateTime.fromMillisecondsSinceEpoch(spot.x.round()))}\n${format(spot.y)}',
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
                          for (final (datum, wert) in tage)
                            FlSpot(
                              datum.millisecondsSinceEpoch.toDouble(),
                              wert,
                            ),
                        ],
                        isCurved: false,
                        barWidth: 2.5,
                        color: scheme.primary,
                        dotData: FlDotData(show: tage.length <= 31),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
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

class _WochenKarte extends StatelessWidget {
  final List<WorkoutSession> einheiten;

  const _WochenKarte({required this.einheiten});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final sortiert = _wochen(einheiten);
    final maximum = sortiert.isEmpty
        ? 0
        : sortiert.map((woche) => woche.value).reduce(math.max);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Abgeschlossene Einheiten pro Woche',
                    style: textTheme.titleLarge,
                  ),
                ),
                TextButton(
                  onPressed: sortiert.isEmpty ? null : () => _details(context),
                  child: const Text('Details'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              sortiert.isEmpty
                  ? 'Noch keine abgeschlossenen Einheiten im gewählten Bereich.'
                  : '${sortiert.length} ${sortiert.length == 1 ? 'Trainingswoche' : 'Trainingswochen'} im Bereich. Die Wochen beginnen am Montag.',
              style: textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            if (sortiert.isNotEmpty) ...[
              const SizedBox(height: 20),
              SizedBox(
                height: 220,
                child: BarChart(
                  BarChartData(
                    minY: 0,
                    maxY: (maximum + 1).toDouble(),
                    titlesData: FlTitlesData(
                      topTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false),
                      ),
                      rightTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false),
                      ),
                      leftTitles: AxisTitles(
                        axisNameWidget: Text(
                          'Einheiten',
                          style: textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                        sideTitles: SideTitles(
                          showTitles: true,
                          reservedSize: 44,
                          interval: 1,
                          getTitlesWidget: (wert, meta) => Text(
                            wert.toInt().toString(),
                            style: textTheme.bodySmall?.copyWith(fontSize: 10),
                          ),
                        ),
                      ),
                      bottomTitles: AxisTitles(
                        axisNameWidget: Text(
                          'Woche ab',
                          style: textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                        sideTitles: SideTitles(
                          showTitles: true,
                          reservedSize: 34,
                          interval: math.max<double>(
                            1,
                            (sortiert.length / 4).ceil().toDouble(),
                          ),
                          getTitlesWidget: (wert, meta) {
                            final index = wert.toInt();
                            if (index < 0 || index >= sortiert.length) {
                              return const SizedBox.shrink();
                            }
                            final datum = sortiert[index].key;
                            return Text(
                              '${datum.day.toString().padLeft(2, '0')}.${datum.month.toString().padLeft(2, '0')}.',
                              style: textTheme.bodySmall?.copyWith(
                                fontSize: 10,
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                    gridData: FlGridData(
                      show: true,
                      drawVerticalLine: false,
                      horizontalInterval: 1,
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
                    barTouchData: BarTouchData(
                      touchCallback: (event, response) {
                        if (event is! FlTapUpEvent ||
                            response?.spot?.touchedBarGroupIndex == null) {
                          return;
                        }
                        final index = response!.spot!.touchedBarGroupIndex;
                        if (index < 0 || index >= sortiert.length) return;
                        final woche = sortiert[index];
                        vrtxDetailsAnzeigen(
                          context,
                          titel:
                              'Trainingswoche ab ${_StatistikScreenState._datum(woche.key)}',
                          untertitel: 'Abgeschlossene Einheiten in dieser Kalenderwoche.',
                          eintraege: [
                            VrtxDetailEintrag('Einheiten', '${woche.value}'),
                            for (final session in einheiten.where((session) {
                              if (session.endedAt == null) return false;
                              final tag = session.startedAt.toLocal();
                              final montag = tag.subtract(
                                Duration(days: tag.weekday - 1),
                              );
                              final beginn = DateTime(
                                montag.year,
                                montag.month,
                                montag.day,
                              );
                              return beginn == woche.key;
                            }))
                              VrtxDetailEintrag(
                                session.name,
                                _StatistikScreenState._datum(
                                  session.startedAt.toLocal(),
                                ),
                              ),
                          ],
                        );
                      },
                      touchTooltipData: BarTouchTooltipData(
                        maxContentWidth: 220,
                        fitInsideHorizontally: true,
                        fitInsideVertically: true,
                        getTooltipColor: (group) =>
                            scheme.surfaceContainerHighest,
                        getTooltipItem: (gruppe, index, stab, stabIndex) {
                          final woche = sortiert[gruppe.x.toInt()];
                          return BarTooltipItem(
                            'Woche ab ${_StatistikScreenState._datum(woche.key)}\n${woche.value} ${woche.value == 1 ? 'Einheit' : 'Einheiten'}',
                            textTheme.bodySmall!.copyWith(
                              color: scheme.onSurface,
                              fontWeight: FontWeight.w600,
                            ),
                          );
                        },
                      ),
                    ),
                    barGroups: [
                      for (var i = 0; i < sortiert.length; i++)
                        BarChartGroupData(
                          x: i,
                          barRods: [
                            BarChartRodData(
                              toY: sortiert[i].value.toDouble(),
                              width: 18,
                              borderRadius: BorderRadius.circular(4),
                              color: scheme.primary,
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  static List<MapEntry<DateTime, int>> _wochen(List<WorkoutSession> einheiten) {
    final wochen = <DateTime, int>{};
    for (final session in einheiten) {
      if (session.endedAt == null) continue;
      final tag = session.startedAt.toLocal();
      final montag = tag.subtract(Duration(days: tag.weekday - 1));
      final woche = DateTime(montag.year, montag.month, montag.day);
      wochen[woche] = (wochen[woche] ?? 0) + 1;
    }
    return wochen.entries.toList()..sort((a, b) => a.key.compareTo(b.key));
  }

  Future<void> _details(BuildContext context) {
    final sortiert = _wochen(einheiten);
    return vrtxDetailsAnzeigen(
      context,
      titel: 'Einheiten pro Woche',
      untertitel: 'Kalenderwochen ab Montag im gewählten Zeitraum.',
      eintraege: [
        for (final woche in sortiert.reversed)
          VrtxDetailEintrag(
            'Woche ab ${_StatistikScreenState._datum(woche.key)}',
            '${woche.value} ${woche.value == 1 ? 'Einheit' : 'Einheiten'}',
          ),
      ],
    );
  }
}
