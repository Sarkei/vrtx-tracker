import 'dart:async';

import 'package:clock/clock.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/backup.dart';
import '../../core/calc.dart';
import '../../core/util.dart';
import '../../data/api.dart';
import '../../data/db.dart';
import '../../l10n/app_localizations.dart';
import '../../services/teilen.dart';
import '../../state/app_state.dart';
import '../../state/schema21_providers.dart';
import '../../state/settings.dart';
import '../common.dart';
import '../einstellungen/einstellungen_action.dart';
import '../gesundheit/readiness_screen.dart';
import 'cardio_plan_editor.dart';
import 'route_detail_screen.dart';
import 'route_editor_screen.dart';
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

Future<void> _planAktionen(
  BuildContext context,
  WidgetRef ref,
  CardioPlan plan,
  String aktion,
) async {
  if (aktion == 'start') {
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => TrackingScreen(typ: plan.typ)));
    return;
  }
  if (aktion == 'edit') {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => CardioPlanEditorScreen(plan: plan)),
    );
    return;
  }
  final l10n = AppLocalizations.of(context);
  if (aktion != 'delete') return;
  // F15: Direkt per Soft-Delete löschen, statt Bestätigungsdialog eine
  // SnackBar mit „Rückgängig" zeigen.
  try {
    final db = ref.read(dbProvider);
    await (db.update(db.cardioPlans)..where((t) => t.id.equals(plan.id))).write(
      CardioPlansCompanion(
        deletedAt: Value(clock.now()),
        updatedAt: Value(clock.now()),
        synced: const Value(false),
      ),
    );
    await pushUngesichert(ref);
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.cardioPlanLoeschenFehler)));
    }
    return;
  }
  if (!context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(l10n.cardioPlanGeloescht(plan.name)),
      duration: const Duration(seconds: 5),
      action: SnackBarAction(
        label: l10n.cardioRueckgaengig,
        onPressed: () => unawaited(_planWiederherstellen(ref, plan)),
      ),
    ),
  );
}

/// Kehrt das Soft-Delete eines Cardio-Plans um (Undo, F15): deletedAt wird
/// zurückgesetzt und der Stand als unsynchronisiert markiert, damit der Plan
/// beim nächsten Push wieder als normaler Plan hochgeht.
Future<void> _planWiederherstellen(WidgetRef ref, CardioPlan plan) async {
  final db = ref.read(dbProvider);
  await (db.update(db.cardioPlans)..where((t) => t.id.equals(plan.id))).write(
    CardioPlansCompanion(
      deletedAt: const Value(null),
      updatedAt: Value(clock.now()),
      synced: const Value(false),
    ),
  );
  unawaited(pushUngesichert(ref));
}

