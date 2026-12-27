import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/garmin.dart';
import '../../state/garmin.dart';
import '../../state/settings.dart';
import '../common.dart';

String _datumZeit(String? roh, {bool nurDatum = false}) {
  if (roh == null || roh.isEmpty) return '-';
  final datum = DateTime.tryParse(roh);
  if (datum == null) return roh;
  final lokal = datum.toLocal();
  final tag = '${lokal.day.toString().padLeft(2, '0')}.'
      '${lokal.month.toString().padLeft(2, '0')}.${lokal.year}';
  if (nurDatum || roh.length == 10) return tag;
  return '$tag, ${lokal.hour.toString().padLeft(2, '0')}:'
      '${lokal.minute.toString().padLeft(2, '0')}';
}

class GarminStatusPanel extends ConsumerWidget {
  const GarminStatusPanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final einstellungen = ref.watch(einstellungenProvider);
    if (!einstellungen.garminVerbunden) return const SizedBox.shrink();
    final statusAsync = ref.watch(garminStatusProvider);
    final status = statusAsync.valueOrNull;
    final letzterSync = ref.watch(garminLetzterSyncProvider);

    if (status == null && letzterSync == null) {
      if (statusAsync.hasError) {
        return const VrtxStatusBand(
          art: VrtxStatusArt.info,
          text:
              'Der Garmin-Status konnte nicht geladen werden. Gespeicherte Werte bleiben verfügbar.',
        );
      }
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Column(
            children: [
              LinearProgressIndicator(),
              SizedBox(height: 12),
              Text('Garmin-Status wird geladen.'),
            ],
          ),
        ),
      );
    }

    final berichte = letzterSync?.berichte ??
        status?.bericht ??
        const <GarminEndpunktBericht>[];
    final fehlerhafte = berichte.where((bericht) => !bericht.ok).toList();
    final hatStoerung = fehlerhafte.isNotEmpty ||
        (letzterSync == null && status?.syncFehler != null);
    return Card(
      key: const Key('garmin_status_panel'),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(
                  hatStoerung
                      ? Icons.warning_amber_outlined
                      : Icons.check_circle_outline,
                  color: hatStoerung
                      ? Theme.of(context).colorScheme.error
                      : Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Garmin Synchronisation',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
              ],
            ),
            if (status != null) ...[
              const SizedBox(height: 12),
              Text('Letzter Sync: ${_datumZeit(status.letzterSync)}'),
              if (status.letzterErfolg != null)
                Text(
                    'Letzter vollständiger Erfolg: ${_datumZeit(status.letzterErfolg)}'),
              if (status.datenBis != null)
                Text(
                    'Datenbestand bis: ${_datumZeit(status.datenBis, nurDatum: true)}'),
            ],
            if (fehlerhafte.isNotEmpty)
              Theme(
                data: Theme.of(context)
                    .copyWith(dividerColor: Colors.transparent),
                child: ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  childrenPadding: EdgeInsets.zero,
                  title: Text(
                      '${fehlerhafte.length} ${fehlerhafte.length == 1 ? 'Endpunktstörung' : 'Endpunktstörungen'} anzeigen'),
                  children: [
                    for (final bericht in fehlerhafte.take(12))
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        leading: const Icon(Icons.error_outline, size: 20),
                        title: Text(bericht.nameMitDatum),
                        subtitle: Text(bericht.fehler ??
                            'Der Endpunkt war nicht erreichbar.'),
                      ),
                    if (fehlerhafte.length > 12)
                      Text(
                          '${fehlerhafte.length - 12} weitere Störungen im Serverbericht.'),
                  ],
                ),
              )
            else if (letzterSync == null && status?.syncFehler != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(status!.syncFehler!),
              ),
          ],
        ),
      ),
    );
  }
}

class GarminAktivitaetenPanel extends ConsumerWidget {
  const GarminAktivitaetenPanel({super.key});

  static String _datum(DateTime? datum) {
    if (datum == null) return 'Datum unbekannt';
    final lokal = datum.toLocal();
    return '${lokal.day.toString().padLeft(2, '0')}.'
        '${lokal.month.toString().padLeft(2, '0')}.${lokal.year}, '
        '${lokal.hour.toString().padLeft(2, '0')}:'
        '${lokal.minute.toString().padLeft(2, '0')}';
  }

