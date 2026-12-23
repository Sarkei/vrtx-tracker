import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/calc.dart';
import '../../core/theme.dart';
import '../../core/util.dart';
import '../../services/widget_dienst.dart';
import '../../data/db.dart';
import '../../state/app_state.dart';
import '../../state/settings.dart';

/// Startbildschirm: Kommandozentrale des Tages. Alles Wichtige auf einen
/// Blick, ohne Navigation: Tagesform, Garmin-Kennzahlen, das heutige
/// Trainingsziel, Kalorienstand und Körperdaten.
class StartScreen extends ConsumerWidget {
  const StartScreen({super.key});

  @override
  Widget build(BuildContext context, ref) {
    final gesundheit = ref.watch(gesundheitHeuteProvider);
    final einstellungen = ref.watch(einstellungenProvider);
    final heute = DateTime.now();
    final wochentag = heute.weekday;
    final plaene = ref.watch(plaeneProvider);
    final tagebuch = ref.watch(tagebuchProvider(ymd(heute)));
    final koerper = ref.watch(koerperProvider);

    final gegessen = tagebuch.maybeWhen(
      data: (liste) => liste.fold<double>(0, (s, e) => s + e.kcal),
      orElse: () => 0.0,
    );

    /* Widgets mit den frischen Werten füttern. */
    ref.listen(gesundheitHeuteProvider, (alt, neu) {
      final tag = neu.valueOrNull;
      if (tag != null) {
        WidgetDienst.tagesformAktualisieren(
          schritte: tag.schritte,
          kcalGesamt: tag.kcalGesamt,
          kcalAktiv: tag.kcalAktiv,
          schlafScore: tag.schlafScore,
          bodyBattery: tag.bbMax,
          stressAvg: tag.stressAvg,
        );
      }
    });
    ref.listen(tagebuchProvider(ymd(heute)), (alt, neu) {
      final liste = neu.valueOrNull ?? const <DiaryEntry>[];
      WidgetDienst.kalorienAktualisieren(
        gegessen: liste.fold<double>(0, (s, e) => s + e.kcal),
        ziel: einstellungen.kalorienZiel.toDouble(),
        verbrannt: (gesundheit.valueOrNull?.kcalAktiv ?? 0).toDouble(),
      );
    });

    final heuteTag = plaene.maybeWhen(
      data: (liste) => [
        for (final p in liste)
          for (final t in p.tage)
            if (t.weekday == wochentag) (p.plan, t),
      ],
      orElse: () => <(WorkoutPlan, PlanDay)>[],
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Hallo Tim',
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _TagesformKarte(gesundheit: gesundheit.valueOrNull),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _Kennzahl(
                  icon: Icons.directions_walk,
                  titel: 'Schritte',
                  wert: _zahl(gesundheit.valueOrNull?.schritte),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _Kennzahl(
                  icon: Icons.local_fire_department_outlined,
                  titel: 'kcal verbrannt',
                  wert: gesundheit.valueOrNull?.kcalGesamt != null
                      ? '${gesundheit.valueOrNull?.kcalGesamt}'
                      : '-',
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _Kennzahl(
                  icon: Icons.bedtime_outlined,
                  titel: 'Schlaf-Score',
                  wert: _zahl(gesundheit.valueOrNull?.schlafScore),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _Kennzahl(
                  icon: Icons.battery_charging_full_outlined,
                  titel: 'Body Battery',
                  wert: gesundheit.valueOrNull?.bbMax != null
                      ? '${gesundheit.valueOrNull?.bbMax}%'
                      : '-',
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _KalorienKarte(
            gegessen: gegessen,
            ziel: einstellungen.kalorienZiel.toDouble(),
            verbrannt: (gesundheit.valueOrNull?.kcalAktiv ?? 0).toDouble(),
          ),
          const SizedBox(height: 12),
          _TrainingHeuteKarte(heuteTag: heuteTag),
          const SizedBox(height: 12),
          _KoerperKarte(
            gewicht: koerper.valueOrNull?.gewichtKg,
            wasser: koerper.valueOrNull?.wasserMl,
          ),
        ],
      ),
    );
  }

  String _zahl(Object? v) => v == null ? '-' : '$v';
}

class _TagesformKarte extends StatelessWidget {
  final HealthDay? gesundheit;
  const _TagesformKarte({required this.gesundheit});

  @override
  Widget build(BuildContext context) {
    final form = gesundheit == null
        ? 0.0
        : tagesform(
            schlafScore: gesundheit!.schlafScore,
            bodyBattery: gesundheit!.bbMax,
            stressAvg: gesundheit!.stressAvg,
            schritte: gesundheit!.schritte,
          );
    final farbe = form >= 70 ? VrtxFarben.akzent : Colors.orange;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Tagesform',
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                            color: Theme.of(context).colorScheme.onSurfaceVariant,
                          )),
                  const SizedBox(height: 4),
                  Text(
                    gesundheit == null
                        ? 'Garmin nicht verbunden'
                        : '${form.round()} von 100',
                    style: Theme.of(context)
                        .textTheme
                        .headlineMedium
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  if (gesundheit?.datenBis != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        'Uhr-Daten bis ${gesundheit!.datenBis!.substring(11, 16)} Uhr',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                ],
              ),
            ),
            SizedBox(
              height: 64,
              width: 64,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  CircularProgressIndicator(
                    value: form / 100,
                    strokeWidth: 8,
                    backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
                    valueColor: AlwaysStoppedAnimation(farbe),
                  ),
                  Center(
                    child: Text('${form.round()}',
                        style: const TextStyle(fontWeight: FontWeight.w700)),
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

class _Kennzahl extends StatelessWidget {
  final IconData icon;
  final String titel;
  final String wert;
  const _Kennzahl({required this.icon, required this.titel, required this.wert});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: VrtxFarben.akzent, size: 22),
            const SizedBox(height: 8),
            Text(wert,
                style: Theme.of(context)
                    .textTheme
                    .titleLarge
                    ?.copyWith(fontWeight: FontWeight.w700)),
            Text(titel, style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}

class _KalorienKarte extends StatelessWidget {
  final double gegessen;
  final double ziel;
  final double verbrannt;
  const _KalorienKarte({
    required this.gegessen,
    required this.ziel,
    required this.verbrannt,
  });

  @override
  Widget build(BuildContext context) {
    final budget = ziel + verbrannt - gegessen;
    final anteil = (ziel + verbrannt) > 0
        ? (gegessen / (ziel + verbrannt)).clamp(0.0, 1.0)
        : 0.0;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Kalorien',
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        )),
                Text(
                  budget >= 0 ? '${budget.round()} übrig' : '${(-budget).round()} drüber',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: budget >= 0 ? VrtxFarben.akzent : Colors.orange,
                      ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: anteil,
                minHeight: 10,
                backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
                valueColor: const AlwaysStoppedAnimation(VrtxFarben.akzent),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '${gegessen.round()} gegessen · ${verbrannt.round()} verbrannt · ${ziel.round()} Ziel',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

class _TrainingHeuteKarte extends StatelessWidget {
  final List<(WorkoutPlan, PlanDay)> heuteTag;
  const _TrainingHeuteKarte({required this.heuteTag});

  @override
  Widget build(BuildContext context) {
    if (heuteTag.isEmpty) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(20),
          child: Row(children: [
            Icon(Icons.event_available, color: VrtxFarben.akzent),
            SizedBox(width: 12),
            Expanded(child: Text('Heute ist kein Training geplant. Ruhetag.')),
          ]),
        ),
      );
    }
    final (plan, tag) = heuteTag.first;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${plan.name} · ${wochentage[tag.weekday - 1]}',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    )),
            const SizedBox(height: 4),
            Text(
              tag.label ?? 'Geplante Einheit',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

class _KoerperKarte extends StatelessWidget {
  final double? gewicht;
  final int? wasser;
  const _KoerperKarte({required this.gewicht, required this.wasser});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Gewicht',
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                            color: Theme.of(context).colorScheme.onSurfaceVariant,
                          )),
                  Text(gewicht == null ? '-' : '${gewicht!.toStringAsFixed(1)} kg',
                      style: Theme.of(context)
                          .textTheme
                          .titleLarge
                          ?.copyWith(fontWeight: FontWeight.w700)),
                ],
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Wasser',
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                            color: Theme.of(context).colorScheme.onSurfaceVariant,
                          )),
                  Text(wasser == null ? '-' : '$wasser ml',
                      style: Theme.of(context)
                          .textTheme
                          .titleLarge
                          ?.copyWith(fontWeight: FontWeight.w700)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
