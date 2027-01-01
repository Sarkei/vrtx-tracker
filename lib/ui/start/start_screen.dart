import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:clock/clock.dart';

import '../../core/calc.dart';
import '../../core/calorie_budget.dart';
import '../../core/profil.dart';
import '../../core/util.dart';
import '../../data/api.dart';
import '../../data/db.dart';
import '../../l10n/app_localizations.dart';
import '../../state/app_state.dart';
import '../../state/dienste.dart';
import '../../state/settings.dart';
import '../common.dart';
import '../common/daten_frische.dart';
import '../einstellungen/einstellungen_action.dart';
import '../gesundheit/garmin_detail.dart';
import '../gesundheit/readiness_screen.dart';
import '../widgets/garmin_verbrauch_info.dart';
import 'momentum_karte.dart';
import '../shell.dart';

/// Persönliche Kommandozentrale. Lokale Inhalte stehen immer vorn, Garmin ist
/// ein optionaler, eigener Datenbereich und kein fehlerhafter App-Zustand.
class StartScreen extends ConsumerWidget {
  const StartScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final e = ref.watch(einstellungenProvider);
    final gesundheit = ref.watch(gesundheitHeuteProvider);
    final tag = gesundheit.valueOrNull;
    final heute = clock.now();
    final datum = ymd(heute);
    final plaene = ref.watch(plaeneProvider);
    final tagebuch = ref.watch(tagebuchProvider(datum));
    final koerper = ref.watch(koerperProvider);
    final cardio = ref.watch(cardioVerlaufProvider);
    final eintraege = tagebuch.valueOrNull ?? const <DiaryEntry>[];
    final gegessen = eintraege.fold<double>(0, (summe, e) => summe + e.kcal);
    final eiweiss = eintraege.fold<double>(
      0,
      (summe, e) => summe + (e.eiweiss ?? 0),
    );
    final kohlenhydrate = eintraege.fold<double>(
      0,
      (summe, e) => summe + (e.kohlenhydrate ?? 0),
    );
    final fett = eintraege.fold<double>(0, (summe, e) => summe + (e.fett ?? 0));
    final kalorienModell = calculateCalorieBudgetFromTarget(
      profilZielKcal: e.kalorienZiel.toDouble(),
      trainingsZiel: e.ziel,
      nutzerOffset: e.kalorienOffset,
      istGesamtverbrauchKcal: tag?.kcalGesamt?.toDouble(),
      istAktivverbrauchKcal: tag?.kcalAktiv?.toDouble(),
      istRuheverbrauchKcal: tag?.kcalRuhe?.toDouble(),
      gegessenKcal: gegessen,
      datenStand: tag?.aktualisiert,
      jetzt: heute,
    );
    final l10n = AppLocalizations.of(context);
    final name = e.displayName.isEmpty ? l10n.grussOhneName : e.displayName;

