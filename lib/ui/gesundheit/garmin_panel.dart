import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/util.dart';
import '../../data/garmin.dart';
import '../../l10n/app_localizations.dart';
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
    final l10n = AppLocalizations.of(context);

    if (status == null && letzterSync == null) {
      if (statusAsync.hasError) {
        return VrtxStatusBand(
          art: VrtxStatusArt.info,
          text: l10n.garminStatusLadenFehler,
        );
      }
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              const LinearProgressIndicator(),
              const SizedBox(height: 12),
              Text(l10n.garminStatusWirdGeladen),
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
        l10n.garminLetzterSyncWert(_datumZeit(status!.letzterSync)),
      if (status?.datenBis != null)
        l10n.garminDatenBisWert(_datumZeit(status!.datenBis, nurDatum: true)),
      if (fehlerhafte.isNotEmpty)
        fehlerhafte.length == 1
            ? l10n.garminEndpunktstoerungSingular(fehlerhafte.length)
            : l10n.garminEndpunktstoerungenPlural(fehlerhafte.length),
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
        title: Text(l10n.garminStatusTitel),
        subtitle: Text(
          untertitel.isEmpty
              ? l10n.garminVerbindungsdetailsAntippen
              : l10n.garminDetailsAntippenWert(untertitel.join(', ')),
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => vrtxDetailsAnzeigen(
          context,
          titel: l10n.garminStatusTitel,
          untertitel: l10n.garminStatusDetailsBeschreibung,
          eintraege: [
            if (status?.letzterSync != null)
              VrtxDetailEintrag(
                l10n.garminLetzterSync,
                _datumZeit(status!.letzterSync),
              ),
            if (status?.letzterErfolg != null)
              VrtxDetailEintrag(
                l10n.garminLetzterVollstaendigerErfolg,
                _datumZeit(status!.letzterErfolg),
              ),
            if (status?.datenBis != null)
              VrtxDetailEintrag(
                l10n.garminDatenbestandBis,
                _datumZeit(status!.datenBis, nurDatum: true),
              ),
            if (status?.letzteAktualisierung != null)
              VrtxDetailEintrag(
                l10n.garminTagesdatenAktualisiert,
                _datumZeit(status!.letzteAktualisierung),
              ),
            if (letzterSync == null && status?.syncFehler != null)
              VrtxDetailEintrag(l10n.garminSyncHinweis, status!.syncFehler!),
            VrtxDetailEintrag(
              l10n.garminBerichteAktuellerStand,
              '${berichte.length}',
            ),
            for (final bericht in fehlerhafte)
              VrtxDetailEintrag(
                bericht.nameMitDatum,
                bericht.fehler ?? l10n.garminEndpunktNichtErreichbar,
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
    final l10n = AppLocalizations.of(context);
    var aktuell = aktivitaet;
    var syncText = l10n.garminKeinSyncStatus;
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
            ? l10n.garminKeinErfolgreicherSyncZeitpunkt
            : l10n.garminLetzterSyncWert(_datum(zeit));
        if (sync['fehler'] != null) {
          syncText += l10n.garminSyncHinweisAnhang('${sync['fehler']}');
        }
      }
    } catch (_) {
      syncText = l10n.garminDetailstatusNichtErreichbar;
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
          VrtxDetailEintrag(
            l10n.trainingDetails,
            l10n.garminKeineZusaetzlichenDetails,
          )
        else
          for (final wert in werte) VrtxDetailEintrag(wert.label, wert.wert),
        VrtxDetailEintrag(
          l10n.garminDatenstand,
          stand == null ? l10n.garminUnbekannt : _datum(stand),
        ),
        VrtxDetailEintrag(l10n.garminSynchronisation, syncText),
        VrtxDetailEintrag(l10n.garminLiveWerte, l10n.garminKeineLiveWerte),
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
    final l10n = AppLocalizations.of(context);
    final aktivitaetenAsync = ref.watch(garminAktivitaetenProvider);
    final aktivitaeten = aktivitaetenAsync.valueOrNull;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        VrtxAbschnitt(
          l10n.garminAktivitaetenTitel,
          beschreibung: l10n.garminAktivitaetenBeschreibung,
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
            text: l10n.garminAktivitaetenLadenFehler,
            aktionsText: l10n.garminErneut,
            onPressed: () => ref.invalidate(garminAktivitaetenProvider),
          )
        else if (aktivitaeten == null || aktivitaeten.isEmpty)
          Card(
            child: ListTile(
              leading: const Icon(Icons.insights_outlined),
              title: Text(l10n.garminNochKeineAktivitaeten),
              subtitle: Text(l10n.garminNochKeineAktivitaetenBeschreibung),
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
                          quelle: l10n.garminConnectGespeicherterStand,
                          fehlendText: l10n.garminKeinSyncZeitpunktAktivitaet,
                        ),
                        if (aktivitaet.detailWerte.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          Text(
                            l10n.garminZusaetzlicheDetailwerte(
                              aktivitaet.detailWerte.length,
                            ),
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
