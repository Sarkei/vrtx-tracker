import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/db.dart';
import '../../state/app_state.dart';
import '../common.dart';
import 'muskelkarte.dart';

/// Statistikbereich im MCI-Stil: grafische Auswertungen der Trainingsleistung,
/// der Garmin-Kennzahlen und des Kalorienverbrauchs über wählbare Bereiche.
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
    final heute = DateTime.now();
    final ab = heute.subtract(Duration(days: _bereich));
    final fenster = [
      for (final t in tage)
        if (!(_alsDatum(t.tagYmd) ?? heute).isBefore(ab)) t,
    ]..sort((a, b) => (_alsDatum(a.tagYmd) ?? heute)
        .compareTo(_alsDatum(b.tagYmd) ?? heute));
    final einheitenFenster = [
      for (final s in einheiten)
        if (!s.startedAt.isBefore(ab)) s,
    ];

    return Scaffold(
      body: SafeArea(
        child: VrtxPage(
          children: [
            const VrtxSeitenKopf(
              titel: 'Statistiken',
              beschreibung:
                  'Entwicklungen deiner Trainings, deines Verbrauchs und deiner Garmin-Werte.',
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final b in _bereiche)
                  ChoiceChip(
                    label: Text('$b Tage'),
                    selected: _bereich == b,
                    onSelected: (_) => setState(() => _bereich = b),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            const VrtxAbschnitt('Muskelkarte',
                beschreibung:
                    'Erledigte Sätze je Muskelgruppe der letzten sieben Tage.'),
            const Muskelkarte(),
            const SizedBox(height: 16),
            _kennzahlenUebersicht(fenster, einheitenFenster),
            const SizedBox(height: 16),
            _TagesKarte(
              titel: 'Schritte pro Tag',
              einheit: '',
              tage: [
                for (final t in fenster)
                  if (t.schritte != null)
                    (_alsDatum(t.tagYmd) ?? heute, t.schritte!.toDouble()),
              ],
            ),
            const SizedBox(height: 16),
            _TagesKarte(
              titel: 'Kalorienverbrauch pro Tag',
              einheit: ' kcal',
              tage: [
                for (final t in fenster)
                  if (t.kcalGesamt != null)
                    (_alsDatum(t.tagYmd) ?? heute, t.kcalGesamt!.toDouble()),
              ],
              zusaetze: 'Gesamtverbrauch laut Garmin, inklusive Aktivkalorien.',
            ),
            const SizedBox(height: 16),
            _TagesKarte(
              titel: 'Schlaf pro Tag',
              einheit: ' h',
              tage: [
                for (final t in fenster)
                  if (t.schlafDauerS != null)
                    (_alsDatum(t.tagYmd) ?? heute, t.schlafDauerS! / 3600),
              ],
            ),
            const SizedBox(height: 16),
            _TagesKarte(
              titel: 'Ruhepuls',
              einheit: ' bpm',
              tage: [
                for (final t in fenster)
                  if (t.hfRuhe != null)
                    (_alsDatum(t.tagYmd) ?? heute, t.hfRuhe!.toDouble()),
              ],
            ),
            const SizedBox(height: 16),
            _WochenKarte(einheiten: einheitenFenster),
            if (fenster.isEmpty && einheitenFenster.isEmpty) ...[
              const SizedBox(height: 8),
              const VrtxLeerZustand(
                icon: Icons.insights_outlined,
                titel: 'Noch keine Statistikdaten',
                text:
                    'Synchronisiere dein Garmin-Konto oder lade die Historie in der Gesundheits-Ansicht, damit Verläufe entstehen. Abgeschlossene Trainingseinheiten erscheinen automatisch.',
              ),
            ],
          ],
        ),
      ),
    );
  }

  static DateTime? _alsDatum(String wert) => DateTime.tryParse(wert);

  static String _gruppiert(int wert) => wert.toString().replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'), (m) => '.');

  Widget _kennzahlenUebersicht(
      List<HealthDay> fenster, List<WorkoutSession> einheiten) {
    final schritte = [
      for (final t in fenster)
        if (t.schritte != null) t.schritte!,
    ];
    final schlaf = [
      for (final t in fenster)
        if (t.schlafDauerS != null) t.schlafDauerS! / 3600,
    ];
    final verbrauch = [
      for (final t in fenster)
        if (t.kcalGesamt != null) t.kcalGesamt!,
    ];
    double durchschnitt(List<num> werte) =>
        werte.isEmpty ? 0 : werte.fold<double>(0, (a, b) => a + b) / werte.length;
    return LayoutBuilder(
      builder: (context, constraints) => GridView.count(
        crossAxisCount: constraints.maxWidth < 560 ? 2 : 4,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: 1.35,
        children: [
          VrtxKennzahl(
            icon: Icons.directions_walk,
            label: 'Ø Schritte/Tag',
            wert: schritte.isEmpty
                ? '-'
                : _gruppiert(durchschnitt(schritte).round()),
          ),
          VrtxKennzahl(
            icon: Icons.bedtime_outlined,
            label: 'Ø Schlaf/Tag',
            wert: schlaf.isEmpty
                ? '-'
                : '${durchschnitt(schlaf).toStringAsFixed(1).replaceAll('.', ',')} h',
          ),
          VrtxKennzahl(
            icon: Icons.local_fire_department_outlined,
            label: 'Ø kcal/Tag',
            wert: verbrauch.isEmpty
                ? '-'
                : _gruppiert(durchschnitt(verbrauch).round()),
          ),
          VrtxKennzahl(
            icon: Icons.fitness_center_outlined,
            label: 'Einheiten',
            wert: '${einheiten.length}',
          ),
        ],
      ),
    );
  }
}

