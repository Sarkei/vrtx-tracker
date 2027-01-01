import 'dart:math' as math;

import 'package:clock/clock.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/util.dart';
import '../../data/db.dart';
import '../../l10n/app_localizations.dart';
import '../../state/app_state.dart';
import '../common.dart';
import '../einstellungen/einstellungen_action.dart';
import '../shell.dart';
import '../widgets/werte_verlauf.dart';
import 'muskelkarte.dart';
import 'pr_historie_karte.dart';
import 'trainingslast_karte.dart';

/// Ausschliesslich Trainingsauswertung. Garmin-Gesundheitswerte liegen in Vital.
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
    final sessions = ref.watch(sessionsVerlaufProvider);
    final einheiten = sessions.valueOrNull ?? const <WorkoutSession>[];
    final jetzt = clock.now();
    final heute = DateTime(jetzt.year, jetzt.month, jetzt.day);
    final ab = heute.subtract(Duration(days: _bereich - 1));
    final morgen = heute.add(const Duration(days: 1));
    final fenster = einheiten.where((session) {
      final beginn = session.startedAt.toLocal();
      return !beginn.isBefore(ab) && beginn.isBefore(morgen);
    }).toList()..sort((a, b) => a.startedAt.compareTo(b.startedAt));
    final tagewerte = _trainingsdauerProTag(fenster);

    return Scaffold(
      body: SafeArea(
        child: VrtxPage(
          children: [
            VrtxSeitenKopf(
              titel: AppLocalizations.of(context).navStatistiken,
              beschreibung: 'Trainingseinheiten, Trainingszeit, Muskelgruppen und Wochenumfang im gewählten Zeitraum.',
              aktion: const EinstellungenAction(),
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final tage in _bereiche)
                  ChoiceChip(
                    label: Text(tage == 365 ? '12 Monate' : '$tage Tage'),
                    selected: _bereich == tage,
                    onSelected: (_) => setState(() => _bereich = tage),
                  ),
              ],
            ),
            if (fenster.isEmpty) ...[
              const SizedBox(height: 24),
              VrtxLeerZustand(
                icon: Icons.insights_outlined,
                titel: 'Noch keine Trainingseinheiten im gewählten Zeitraum',
                text: 'Schließe eine Trainingseinheit ab. Danach erscheinen hier Dauer, Muskelgruppen und Wochenumfang. Garmin-Gesundheitswerte findest du unter Vital.',
                aktionsText: 'Training öffnen',
                onPressed: () => ref.read(appTabProvider.notifier).state = 1,
              ),
            ] else ...[
              const SizedBox(height: 12),
              Text(
                _zeitraumText(fenster),
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              const VrtxAbschnitt(
                'Training',
                beschreibung: 'Begonnene und abgeschlossene Einheiten sowie erfasste Trainingszeit.',
              ),
              _TrainingUebersicht(einheiten: fenster),
              const SizedBox(height: 12),
              Muskelkarte(tage: _bereich),
              const SizedBox(height: 12),
              WerteVerlaufKarte(
                titel: 'Trainingsdauer pro Tag',
                einheit: 'min',
                beschreibung:
                    'Summe abgeschlossener Trainingseinheiten pro Kalendertag.',
                werte: tagewerte,
              ),
              const SizedBox(height: 12),
              TrainingslastKarte(tage: _bereich),
              const SizedBox(height: 12),
              _WochenKarte(einheiten: fenster),
              const VrtxAbschnitt(
                'Einzelne Trainingseinheiten',
                beschreibung:
                    'Alle Einheiten im gewählten Zeitraum, neueste zuerst.',
              ),
              Card(
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    for (final session in fenster.reversed)
                      ListTile(
                        leading: Icon(
                          session.endedAt == null
                              ? Icons.play_circle_outline
                              : Icons.check_circle_outline,
                        ),
                        title: Text(session.name),
                        subtitle: Text(
                          '${vrtxDatumText(session.startedAt.toLocal())}  |  ${_sessionDauer(session)}',
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => _sessionDetails(context, session),
                      ),
                  ],
                ),
              ),
            ],
            // PR-Historie (C6) ist zeitraumunabhängig (gesamte Historie)
            // und steht deshalb außerhalb der Fenster-if/else oben.
            const SizedBox(height: 12),
            const PrHistorieKarte(),
          ],
        ),
      ),
    );
  }

  static List<(DateTime, double)> _trainingsdauerProTag(
    List<WorkoutSession> einheiten,
  ) {
    final tage = <DateTime, double>{};
    for (final session in einheiten) {
      if (session.endedAt == null) continue;
      final start = session.startedAt.toLocal();
      final tag = DateTime(start.year, start.month, start.day);
      final minuten =
          session.endedAt!.difference(session.startedAt).inSeconds / 60;
      tage[tag] = (tage[tag] ?? 0) + minuten;
    }
    return tage.entries.map((eintrag) => (eintrag.key, eintrag.value)).toList()
      ..sort((a, b) => a.$1.compareTo(b.$1));
  }

  static String _zeitraumText(List<WorkoutSession> einheiten) {
    final daten =
        einheiten.map((session) => session.startedAt.toLocal()).toList()
          ..sort();
    if (daten.length == 1) return 'Datenstand: ${vrtxDatumText(daten.first)}';
    return 'Trainingseinheiten von ${vrtxDatumText(daten.first)} bis ${vrtxDatumText(daten.last)}';
  }

  static String _sessionDauer(WorkoutSession session) {
    if (session.endedAt == null) return 'nicht abgeschlossen';
    return dauerText(session.endedAt!.difference(session.startedAt).inSeconds);
  }

  static Future<void> _sessionDetails(
    BuildContext context,
    WorkoutSession session,
  ) {
    return vrtxDetailsAnzeigen(
      context,
      titel: session.name,
      untertitel: 'Trainingsdetails aus der lokal gespeicherten Einheit.',
      eintraege: [
        VrtxDetailEintrag('Beginn', vrtxDatumText(session.startedAt.toLocal())),
        VrtxDetailEintrag(
          'Status',
          session.endedAt == null ? 'nicht abgeschlossen' : 'abgeschlossen',
        ),
        VrtxDetailEintrag('Erfasste Dauer', _sessionDauer(session)),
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
      untertitel: 'Alle begonnene Einheiten und ihre erfasste Dauer.',
      eintraege: [
        VrtxDetailEintrag('Einheiten', '${einheiten.length}'),
        VrtxDetailEintrag('Abgeschlossen', '${abgeschlossen.length}'),
        VrtxDetailEintrag('Erfasste Trainingszeit', dauerText(sekunden)),
        for (final session in einheiten.reversed)
          VrtxDetailEintrag(
            '${vrtxDatumText(session.startedAt.toLocal())}, ${session.name}',
            _sessionDauer(session),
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
    final abgeschlossen = einheiten
        .where((session) => session.endedAt != null)
        .length;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        leading: const Icon(Icons.fitness_center_outlined),
        title: Text(
          '${einheiten.length} ${einheiten.length == 1 ? 'Einheit' : 'Einheiten'} im Zeitraum',
        ),
        subtitle: Text(
          '$abgeschlossen abgeschlossen. Details und vollständige Historie öffnen.',
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => _StatistikScreenState._trainingDetails(context, einheiten),
      ),
    );
  }
}

class _WochenKarte extends StatelessWidget {
  final List<WorkoutSession> einheiten;

  const _WochenKarte({required this.einheiten});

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

  Future<void> _details(
    BuildContext context,
    List<MapEntry<DateTime, int>> wochen,
  ) {
    return vrtxDetailsAnzeigen(
      context,
      titel: 'Einheiten pro Woche',
      untertitel: 'Kalenderwochen ab Montag im gewählten Zeitraum.',
      eintraege: [
        for (final woche in wochen.reversed)
          VrtxDetailEintrag(
            'Woche ab ${vrtxDatumText(woche.key)}',
            '${woche.value} ${woche.value == 1 ? 'Einheit' : 'Einheiten'}',
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final wochen = _wochen(einheiten);
    final maximum = wochen.isEmpty
        ? 0
        : wochen.map((woche) => woche.value).reduce(math.max);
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
                  onPressed: wochen.isEmpty
                      ? null
                      : () => _details(context, wochen),
                  child: const Text('Details'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              wochen.isEmpty
                  ? 'Noch keine abgeschlossenen Einheiten im gewählten Bereich.'
                  : '${wochen.length} ${wochen.length == 1 ? 'Trainingswoche' : 'Trainingswochen'} im Bereich. Die Wochen beginnen am Montag.',
              style: textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            if (wochen.isNotEmpty) ...[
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
                          style: textTheme.bodySmall,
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
                          style: textTheme.bodySmall,
                        ),
                        sideTitles: SideTitles(
                          showTitles: true,
                          reservedSize: 36,
                          interval: math.max<double>(
                            1,
                            (wochen.length / 4).ceil().toDouble(),
                          ),
                          getTitlesWidget: (wert, meta) {
                            final index = wert.toInt();
                            if (index < 0 || index >= wochen.length) {
                              return const SizedBox.shrink();
                            }
                            final datum = wochen[index].key;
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
                        if (event is! FlTapUpEvent || response?.spot == null) {
                          return;
                        }
                        final index = response!.spot!.touchedBarGroupIndex;
                        if (index >= 0 && index < wochen.length) {
                          _details(context, [wochen[index]]);
                        }
                      },
                      touchTooltipData: BarTouchTooltipData(
                        getTooltipColor: (group) =>
                            scheme.surfaceContainerHighest,
                        getTooltipItem: (gruppe, index, stab, stabIndex) {
                          final woche = wochen[gruppe.x.toInt()];
                          return BarTooltipItem(
                            'Woche ab ${vrtxDatumText(woche.key)}\n${woche.value} ${woche.value == 1 ? 'Einheit' : 'Einheiten'}',
                            textTheme.bodySmall!.copyWith(
                              color: scheme.onSurface,
                            ),
                          );
                        },
                      ),
                    ),
                    barGroups: [
                      for (var i = 0; i < wochen.length; i++)
                        BarChartGroupData(
                          x: i,
                          barRods: [
                            BarChartRodData(
                              toY: wochen[i].value.toDouble(),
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
}
