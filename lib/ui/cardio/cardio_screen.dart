import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/calc.dart';
import '../../core/util.dart';
import '../../data/db.dart';
import '../../state/app_state.dart';
import '../../state/settings.dart';
import '../common.dart';
import '../einstellungen/einstellungen_action.dart';
import 'tracking_screen.dart';

/// Cardio-Bereich: Einheit starten (Laufen, Radfahren, Wandern, Sonstiges)
/// und Verlauf der aufgezeichneten Aktivitäten mit Detailansicht.

IconData _iconFuer(String typ) {
  switch (typ) {
    case 'laufen':
      return Icons.directions_run;
    case 'radfahren':
      return Icons.directions_bike;
    case 'wandern':
      return Icons.hiking;
    default:
      return Icons.more_horiz;
  }
}

class CardioScreen extends ConsumerWidget {
  const CardioScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final verlauf = ref.watch(cardioVerlaufProvider);
    final konto = ref.watch(einstellungenProvider).authModus.istKonto;
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      body: SafeArea(
        child: VrtxPage(
          maxBreite: 900,
          children: [
            const VrtxSeitenKopf(
              titel: 'Cardio',
              beschreibung: 'Starte Laufen, Radfahren oder Wandern. GPS und Verlauf funktionieren ohne Garmin und ohne Konto.',
              aktion: EinstellungenAction(),
            ),
            const VrtxAbschnitt(
              'Neue Einheit',
              beschreibung: 'Wähle eine Aktivität. Die Aufzeichnung läuft auf diesem Gerät.',
            ),
            LayoutBuilder(
              builder: (context, box) {
                final zweiSpalten = box.maxWidth >= 560;
                final kacheln = [
                  for (final typ in cardioTypen) _AktivitaetsKachel(typ: typ),
                ];
                return Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: zweiSpalten
                        ? GridView.count(
                            crossAxisCount: 2,
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            mainAxisSpacing: 8,
                            crossAxisSpacing: 8,
                            childAspectRatio: 2.6,
                            children: kacheln,
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              for (final kachel in kacheln)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 8),
                                  child: kachel,
                                ),
                            ],
                          ),
                  ),
                );
              },
            ),
            const SizedBox(height: 16),
            const VrtxAbschnitt(
              'Verlauf',
              beschreibung:
                  'Deine aufgezeichneten Einheiten und ihre Speicherposition.',
            ),
            verlauf.when(
              data: (liste) => Column(
                children: [
                  if (liste.isEmpty)
                    const VrtxLeerZustand(
                      icon: Icons.directions_run_outlined,
                      titel: 'Noch keine Cardio-Einheit',
                      text: 'Starte oben eine Aufzeichnung. Nach dem Speichern erscheinen Datum, Distanz, Dauer und Pace hier.',
                    ),
                  for (final a in liste) ...[
                    Card(
                      child: ListTile(
                        leading: Icon(_iconFuer(a.typ), color: scheme.primary),
                        title: Text(
                          '${cardioTypNamen[a.typ] ?? a.typ} · ${distanzText(a.distanzM)}',
                        ),
                        subtitle: Text(
                          '${a.startedAt.day}.${a.startedAt.month}.${a.startedAt.year} · ${dauerText(a.dauerS)}'
                          '${a.kcal != null ? ' · ${a.kcal} kcal' : ''}',
                        ),
                        trailing: Tooltip(
                          message: a.synced
                              ? 'Mit dem VRTX-Konto synchronisiert'
                              : konto
                              ? 'Synchronisation ausstehend'
                              : 'Nur auf diesem Gerät gespeichert',
                          child: Icon(
                            a.synced
                                ? Icons.cloud_done_outlined
                                : konto
                                ? Icons.cloud_upload_outlined
                                : Icons.phone_iphone_outlined,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                        ),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(builder: (_) => _DetailScreen(a)),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                ],
              ),
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => const VrtxStatusBand(
                art: VrtxStatusArt.fehler,
                text: 'Der Cardio-Verlauf konnte nicht geladen werden. Bitte öffne den Bereich erneut.',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DetailScreen extends ConsumerWidget {
  final CardioActivity aktivitaet;

  const _DetailScreen(this.aktivitaet);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dauer = aktivitaet.dauerS;
    final distanz = aktivitaet.distanzM;
    final sekKm = paceSekProKm(dauerSek: dauer, distanzM: distanz);
    final konto = ref.watch(einstellungenProvider).authModus.istKonto;

    return Scaffold(
      key: const Key('cardio_detail_page'),
      appBar: AppBar(
        title: Text(cardioTypNamen[aktivitaet.typ] ?? aktivitaet.typ),
      ),
      body: SafeArea(
        child: VrtxPage(
          maxBreite: 720,
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Wrap(
                  alignment: WrapAlignment.spaceEvenly,
                  runSpacing: 20,
                  children: [
                    SizedBox(
                      width: 140,
                      child: _Wert('Zeit', dauerText(dauer)),
                    ),
                    SizedBox(
                      width: 140,
                      child: _Wert('Distanz', distanzText(distanz)),
                    ),
                    SizedBox(width: 140, child: _Wert('Pace', paceText(sekKm))),
                    SizedBox(
                      width: 140,
                      child: _Wert(
                        'kcal',
                        aktivitaet.kcal != null ? '${aktivitaet.kcal}' : '-',
                      ),
                    ),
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
                  '${aktivitaet.startedAt.hour.toString().padLeft(2, '0')}:${aktivitaet.startedAt.minute.toString().padLeft(2, '0')} Uhr',
                ),
                trailing: Tooltip(
                  message: aktivitaet.synced
                      ? 'Mit dem VRTX-Konto synchronisiert'
                      : konto
                      ? 'Synchronisation ausstehend'
                      : 'Nur auf diesem Gerät gespeichert',
                  child: Icon(
                    aktivitaet.synced
                        ? Icons.cloud_done_outlined
                        : konto
                        ? Icons.cloud_upload_outlined
                        : Icons.phone_iphone_outlined,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
              ),
            ),
          ],
        ),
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
        Text(
          wert,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleLarge
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
        Text(titel, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}

class _AktivitaetsKachel extends StatelessWidget {
  final String typ;

  const _AktivitaetsKachel({required this.typ});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => Navigator.of(context)
          .push(MaterialPageRoute(builder: (_) => TrackingScreen(typ: typ))),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: scheme.primaryContainer,
                shape: BoxShape.circle,
              ),
              child: Icon(_iconFuer(typ), color: scheme.primary),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    cardioTypNamen[typ] ?? typ,
                    style: Theme.of(context).textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w600),
                  ),
                  Text(
                    'GPS-Aufzeichnung starten',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right, color: scheme.onSurfaceVariant),
          ],
        ),
      ),
    );
  }
}