    final trainingHeute = plaene.maybeWhen(
      data: (liste) => [
        for (final p in liste)
          for (final t in p.tage)
            if (t.weekday == heute.weekday) (p.plan, t),
      ],
      orElse: () => <(WorkoutPlan, PlanDay)>[],
    );
    final stunde = heute.hour;
    final gruss = stunde < 11
        ? l10n.grussMorgen
        : stunde < 18
        ? l10n.grussTag
        : l10n.grussAbend;

    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () => _garminSyncQuiet(ref),
          child: VrtxPage(
            children: [
              VrtxSeitenKopf(
                titel: '$gruss, $name.',
                beschreibung:
                    '${wochentage[heute.weekday - 1]}, ${heute.day}.${heute.month}.  |  Dein Ziel: ${zielNamen[e.ziel] ?? 'Allgemein fitter werden'}',
                aktion: const EinstellungenAction(),
              ),
              _TrainingKarte(
                training: trainingHeute,
                onPressed: () => ref.read(appTabProvider.notifier).state = 1,
              ),
              const SizedBox(height: 16),
              const ReadinessZusammenfassung(),
              const SizedBox(height: 16),
              _KalorienKarte(
                gegessen: gegessen,
                modell: kalorienModell,
                jetzt: heute,
                garminTag: tag,
                eiweiss: eiweiss,
                kohlenhydrate: kohlenhydrate,
                fett: fett,
                mahlzeiten: eintraege.length,
                onPressed: () => ref.read(appTabProvider.notifier).state = 2,
              ),
              const SizedBox(height: 16),
              _KoerperKarte(
                gewicht: koerper.valueOrNull?.gewichtKg,
                wasser: koerper.valueOrNull?.wasserMl,
                onOpen: () => ref.read(appTabProvider.notifier).state = 3,
                onWasser: () =>
                    _wasserHinzufuegen(ref, koerper.valueOrNull?.wasserMl ?? 0),
              ),
              const SizedBox(height: 16),
              const MomentumKarte(),
              if (cardio.valueOrNull?.isNotEmpty == true) ...[
                VrtxAbschnitt(l10n.startLetzteAktivitaet),
                _LetzteAktivitaet(
                  aktivitaet: cardio.valueOrNull!.first,
                  onPressed: () => ref.read(appTabProvider.notifier).state = 1,
                ),
              ],
              if (e.garminVerbunden || tag != null) ...[
                VrtxAbschnitt(
                  'Garmin Tagesdaten',
                  beschreibung: !e.garminVerbunden
                      ? 'Gespeicherte Garmin-Daten. Die Verbindung ist derzeit getrennt.'
                      : e.garminEmail.isEmpty
                      ? 'Daten aus deinem verbundenen Garmin-Konto.'
                      : 'Daten aus ${e.garminEmail}.',
                  trailing: TextButton.icon(
                    onPressed: () => _garminSync(context, ref),
                    icon: const Icon(Icons.sync),
                    label: const Text('Aktualisieren'),
                  ),
                ),
                if (tag == null)
                  VrtxLeerZustand(
                    icon: Icons.watch_outlined,
                    titel: 'Noch keine Garmin-Daten auf diesem Gerät',
                    text: 'Die lokalen Funktionen sind bereits nutzbar. Synchronisiere dein Konto, um Schritte, Schlaf und Gesundheitswerte zu laden.',
                    aktionsText: 'Jetzt synchronisieren',
                    onPressed: () => _garminSync(context, ref),
                  )
                else ...[
                  LayoutBuilder(
                    builder: (context, constraints) => GridView.count(
                      crossAxisCount: constraints.maxWidth < 560 ? 2 : 3,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      mainAxisSpacing: 12,
                      crossAxisSpacing: 12,
                      childAspectRatio: constraints.maxWidth < 560
                          ? 1.35
                          : 1.15,
                      children: [
                        VrtxKennzahl(
                          icon: Icons.directions_walk,
                          label: 'Schritte',
                          wert: _zahl(tag.schritte),
                          onTap: () => garminMesswertOeffnen(
                            context,
                            GarminMessart.schritte,
                          ),
                        ),
                        VrtxKennzahl(
                          key: const Key('dashboard_garmin_kalorien'),
                          icon: Icons.local_fire_department_outlined,
                          label: 'Gesamtverbrauch',
                          wert: tag.kcalGesamt == null
                              ? '-'
                              : '${ganzzahlText(tag.kcalGesamt!)} kcal',
                          onTap: () => garminMesswertOeffnen(
                            context,
                            GarminMessart.kalorienGesamt,
                          ),
                        ),
                        VrtxKennzahl(
                          icon: Icons.bedtime_outlined,
                          label: 'Schlaf-Score',
                          wert: _zahl(tag.schlafScore),
                          onTap: () => garminMesswertOeffnen(
                            context,
                            GarminMessart.schlafScore,
                          ),
                        ),
                        VrtxKennzahl(
                          icon: Icons.battery_charging_full_outlined,
                          label: 'Body Battery',
                          wert: tag.bbMax == null
                              ? '-'
                              : '${ganzzahlText(tag.bbMax!)} %',
                          onTap: () => garminMesswertOeffnen(
                            context,
                            GarminMessart.bodyBattery,
                          ),
                        ),
                        VrtxKennzahl(
                          icon: Icons.bedtime,
                          label: 'Schlaf',
                          wert: tag.schlafDauerS == null
                              ? '-'
                              : '${dezimalText(tag.schlafDauerS! / 3600, 1)} h',
                          onTap: () => garminMesswertOeffnen(
                            context,
                            GarminMessart.schlaf,
                          ),
                        ),
                        VrtxKennzahl(
                          icon: Icons.favorite_border,
                          label: 'Ruhepuls',
                          wert: tag.hfRuhe == null
                              ? '-'
                              : '${ganzzahlText(tag.hfRuhe!)} bpm',
                          onTap: () => garminMesswertOeffnen(
                            context,
                            GarminMessart.ruhepuls,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Icon(
                        Icons.sync,
                        size: 14,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Live-Sync mit Garmin: Server-Takt alle 10 Minuten, App-Takt alle 5 Minuten im Vordergrund. Ziehe diese Seite nach unten zum sofortigen Abruf.',
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant,
                              ),
                        ),
                      ),
                    ],
                  ),
                  if (_hatTagesform(tag)) ...[
                    const SizedBox(height: 12),
                    _TagesformKarte(tag: tag),
                  ],
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }

  static Future<void> _garminSyncQuiet(WidgetRef ref) async {
    try {
      await garminSynchronisieren(ref);
    } catch (_) {
      // Pull-to-Refresh schluckt technische Fehler; der naechste Takt
      // oder ein manueller Abruf meldet sie sichtbar.
    }
  }

  static String _zahl(Object? wert) => switch (wert) {
    null => '-',
    num zahl => ganzzahlText(zahl),
    _ => '$wert',
  };

  static bool _hatTagesform(HealthDay tag) =>
      tag.schlafScore != null ||
      tag.bbMax != null ||
      tag.stressAvg != null ||
      tag.schritte != null;

  static Future<void> _wasserHinzufuegen(WidgetRef ref, int bisher) async {
    final db = ref.read(dbProvider);
    await db.koerperSpeichern(
      KoerperLogsCompanion(
        tagYmd: Value(ymd(clock.now())),
        wasserMl: Value(bisher + 250),
        updatedAt: Value(clock.now()),
      ),
    );
  }

  static Future<void> _garminSync(BuildContext context, WidgetRef ref) async {
    try {
      final ergebnis = await garminSynchronisieren(ref);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            ergebnis?.kurzmeldung ?? 'Garmin ist nicht verbunden oder der Server ist nicht konfiguriert.',
          ),
        ),
      );
    } catch (fehler) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            fehler is ApiException ? fehler.meldung : 'Garmin ist derzeit nicht erreichbar. Deine lokalen Daten bleiben verfügbar.',
          ),
        ),
      );
    }
  }
}

