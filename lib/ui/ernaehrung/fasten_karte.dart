import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:clock/clock.dart';

import '../../core/fasten.dart';
import '../../core/util.dart';
import '../../state/fasten.dart';
import '../common.dart';

/// Karte „Intervallfasten“ (C8): Fasten mit Zielauswahl (16:8, 18:6,
/// 20:4) starten und stoppen, laufende Anzeige mit Startzeit,
/// vergangener Zeit, Zielzeit und Fortschrittsbalken.
///
/// Der Zustand (Startzeitpunkt + Zielstunden) liegt lokal in den
/// SharedPreferences (siehe state/fasten.dart) und überlebt so einen
/// App-Neustart; der angezeigte Status wird bei jedem Bauen aus
/// Start + Ziel + Jetzt neu abgeleitet (core/fasten.dart). Ein
/// Sekunden-Takt (Muster wie die Uhr im Trainings-Player) baut die
/// Karte neu, solange ein Fasten läuft.
class FastenKarte extends ConsumerStatefulWidget {
  const FastenKarte({super.key});

  @override
  ConsumerState<FastenKarte> createState() => _FastenKarteState();
}

class _FastenKarteState extends ConsumerState<FastenKarte> {
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    unawaited(ref.read(fastenProvider.notifier).laden());
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && ref.read(fastenProvider).laeuft) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  static String _uhrzeit(DateTime zeit) =>
      '${zeit.hour.toString().padLeft(2, '0')}:'
      '${zeit.minute.toString().padLeft(2, '0')}';

  /// Zielzeit als Text, mit Tageshinweis, wenn das Fasten über
  /// Mitternacht hinaus läuft (Regelfall bei Start am Abend).
  static String _zielText(DateTime start, DateTime zielZeit) {
    final tage = DateTime(zielZeit.year, zielZeit.month, zielZeit.day)
        .difference(DateTime(start.year, start.month, start.day))
        .inDays;
    final zusatz = switch (tage) {
      0 => '',
      1 => ' (morgen)',
      _ => ' (+$tage Tage)',
    };
    return '${_uhrzeit(zielZeit)} Uhr$zusatz';
  }

  @override
  Widget build(BuildContext context) {
    final zustand = ref.watch(fastenProvider);
    final status = fastenStatus(zustand, clock.now());
    final ziel = fastenZielFuerStunden(zustand.zielStunden);
    final beschreibung = switch (status.phase) {
      FastenPhase.nichtGestartet =>
        'Fastenfenster wählen und das Fasten starten.',
      FastenPhase.laeuft =>
        'Ziel ${ziel.bezeichnung} · endet ${_zielText(status.start!, status.zielZeit!)}.',
      FastenPhase.abgeschlossen =>
        'Ziel ${ziel.bezeichnung} erreicht · Fasten läuft weiter, bis du es beendest.',
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        VrtxAbschnitt('Intervallfasten', beschreibung: beschreibung),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final z in fastenZiele)
                      ChoiceChip(
                        label: Text(z.bezeichnung),
                        selected: zustand.zielStunden == z.stunden,
                        onSelected: (_) => ref
                            .read(fastenProvider.notifier)
                            .zielSetzen(z.stunden),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                if (status.phase == FastenPhase.nichtGestartet) ...[
                  Text(
                    'Ziel: ${ziel.stunden} Stunden fasten, '
                    '${24 - ziel.stunden} Stunden Essensfenster.',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    icon: const Icon(Icons.timer_outlined),
                    label: const Text('Fasten starten'),
                    onPressed: () =>
                        ref.read(fastenProvider.notifier).starten(),
                  ),
                ] else ...[
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Gestartet: ${_uhrzeit(status.start!)} Uhr',
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ),
                      Expanded(
                        child: Text(
                          'Ziel: ${_zielText(status.start!, status.zielZeit!)}',
                          textAlign: TextAlign.right,
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    dauerText(status.vergangen.inSeconds),
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: status.fortschritt,
                      minHeight: 6,
                      backgroundColor: Theme.of(
                        context,
                      ).colorScheme.surfaceContainerHighest,
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (status.phase == FastenPhase.abgeschlossen)
                    Row(
                      children: [
                        Icon(
                          Icons.check_circle_outline,
                          size: 20,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Ziel erreicht! Du kannst das Fasten jetzt beenden.',
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    )
                  else
                    Text(
                      'Noch ${dauerText(status.verbleibend.inSeconds)} bis zum Ziel.',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.stop_circle_outlined),
                    label: const Text('Fasten beenden'),
                    onPressed: () =>
                        ref.read(fastenProvider.notifier).stoppen(),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}