  static List<GarminDetailWert> _basisWerte(GarminAktivitaet aktivitaet) => [
        if (aktivitaet.dauerS != null)
          GarminDetailWert('Dauer', garminDauer(aktivitaet.dauerS!)),
        if (aktivitaet.distanzM != null)
          GarminDetailWert(
            'Distanz',
            '${(aktivitaet.distanzM! / 1000).toStringAsFixed(2)} km',
          ),
        if (aktivitaet.kcal != null)
          GarminDetailWert('Energie', '${aktivitaet.kcal} kcal'),
        if (aktivitaet.hfAvg != null)
          GarminDetailWert('Ø Herzfrequenz', '${aktivitaet.hfAvg} bpm'),
        if (aktivitaet.hfMax != null)
          GarminDetailWert('Max. Herzfrequenz', '${aktivitaet.hfMax} bpm'),
      ];

  static Future<void> _detailsAnzeigen(
    BuildContext context,
    GarminAktivitaet aktivitaet,
  ) {
    final werte = [..._basisWerte(aktivitaet), ...aktivitaet.detailWerte];
    return showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(aktivitaet.name),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                    '${_datum(aktivitaet.start)}${aktivitaet.typLabel.isEmpty ? '' : ' · ${aktivitaet.typLabel}'}'),
                const SizedBox(height: 16),
                if (werte.isEmpty)
                  const Text(
                      'Für diese Aktivität sind keine zusätzlichen Details gespeichert.')
                else
                  for (final wert in werte)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(child: Text(wert.label)),
                          const SizedBox(width: 16),
                          Flexible(
                              child:
                                  Text(wert.wert, textAlign: TextAlign.right)),
                        ],
                      ),
                    ),
              ],
            ),
          ),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Schließen'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final einstellungen = ref.watch(einstellungenProvider);
    if (!einstellungen.garminVerbunden) return const SizedBox.shrink();
    final aktivitaetenAsync = ref.watch(garminAktivitaetenProvider);
    final aktivitaeten = aktivitaetenAsync.valueOrNull;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const VrtxAbschnitt(
          'Garmin Aktivitäten',
          beschreibung:
              'Gespeicherte Aktivitäten der letzten 30 Tage mit Herzfrequenz und verfügbaren Details.',
        ),
        if (aktivitaetenAsync.isLoading)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(20),
              child: LinearProgressIndicator(),
            ),
          )
        else if (aktivitaetenAsync.hasError)
          VrtxStatusBand(
            art: VrtxStatusArt.info,
            text:
                'Aktivitäten konnten nicht geladen werden. Vorhandene Tageswerte bleiben sichtbar.',
            aktionsText: 'Erneut',
            onPressed: () => ref.invalidate(garminAktivitaetenProvider),
          )
        else if (aktivitaeten == null || aktivitaeten.isEmpty)
          const Card(
            child: ListTile(
              leading: Icon(Icons.insights_outlined),
              title: Text('Noch keine Garmin-Aktivitäten'),
              subtitle: Text(
                  'Nach einer Synchronisation erscheinen hier deine gespeicherten Aktivitäten.'),
            ),
          )
        else
          for (final aktivitaet in aktivitaeten)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Card(
                key: Key('garmin_aktivitaet_${aktivitaet.id}'),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => _detailsAnzeigen(context, aktivitaet),
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          '${_datum(aktivitaet.start)}${aktivitaet.typLabel.isEmpty ? '' : ' · ${aktivitaet.typLabel}'}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                aktivitaet.name,
                                style: Theme.of(context).textTheme.titleLarge,
                              ),
                            ),
                            const Icon(Icons.chevron_right),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Wrap(
                          spacing: 20,
                          runSpacing: 12,
                          children: [
                            for (final wert in _basisWerte(aktivitaet))
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(wert.label,
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall),
                                  const SizedBox(height: 2),
                                  Text(wert.wert,
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleSmall),
                                ],
                              ),
                          ],
                        ),
                        if (aktivitaet.detailWerte.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          Text(
                            '${aktivitaet.detailWerte.length} zusätzliche Detailwerte',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
      ],
    );
  }
}
