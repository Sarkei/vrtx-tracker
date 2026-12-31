import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/util.dart';
import '../../data/garmin.dart';
import '../../state/garmin.dart';
import '../../state/settings.dart';
import '../common.dart';
import '../common/daten_frische.dart';

String _datumZeit(String? roh, {bool nurDatum = false}) {
  if (roh == null || roh.isEmpty) return '-';
  final datum = DateTime.tryParse(roh);
  if (datum == null) return roh;
  final lokal = datum.toLocal();
  final tag =
      '${lokal.day.toString().padLeft(2, '0')}.'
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
          text: 'Der Garmin-Status konnte nicht geladen werden. Gespeicherte Werte bleiben verfügbar.',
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

    final berichte =
        letzterSync?.berichte ??
        status?.bericht ??
        const <GarminEndpunktBericht>[];
    final fehlerhafte = berichte.where((bericht) => !bericht.ok).toList();
    final hatStoerung =
        fehlerhafte.isNotEmpty ||
        (letzterSync == null && status?.syncFehler != null);
    final scheme = Theme.of(context).colorScheme;
    final untertitel = <String>[
      if (status?.letzterSync != null)
        'Letzter Sync: ${_datumZeit(status!.letzterSync)}',
      if (status?.datenBis != null)
        'Daten bis ${_datumZeit(status!.datenBis, nurDatum: true)}',
      if (fehlerhafte.isNotEmpty)
        '${fehlerhafte.length} ${fehlerhafte.length == 1 ? 'Endpunktstörung' : 'Endpunktstörungen'}',
      if (fehlerhafte.isEmpty &&
          letzterSync == null &&
          status?.syncFehler != null)
        status!.syncFehler!,
    ];
    return Card(
      key: const Key('garmin_status_panel'),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        leading: Icon(
          hatStoerung
              ? Icons.warning_amber_outlined
              : Icons.check_circle_outline,
          color: hatStoerung ? scheme.error : scheme.primary,
        ),
        title: const Text('Garmin-Status'),
        subtitle: Text(
          untertitel.isEmpty
              ? 'Verbindungsdetails und Sync-Bericht antippen'
              : '${untertitel.join(', ')}. Details antippen.',
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => vrtxDetailsAnzeigen(
          context,
          titel: 'Garmin-Status',
          untertitel: 'Verbindungsstand und gespeicherte Sync-Berichte. Störungen ersetzen keine vorhandenen Gesundheitswerte.',
          eintraege: [
            if (status?.letzterSync != null)
              VrtxDetailEintrag(
                'Letzter Sync',
                _datumZeit(status!.letzterSync),
              ),
            if (status?.letzterErfolg != null)
              VrtxDetailEintrag(
                'Letzter vollständiger Erfolg',
                _datumZeit(status!.letzterErfolg),
              ),
            if (status?.datenBis != null)
              VrtxDetailEintrag(
                'Datenbestand bis',
                _datumZeit(status!.datenBis, nurDatum: true),
              ),
            if (status?.letzteAktualisierung != null)
              VrtxDetailEintrag(
                'Tagesdaten aktualisiert',
                _datumZeit(status!.letzteAktualisierung),
              ),
            if (letzterSync == null && status?.syncFehler != null)
              VrtxDetailEintrag('Sync-Hinweis', status!.syncFehler!),
            VrtxDetailEintrag(
              'Berichte im aktuellen Stand',
              '${berichte.length}',
            ),
            for (final bericht in fehlerhafte)
              VrtxDetailEintrag(
                bericht.nameMitDatum,
                bericht.fehler ?? 'Der Endpunkt war nicht erreichbar.',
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
        '${dezimalText(aktivitaet.distanzM! / 1000, 2)} km',
      ),
    if (aktivitaet.kcal != null)
      GarminDetailWert('Energie', '${ganzzahlText(aktivitaet.kcal!)} kcal'),
    if (aktivitaet.hfAvg != null)
      GarminDetailWert('Ø Herzfrequenz', '${aktivitaet.hfAvg} bpm'),
    if (aktivitaet.hfMax != null)
      GarminDetailWert('Max. Herzfrequenz', '${aktivitaet.hfMax} bpm'),
  ];

  static Future<void> _detailsAnzeigen(
    BuildContext context,
    WidgetRef ref,
    GarminAktivitaet aktivitaet,
  ) async {
    var aktuell = aktivitaet;
    var syncText = 'Kein Synchronisationsstatus verfügbar.';
    try {
      final antwort = await ref
          .read(apiClientProvider)
          .garminAktivitaetDetails(aktivitaet.id);
      final roh = antwort['aktivitaet'];
      if (roh is Map) {
        aktuell = GarminAktivitaet.fromJson(Map<String, dynamic>.from(roh));
      }
      final sync = antwort['sync'];
      if (sync is Map) {
        final letzte = sync['lastSuccess'] ?? sync['lastRun'];
        final zeit = DateTime.tryParse(letzte?.toString() ?? '');
        syncText = zeit == null
            ? 'Kein erfolgreicher Sync-Zeitpunkt gespeichert.'
            : 'Letzter Sync: ${_datum(zeit)}';
        if (sync['fehler'] != null) {
          syncText += '. Hinweis: ${sync['fehler']}';
        }
      }
    } catch (_) {
      syncText = 'Detailstatus nicht erreichbar. Es wird der letzte gespeicherte Listenstand gezeigt.';
    }
    if (!context.mounted) return;
    final werte = [..._basisWerte(aktuell), ...aktuell.detailWerte];
    final stand = DateTime.tryParse(aktuell.aktualisiert ?? '');
    return vrtxDetailsAnzeigen(
      context,
      titel: aktuell.name,
      untertitel:
          '${_datum(aktuell.start)}${aktuell.typLabel.isEmpty ? '' : ', ${aktuell.typLabel}'}',
      eintraege: [
        if (werte.isEmpty)
          const VrtxDetailEintrag(
            'Details',
            'Keine zusätzlichen Details gespeichert.',
          )
        else
          for (final wert in werte) VrtxDetailEintrag(wert.label, wert.wert),
        VrtxDetailEintrag(
          'Datenstand',
          stand == null ? 'Unbekannt' : _datum(stand),
        ),
        VrtxDetailEintrag('Synchronisation', syncText),
        const VrtxDetailEintrag(
          'Live-Werte',
          'Nein. Ausschließlich gespeicherte Garmin-Daten, keine Live-Messung.',
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final einstellungen = ref.watch(einstellungenProvider);
    final api = ref.watch(apiClientProvider);
    if (!einstellungen.authModus.istKonto || !api.bereit) {
      return const SizedBox.shrink();
    }
    final aktivitaetenAsync = ref.watch(garminAktivitaetenProvider);
    final aktivitaeten = aktivitaetenAsync.valueOrNull;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const VrtxAbschnitt(
          'Garmin-Aktivitäten',
          beschreibung: 'Gespeicherte Aktivitäten der letzten 30 Tage. Karte für Details antippen.',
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
            text: 'Aktivitäten konnten nicht geladen werden. Vorhandene Tageswerte bleiben sichtbar.',
            aktionsText: 'Erneut',
            onPressed: () => ref.invalidate(garminAktivitaetenProvider),
          )
        else if (aktivitaeten == null || aktivitaeten.isEmpty)
          const Card(
            child: ListTile(
              leading: Icon(Icons.insights_outlined),
              title: Text('Noch keine Garmin-Aktivitäten'),
              subtitle: Text(
                'Nach einer Synchronisation erscheinen hier die gespeicherten Aktivitäten.',
              ),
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
                  onTap: () => _detailsAnzeigen(context, ref, aktivitaet),
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          '${_datum(aktivitaet.start)}${aktivitaet.typLabel.isEmpty ? '' : ', ${aktivitaet.typLabel}'}',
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
                                  Text(
                                    wert.label,
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodySmall,
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    wert.wert,
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleSmall,
                                  ),
                                ],
                              ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        DatenFrische(
                          datenStand: DateTime.tryParse(
                            aktivitaet.aktualisiert ?? '',
                          ),
                          jetzt: clock.now(),
                          quelle: 'Garmin Connect, gespeicherter Stand',
                          fehlendText:
                              'Kein Sync-Zeitpunkt für diese Aktivität',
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