class _TagesKarte extends StatelessWidget {
  final String titel;
  final String einheit;
  final String? zusaetze;
  final List<(DateTime, double)> tage;

  const _TagesKarte({
    required this.titel,
    required this.einheit,
    required this.tage,
    this.zusaetze,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (tage.isEmpty) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(titel, style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 8),
              Text(
                'Keine Daten im gewählten Bereich.',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
              ),
            ],
          ),
        ),
      );
    }
    final werte = tage.map((e) => e.$2).toList();
    var min = werte.reduce((a, b) => a < b ? a : b);
    var max = werte.reduce((a, b) => a > b ? a : b);
    if (max - min < 0.001) {
      min -= 1;
      max += 1;
    }
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: Text(titel,
                    style: Theme.of(context).textTheme.titleLarge)),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    '${min.toStringAsFixed(1)}$einheit – ${max.toStringAsFixed(1)}$einheit',
                    textAlign: TextAlign.right,
                    overflow: TextOverflow.ellipsis,
                    maxLines: 1,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                  ),
                ),
              ],
            ),
            if (zusaetze != null) ...[
              const SizedBox(height: 4),
              Text(zusaetze!, style: Theme.of(context).textTheme.bodySmall),
            ],
            const SizedBox(height: 16),
            SizedBox(
              height: 160,
              child: LineChart(
                LineChartData(
                  minY: min * 0.95,
                  maxY: max * 1.05,
                  titlesData: const FlTitlesData(show: false),
                  gridData: const FlGridData(show: false),
                  borderData: FlBorderData(show: false),
                  lineTouchData: const LineTouchData(enabled: false),
                  lineBarsData: [
                    LineChartBarData(
                      spots: [
                        for (final (tag, wert) in tage)
                          FlSpot(tag.millisecondsSinceEpoch.toDouble(), wert),
                      ],
                      isCurved: true,
                      barWidth: 2,
                      color: scheme.primary,
                      dotData: const FlDotData(show: false),
                      belowBarData: BarAreaData(
                        show: true,
                        color: scheme.primary.withValues(alpha: 0.08),
                      ),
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

class _WochenKarte extends StatelessWidget {
  final List<WorkoutSession> einheiten;

  const _WochenKarte({required this.einheiten});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final wochen = <DateTime, int>{};
    for (final s in einheiten) {
      final tag = s.startedAt;
      final montag = tag.subtract(Duration(days: tag.weekday - 1));
      final woche = DateTime(montag.year, montag.month, montag.day);
      wochen[woche] = (wochen[woche] ?? 0) + 1;
    }
    final sortiert = wochen.entries.toList()
      ..sort((a, b) => a.key.compareTo(b.key));
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Abgeschlossene Einheiten pro Woche',
                style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            Text(
              sortiert.isEmpty
                  ? 'Noch keine abgeschlossenen Einheiten im gewählten Bereich.'
                  : '${sortiert.length} ${sortiert.length == 1 ? 'Trainingswoche' : 'Trainingswochen'} im Bereich.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            if (sortiert.isNotEmpty) ...[
              const SizedBox(height: 16),
              SizedBox(
                height: 160,
                child: BarChart(
                  BarChartData(
                    titlesData: const FlTitlesData(show: false),
                    gridData: const FlGridData(show: false),
                    borderData: FlBorderData(show: false),
                    barGroups: [
                      for (var i = 0; i < sortiert.length; i++)
                        BarChartGroupData(
                          x: i,
                          barRods: [
                            BarChartRodData(
                              toY: sortiert[i].value.toDouble(),
                              width: 14,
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