class _TrainingKarte extends StatelessWidget {
  final List<(WorkoutPlan, PlanDay)> training;
  final VoidCallback onPressed;

  const _TrainingKarte({required this.training, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    final hatTraining = training.isNotEmpty;
    final plan = hatTraining ? training.first.$1 : null;
    final tag = hatTraining ? training.first.$2 : null;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.primaryContainer,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                hatTraining
                    ? Icons.fitness_center
                    : Icons.event_available_outlined,
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    hatTraining
                        ? plan!.name
                        : 'Heute ist kein Training geplant',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    hatTraining ? tag?.label ?? 'Geplante Trainingseinheit' : 'Nutze den Tag für eine eigene Einheit oder plane deine Woche.',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filledTonal(
              tooltip: hatTraining ? 'Training öffnen' : 'Training planen',
              onPressed: onPressed,
              icon: const Icon(Icons.arrow_forward),
            ),
          ],
        ),
      ),
    );
  }
}

class _KalorienKarte extends StatelessWidget {
  final double gegessen;
  final CalorieBudgetResult modell;
  final DateTime jetzt;
  final HealthDay? garminTag;
  final double eiweiss;
  final double kohlenhydrate;
  final double fett;
  final int mahlzeiten;
  final VoidCallback onPressed;

  const _KalorienKarte({
    required this.gegessen,
    required this.modell,
    required this.jetzt,
    required this.garminTag,
    required this.eiweiss,
    required this.kohlenhydrate,
    required this.fett,
    required this.mahlzeiten,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final rest = modell.restKcal;
    final ziel = modell.zielBudgetKcal;
    final gesamt = garminTag?.kcalGesamt;
    final scheme = Theme.of(context).colorScheme;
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
                      Text(
                        'Kalorien heute',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        mahlzeiten == 0
                            ? 'Noch keine Mahlzeit erfasst'
                            : '$mahlzeiten ${mahlzeiten == 1 ? 'Eintrag' : 'Einträge'} im Tagebuch',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Column(
                  key: const Key('dashboard_garmin_gesamt_oben'),
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      gesamt == null
                          ? 'Keine Angabe'
                          : '${ganzzahlText(gesamt)} kcal',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: scheme.primary,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    Text(
                      gesamt == null ? 'Garmin-Wert fehlt' : 'Garmin gesamt',
                      style: Theme.of(context).textTheme.bodySmall
                          ?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 16),
            GarminVerbrauchInfo(
              key: const Key('tageskalorien_garmin_info'),
              tag: garminTag,
              kompakt: true,
            ),
            const SizedBox(height: 16),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: modell.fortschritt,
                minHeight: 10,
                backgroundColor: scheme.surfaceContainerHighest,
                color: rest >= 0 ? scheme.primary : scheme.error,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '${gegessen.round()} von ${ziel.round()} kcal erfasst  |  ${rest.abs().round()} kcal ${rest >= 0 ? 'übrig' : 'über dem Ziel'}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
            Text(
              'Zielbudget ${modell.zielBudgetKcal.round()} kcal: Basis ${modell.basisBudgetKcal.round()} kcal, Offset ${modell.zielOffsetKcal >= 0 ? '+' : ''}${modell.zielOffsetKcal} kcal. ${modell.quelle}.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
            DatenFrische(
              datenStand: modell.datenStand,
              jetzt: jetzt,
              quelle: modell.quelle,
              fehlendText: 'Kein Garmin-Tageswert vorhanden',
            ),
            if (mahlzeiten > 0) ...[
              const SizedBox(height: 16),
              Text(
                'Protein ${eiweiss.round()} g  |  Kohlenhydrate ${kohlenhydrate.round()} g  |  Fett ${fett.round()} g',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ],
            const SizedBox(height: 16),
            Align(
              alignment: Alignment.centerLeft,
              child: FilledButton.icon(
                onPressed: onPressed,
                icon: const Icon(Icons.add),
                label: const Text('Mahlzeit erfassen'),
              ),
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
  final VoidCallback onOpen;
  final VoidCallback onWasser;

  const _KoerperKarte({
    required this.gewicht,
    required this.wasser,
    required this.onOpen,
    required this.onWasser,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Körper und Wasser',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _LokalerWert(
                    icon: Icons.monitor_weight_outlined,
                    label: 'Gewicht',
                    wert: gewicht == null
                        ? 'Noch nicht erfasst'
                        : '${gewicht!.toStringAsFixed(1)} kg',
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: _LokalerWert(
                    icon: Icons.water_drop_outlined,
                    label: 'Wasser',
                    wert: wasser == null ? 'Noch nicht erfasst' : '$wasser ml',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  onPressed: onWasser,
                  icon: const Icon(Icons.add),
                  label: const Text('250 ml Wasser'),
                ),
                OutlinedButton.icon(
                  onPressed: onOpen,
                  icon: const Icon(Icons.edit_outlined),
                  label: const Text('Werte erfassen'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _LokalerWert extends StatelessWidget {
  final IconData icon;
  final String label;
  final String wert;

  const _LokalerWert({
    required this.icon,
    required this.label,
    required this.wert,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, color: Theme.of(context).colorScheme.primary, size: 22),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: Theme.of(context).textTheme.bodySmall),
              Text(wert, style: Theme.of(context).textTheme.titleMedium),
            ],
          ),
        ),
      ],
    );
  }
}

class _LetzteAktivitaet extends StatelessWidget {
  final CardioActivity aktivitaet;
  final VoidCallback onPressed;

  const _LetzteAktivitaet({required this.aktivitaet, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    final minuten = (aktivitaet.dauerS / 60).round();
    final distanz = aktivitaet.distanzM >= 1000
        ? '${(aktivitaet.distanzM / 1000).toStringAsFixed(2)} km'
        : '${aktivitaet.distanzM.round()} m';
    return Card(
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        leading: const Icon(Icons.directions_run_outlined),
        title: Text(aktivitaet.typ),
        subtitle: Text('$minuten min  |  $distanz'),
        trailing: IconButton(
          tooltip: 'Cardio öffnen',
          onPressed: onPressed,
          icon: const Icon(Icons.arrow_forward),
        ),
        onTap: onPressed,
      ),
    );
  }
}

class _TagesformKarte extends StatelessWidget {
  final HealthDay tag;

  const _TagesformKarte({required this.tag});

  @override
  Widget build(BuildContext context) {
    final form = tagesform(
      schlafScore: tag.schlafScore,
      bodyBattery: tag.bbMax,
      stressAvg: tag.stressAvg,
      schritte: tag.schritte,
    );
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Tagesform',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Kombiniert Schlaf, Body Battery, Stress und Schritte. Sie ersetzt keine medizinische Beurteilung.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 16),
            Text(
              form == null ? 'Keine Daten' : form.round().toString() + ' / 100',
              style: Theme.of(context).textTheme.headlineMedium
                  ?.copyWith(color: Theme.of(context).colorScheme.primary),
            ),
          ],
        ),
      ),
    );
  }
}
