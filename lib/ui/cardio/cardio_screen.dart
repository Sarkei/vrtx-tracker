import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/calc.dart';
import '../../core/theme.dart';
import '../../core/util.dart';
import '../../data/db.dart';
import '../../state/app_state.dart';
import 'tracking_screen.dart';

/// Cardio-Bereich: Einheit starten (Laufen, Radfahren, Wandern, Sonstiges)
/// und Verlauf der aufgezeichneten Aktivitäten mit Detailansicht.
class CardioScreen extends ConsumerWidget {
  const CardioScreen({super.key});

  @override
  Widget build(BuildContext context, ref) {
    final verlauf = ref.watch(cardioVerlaufProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Cardio')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Neue Einheit', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final typ in cardioTypen)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: FilledButton.tonalIcon(
                        style: FilledButton.styleFrom(
                          backgroundColor:
                              Theme.of(context).colorScheme.surfaceContainerHighest,
                          minimumSize: const Size.fromHeight(48),
                        ),
                        onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                            builder: (_) => TrackingScreen(typ: typ))),
                        icon: Icon(_iconFuer(typ), color: VrtxFarben.akzent),
                        label: Align(
                          alignment: Alignment.centerLeft,
                          child: Text(cardioTypNamen[typ] ?? typ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          Text('Verlauf', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          verlauf.when(
            data: (liste) => Column(
              children: [
                if (liste.isEmpty)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(20),
                      child: Text('Noch keine Cardio-Einheiten aufgezeichnet.'),
                    ),
                  ),
                for (final a in liste)
                  Card(
                    child: ListTile(
                      leading: Icon(_iconFuer(a.typ), color: VrtxFarben.akzent),
                      title: Text(
                          '${cardioTypNamen[a.typ] ?? a.typ} · ${distanzText(a.distanzM)}'),
                      subtitle: Text(
                          '${a.startedAt.day}.${a.startedAt.month}.${a.startedAt.year} · ${dauerText(a.dauerS)}'
                          '${a.kcal != null ? ' · ${a.kcal} kcal' : ''}'),
                      trailing: a.synced
                          ? const Icon(Icons.cloud_done_outlined,
                              color: VrtxFarben.akzent)
                          : const Icon(Icons.cloud_upload_outlined),
                      onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(builder: (_) => _DetailScreen(a))),
                    ),
                  ),
              ],
            ),
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Text('Fehler: $e'),
          ),
        ],
      ),
    );
  }

  IconData _iconFuer(String typ) {
    switch (typ) {
      case 'laufen':
        return Icons.directions_run;
      case 'radfahren':
        return Icons.directions_bike;
      case 'wandern':
        return Icons.hiking;
      default:
        return Icons.sports_handball;
    }
  }
}

class _DetailScreen extends StatelessWidget {
  final CardioActivity aktivitaet;
  const _DetailScreen(this.aktivitaet);

  @override
  Widget build(BuildContext context) {
    final dauer = aktivitaet.dauerS;
    final distanz = aktivitaet.distanzM;
    final sekKm = paceSekProKm(dauerSek: dauer, distanzM: distanz);
    return Scaffold(
      appBar: AppBar(title: Text(cardioTypNamen[aktivitaet.typ] ?? aktivitaet.typ)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _Wert('Zeit', dauerText(dauer)),
                  _Wert('Distanz', distanzText(distanz)),
                  _Wert('Pace', paceText(sekKm)),
                  _Wert('kcal', aktivitaet.kcal != null ? '${aktivitaet.kcal}' : '-'),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: ListTile(
              title: const Text('Gespeichert am'),
              subtitle: Text(
                  '${aktivitaet.startedAt.day}.${aktivitaet.startedAt.month}.${aktivitaet.startedAt.year}, '
                  '${aktivitaet.startedAt.hour.toString().padLeft(2, '0')}:${aktivitaet.startedAt.minute.toString().padLeft(2, '0')} Uhr'),
              trailing: aktivitaet.synced
                  ? const Icon(Icons.cloud_done_outlined, color: VrtxFarben.akzent)
                  : null,
            ),
          ),
        ],
      ),
    );
  }
}

class _Wert extends StatelessWidget {
  final String titel;
  final String wert;
  const _Wert(this.titel, this.wert);

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(wert,
            style: Theme.of(context)
                .textTheme
                .titleLarge
                ?.copyWith(fontWeight: FontWeight.w700)),
        Text(titel, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}