class CardioScreen extends ConsumerWidget {
  const CardioScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final verlauf = ref.watch(cardioVerlaufProvider);
    final plaene = ref.watch(cardioPlaeneProvider);
    final routen = ref.watch(cardioRoutenProvider);
    final konto = ref.watch(einstellungenProvider).authModus.istKonto;
    final scheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);

    return Scaffold(
      body: SafeArea(
        child: VrtxPage(
          maxBreite: 900,
          children: [
            VrtxSeitenKopf(
              titel: l10n.cardioTitel,
              beschreibung: l10n.cardioStartBeschreibung,
              aktion: const EinstellungenAction(),
            ),
            VrtxAbschnitt(
              l10n.cardioNeueEinheit,
              beschreibung: l10n.cardioNeueEinheitText,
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
            const ReadinessZusammenfassung(),
            const SizedBox(height: 24),
            VrtxAbschnitt(
              l10n.cardioPlaene,
              beschreibung: l10n.cardioPlaeneText,
              trailing: FilledButton.icon(
                key: const Key('cardio_plan_neu'),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const CardioPlanEditorScreen(),
                  ),
                ),
                icon: const Icon(Icons.add_outlined),
                label: Text(l10n.cardioPlanErstellen),
              ),
            ),
            plaene.when(
              data: (liste) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (liste.isEmpty)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Text(l10n.cardioKeinPlan),
                      ),
                    ),
                  for (final plan in liste) ...[
                    Card(
                      child: ListTile(
                        key: Key('cardio_plan_${plan.clientId}'),
                        leading: Icon(
                          _iconFuer(plan.typ),
                          color: scheme.primary,
                        ),
                        title: Text(plan.name),
                        subtitle: Text(
                          '${plan.tagYmd ?? l10n.cardioOhneDatum} · ${plan.zieldistanzM != null ? distanzText(plan.zieldistanzM!) : l10n.cardioKeineZieldistanz} · ${plan.zieldauerS != null ? dauerText(plan.zieldauerS!) : l10n.cardioKeineZieldauer} · ${plan.status}',
                        ),
                        onTap: () => _planAktionen(context, ref, plan, 'edit'),
                        trailing: PopupMenuButton<String>(
                          tooltip: l10n.cardioPlanaktionen,
                          onSelected: (aktion) =>
                              _planAktionen(context, ref, plan, aktion),
                          itemBuilder: (context) => [
                            PopupMenuItem(
                              value: 'start',
                              child: Text(l10n.cardioEinheitStarten),
                            ),
                            PopupMenuItem(
                              value: 'edit',
                              child: Text(l10n.cardioBearbeiten),
                            ),
                            PopupMenuItem(
                              value: 'delete',
                              child: Text(l10n.cardioLoeschen),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                ],
              ),
              loading: () => const LinearProgressIndicator(minHeight: 4),
              error: (e, _) => VrtxStatusBand(
                art: VrtxStatusArt.fehler,
                text: l10n.cardioPlaeneLadefehler,
              ),
            ),
            const SizedBox(height: 24),
            VrtxAbschnitt(
              l10n.cardioRouten,
              beschreibung: l10n.cardioRoutenText,
              trailing: FilledButton.icon(
                key: const Key('route_neu'),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const RouteEditorScreen()),
                ),
                icon: const Icon(Icons.route_outlined),
                label: Text(l10n.cardioRoutePlanen),
              ),
            ),
            routen.when(
              data: (liste) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (liste.isEmpty)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Text(l10n.cardioKeineRoute),
                      ),
                    ),
                  for (final route in liste) ...[
                    Card(
                      child: ListTile(
                        key: Key('cardio_route_${route.clientId}'),
                        leading: Icon(
                          Icons.route_outlined,
                          color: scheme.primary,
                        ),
                        title: Text(route.name),
                        subtitle: Text(
                          '${route.profil} · ${route.tatsaechlicheDistanzM != null ? distanzText(route.tatsaechlicheDistanzM!) : l10n.cardioDistanzUnbekannt} · ${route.dauerS != null ? dauerText(route.dauerS!) : l10n.cardioDauerUnbekannt}',
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => RouteDetailScreen(zeile: route),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                ],
              ),
              loading: () => const LinearProgressIndicator(minHeight: 4),
              error: (e, _) => VrtxStatusBand(
                art: VrtxStatusArt.fehler,
                text: l10n.cardioRoutenLadefehler,
              ),
            ),
            const SizedBox(height: 24),
            VrtxAbschnitt(
              l10n.cardioVerlauf,
              beschreibung: l10n.cardioVerlaufText,
            ),
            verlauf.when(
              data: (liste) => Column(
                children: [
                  if (liste.isEmpty)
                    VrtxLeerZustand(
                      icon: Icons.directions_run_outlined,
                      titel: l10n.cardioKeineEinheitTitel,
                      text: l10n.cardioKeineEinheitText,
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
                              ? l10n.trainingSynchronisiert
                              : konto
                              ? l10n.trainingSyncAusstehend
                              : l10n.cardioNurGeraetGespeichert,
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
              error: (e, _) => VrtxStatusBand(
                art: VrtxStatusArt.fehler,
                text: l10n.cardioVerlaufLadefehler,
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

  /// GPX-Export (C3) aus dem aufgezeichneten Track der Aktivität.
  /// Paket 2.3: Primär als Datei über das Teilen-Menü; die
  /// Zwischenablage bleibt der Fallback.
  Future<void> _gpxKopieren(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final punkte = punkteAusTrack(aktivitaet.trackJson);
    if (punkte.length < 2) return;
    final name =
        '${cardioTypNamen[aktivitaet.typ] ?? aktivitaet.typ} '
        '${aktivitaet.startedAt.day}.${aktivitaet.startedAt.month}.${aktivitaet.startedAt.year}';
    final gpx = gpxAusPunkten(name: name, punkte: punkte);
    final geteilt = await dateiTeilen(
      inhalt: gpx,
      dateiname: gpxDateiname(name),
      mimeTyp: 'application/gpx+xml',
      betreff: 'VRTX GPX-Export',
    );
    if (geteilt) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(l10n.cardioGpxGeteilt)));
      }
      return;
    }
    await Clipboard.setData(ClipboardData(text: gpx));
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.cardioGpxKopiert)));
    }
  }

  /// Paket 2: Upload zu Strava (serverseitig aus dem gespeicherten
  /// Track). Nur sichtbar, wenn Strava verbunden ist.
  Future<void> _stravaHochladen(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final api = ref.read(apiClientProvider);
    try {
      await api.stravaUpload(aktivitaet.clientId);
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(l10n.stravaUploadErfolg)));
      }
    } on ApiException catch (fehler) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${l10n.stravaUploadFehler}: ${fehler.meldung}'),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final dauer = aktivitaet.dauerS;
    final distanz = aktivitaet.distanzM;
    final sekKm = paceSekProKm(dauerSek: dauer, distanzM: distanz);
    final konto = ref.watch(einstellungenProvider).authModus.istKonto;
    final hatTrack = punkteAusTrack(aktivitaet.trackJson).length >= 2;
    final stravaVerbunden =
        ref.watch(stravaStatusProvider).valueOrNull?['verbunden'] == true;

    return Scaffold(
      key: const Key('cardio_detail_page'),
      appBar: AppBar(
        title: Text(cardioTypNamen[aktivitaet.typ] ?? aktivitaet.typ),
        actions: [
          IconButton(
            key: const Key('cardio_gpx_export'),
            tooltip: l10n.cardioGpxKopierenTooltip,
            onPressed: hatTrack ? () => _gpxKopieren(context) : null,
            icon: const Icon(Icons.file_download_outlined),
          ),
          if (stravaVerbunden)
            IconButton(
              key: const Key('cardio_strava_upload'),
              tooltip: AppLocalizations.of(context).stravaHochladen,
              onPressed: () => _stravaHochladen(context, ref),
              icon: const Icon(Icons.cloud_upload_outlined),
            ),
        ],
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
                      child: _Wert(l10n.cardioZeit, dauerText(dauer)),
                    ),
                    SizedBox(
                      width: 140,
                      child: _Wert(l10n.cardioDistanz, distanzText(distanz)),
                    ),
                    SizedBox(
                      width: 140,
                      child: _Wert(l10n.cardioPace, paceText(sekKm)),
                    ),
                    SizedBox(
                      width: 140,
                      child: _Wert(
                        l10n.cardioKcal,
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
                title: Text(l10n.cardioGespeichertAm),
                subtitle: Text(
                  l10n.cardioGespeichertAmWert(
                    '${aktivitaet.startedAt.day}.${aktivitaet.startedAt.month}.${aktivitaet.startedAt.year}',
                    '${aktivitaet.startedAt.hour.toString().padLeft(2, '0')}:${aktivitaet.startedAt.minute.toString().padLeft(2, '0')}',
                  ),
                ),
                trailing: Tooltip(
                  message: aktivitaet.synced
                      ? l10n.trainingSynchronisiert
                      : konto
                      ? l10n.trainingSyncAusstehend
                      : l10n.cardioNurGeraetGespeichert,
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
    final l10n = AppLocalizations.of(context);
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
                    l10n.cardioGpsStarten,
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
